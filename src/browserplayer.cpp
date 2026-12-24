/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "browserplayer.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>

using namespace Qt::StringLiterals;

namespace
{
const QString s_prefix = u"org.mpris.MediaPlayer2."_s;
const QString s_integration = u"org.mpris.MediaPlayer2.plasma-browser-integration"_s;
const QString s_path = u"/org/mpris/MediaPlayer2"_s;
const QString s_rootInterface = u"org.mpris.MediaPlayer2"_s;
const QString s_playerInterface = u"org.mpris.MediaPlayer2.Player"_s;
const QString s_propertiesInterface = u"org.freedesktop.DBus.Properties"_s;
// What the signals carry. Always given when connecting to them: without it,
// QtDBus also hands over messages of the same name with other types in them,
// and crashes, with the whole shell, when it makes the slot's types of them.
const QString s_changedSignature = u"sa{sv}as"_s;
const QString s_seekedSignature = u"x"_s;

QVariant unwrap(const QVariant &value)
{
    if (value.userType() == qMetaTypeId<QDBusVariant>()) {
        return value.value<QDBusVariant>().variant();
    }
    return value;
}
}

BrowserPlayer::BrowserPlayer(QObject *parent)
    : QObject(parent)
    , m_watcher(u"org.mpris.MediaPlayer2*"_s, QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForOwnerChange)
{
    connect(&m_watcher, &QDBusServiceWatcher::serviceOwnerChanged, this, [this](const QString &service) {
        if (service == s_integration) {
            return;
        }
        if (service == m_service) {
            // It left, or has already come back as someone new: nothing
            // known about it holds any more.
            follow(QString());
        }
        rescan();
    });
}

quint32 BrowserPlayer::browserPid() const
{
    return m_browserPid;
}

void BrowserPlayer::setBrowserPid(quint32 pid)
{
    if (m_browserPid == pid) {
        return;
    }
    m_browserPid = pid;
    Q_EMIT browserPidChanged();
    rescan();
}

QObject *BrowserPlayer::player()
{
    return m_service.isEmpty() ? nullptr : this;
}

QVariantMap BrowserPlayer::toMap(const QVariant &value)
{
    const QVariant plain = unwrap(value);
    if (plain.userType() == qMetaTypeId<QDBusArgument>()) {
        // Reading any other type as a map crashes in libdbus, and with it
        // the shell, so a player's malformed message must not get there.
        const auto argument = plain.value<QDBusArgument>();
        if (argument.currentType() != QDBusArgument::MapType || argument.currentSignature() != "a{sv}"_L1) {
            return {};
        }
        QVariantMap map;
        argument >> map;
        return map;
    }
    return plain.toMap();
}

void BrowserPlayer::rescan()
{
    QString found;
    if (m_browserPid > 0) {
        QDBusConnectionInterface *bus = QDBusConnection::sessionBus().interface();
        const QStringList names = bus ? bus->registeredServiceNames().value() : QStringList();
        for (const QString &name : names) {
            if (!name.startsWith(s_prefix) || name == s_integration) {
                continue;
            }
            if (bus->servicePid(name).value() == m_browserPid) {
                found = name;
                break;
            }
        }
    }
    follow(found);
}

void BrowserPlayer::follow(const QString &service)
{
    if (service == m_service) {
        return;
    }
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!m_service.isEmpty()) {
        bus.disconnect(m_service,
                       s_path,
                       s_propertiesInterface,
                       u"PropertiesChanged"_s,
                       s_changedSignature,
                       this,
                       SLOT(onPropertiesChanged(QString, QVariantMap, QStringList)));
        bus.disconnect(m_service, s_path, s_playerInterface, u"Seeked"_s, s_seekedSignature, this, SLOT(onSeeked(qlonglong)));
    }
    const QString oldTrack = track();
    m_service = service;
    m_instancePid = m_browserPid;
    m_root.clear();
    m_player.clear();
    m_metadata.clear();
    m_position = 0;
    if (!m_service.isEmpty()) {
        bus.connect(m_service,
                    s_path,
                    s_propertiesInterface,
                    u"PropertiesChanged"_s,
                    s_changedSignature,
                    this,
                    SLOT(onPropertiesChanged(QString, QVariantMap, QStringList)));
        // Browsers don't announce changes of Position, only jumps.
        bus.connect(m_service, s_path, s_playerInterface, u"Seeked"_s, s_seekedSignature, this, SLOT(onSeeked(qlonglong)));
        fetchAll();
    }
    Q_EMIT changed();
    if (track() != oldTrack) {
        Q_EMIT trackChanged();
    }
    Q_EMIT positionChanged();
    Q_EMIT playerChanged();
}

void BrowserPlayer::fetchAll()
{
    for (const QString &interface : {s_rootInterface, s_playerInterface}) {
        QDBusMessage message = QDBusMessage::createMethodCall(m_service, s_path, s_propertiesInterface, u"GetAll"_s);
        message << interface;
        auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
        const QString service = m_service;
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, interface, service] {
            watcher->deleteLater();
            const QDBusPendingReply<QVariantMap> reply = *watcher;
            if (reply.isError() || service != m_service) {
                return;
            }
            onPropertiesChanged(interface, reply.value(), {});
        });
    }
}

void BrowserPlayer::onPropertiesChanged(const QString &interface, const QVariantMap &changed, const QStringList &)
{
    QVariantMap values;
    for (auto it = changed.cbegin(); it != changed.cend(); ++it) {
        values.insert(it.key(), unwrap(it.value()));
    }
    if (interface == s_rootInterface) {
        m_root.insert(values);
        Q_EMIT this->changed();
    } else if (interface == s_playerInterface) {
        apply(values);
    }
}

void BrowserPlayer::onSeeked(qlonglong position)
{
    m_position = position;
    Q_EMIT positionChanged();
}

void BrowserPlayer::apply(const QVariantMap &values)
{
    const QString oldTrack = track();
    const int oldStatus = playbackStatus();
    for (auto it = values.cbegin(); it != values.cend(); ++it) {
        if (it.key() == u"Metadata"_s) {
            m_metadata = toMap(it.value());
        } else if (it.key() == u"Position"_s) {
            m_position = it.value().toLongLong();
            Q_EMIT positionChanged();
        } else {
            m_player.insert(it.key(), it.value());
        }
    }
    Q_EMIT changed();
    if (track() != oldTrack) {
        Q_EMIT trackChanged();
    }
    if (playbackStatus() != oldStatus && !values.contains(u"Position"_s)) {
        updatePosition();
    }
}

QString BrowserPlayer::track() const
{
    return m_metadata.value(u"xesam:title"_s).toString();
}

QString BrowserPlayer::artist() const
{
    const QVariant value = unwrap(m_metadata.value(u"xesam:artist"_s));
    if (value.userType() == qMetaTypeId<QDBusArgument>()) {
        QStringList artists;
        value.value<QDBusArgument>() >> artists;
        return artists.join(u", "_s);
    }
    if (value.canConvert<QStringList>()) {
        return value.toStringList().join(u", "_s);
    }
    return value.toString();
}

QString BrowserPlayer::artUrl() const
{
    return m_metadata.value(u"mpris:artUrl"_s).toString();
}

QString BrowserPlayer::identity() const
{
    return m_root.value(u"Identity"_s).toString();
}

QString BrowserPlayer::desktopEntry() const
{
    return m_root.value(u"DesktopEntry"_s).toString();
}

quint32 BrowserPlayer::instancePid() const
{
    return m_service.isEmpty() ? 0 : m_instancePid;
}

quint32 BrowserPlayer::kdePid() const
{
    return 0;
}

int BrowserPlayer::playbackStatus() const
{
    const QString status = m_player.value(u"PlaybackStatus"_s).toString();
    if (status == u"Playing"_s) {
        return 2;
    }
    if (status == u"Paused"_s) {
        return 3;
    }
    if (status == u"Stopped"_s) {
        return 1;
    }
    return 0;
}

double BrowserPlayer::length() const
{
    return m_metadata.value(u"mpris:length"_s).toDouble();
}

qlonglong BrowserPlayer::position() const
{
    return m_position;
}

double BrowserPlayer::rate() const
{
    return m_player.value(u"Rate"_s, 1.0).toDouble();
}

double BrowserPlayer::volume() const
{
    return m_player.value(u"Volume"_s, 1.0).toDouble();
}

bool BrowserPlayer::canControl() const
{
    return m_player.value(u"CanControl"_s).toBool();
}

bool BrowserPlayer::canPlay() const
{
    return m_player.value(u"CanPlay"_s).toBool();
}

bool BrowserPlayer::canPause() const
{
    return m_player.value(u"CanPause"_s).toBool();
}

bool BrowserPlayer::canGoNext() const
{
    return m_player.value(u"CanGoNext"_s).toBool();
}

bool BrowserPlayer::canGoPrevious() const
{
    return m_player.value(u"CanGoPrevious"_s).toBool();
}

bool BrowserPlayer::canRaise() const
{
    return m_root.value(u"CanRaise"_s).toBool();
}

void BrowserPlayer::call(const QString &method)
{
    if (m_service.isEmpty()) {
        return;
    }
    const bool root = method == u"Raise"_s;
    const QDBusPendingCall call = QDBusConnection::sessionBus().asyncCall(
        QDBusMessage::createMethodCall(m_service, s_path, root ? s_rootInterface : s_playerInterface, method));
    if (method == u"Next"_s || method == u"Previous"_s) {
        // Previous may restart the same track, which changes only the
        // position.
        auto *watcher = new QDBusPendingCallWatcher(call, this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
            watcher->deleteLater();
            updatePosition();
        });
    }
}

void BrowserPlayer::Play()
{
    call(u"Play"_s);
}

void BrowserPlayer::Pause()
{
    call(u"Pause"_s);
}

void BrowserPlayer::Next()
{
    call(u"Next"_s);
}

void BrowserPlayer::Previous()
{
    call(u"Previous"_s);
}

void BrowserPlayer::Raise()
{
    call(u"Raise"_s);
}

void BrowserPlayer::updatePosition()
{
    if (m_service.isEmpty()) {
        return;
    }
    QDBusMessage message = QDBusMessage::createMethodCall(m_service, s_path, s_propertiesInterface, u"Get"_s);
    message << s_playerInterface << u"Position"_s;
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    const QString service = m_service;
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, service] {
        watcher->deleteLater();
        const QDBusPendingReply<QDBusVariant> reply = *watcher;
        if (reply.isError() || service != m_service) {
            return;
        }
        m_position = reply.value().variant().toLongLong();
        Q_EMIT positionChanged();
    });
}
