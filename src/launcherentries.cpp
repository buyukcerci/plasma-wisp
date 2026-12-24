/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "launcherentries.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QDebug>

#include <cmath>
#include <limits>

using namespace Qt::StringLiterals;

namespace
{
// A sender that leaves the bus this soon (ms) after it was first seen only
// came to send its update. "gdbus emit" is gone within some milliseconds; an
// app that quits hardly ever does so this soon after its first progress.
constexpr qint64 s_shortLived = 500;
}

LauncherEntries::LauncherEntries(QObject *parent)
    : QAbstractListModel(parent)
    , m_watcher(new QDBusServiceWatcher(this))
{
    m_clock.start();
    auto bus = QDBusConnection::sessionBus();
    m_watcher->setConnection(bus);
    m_watcher->setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
    connect(m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, &LauncherEntries::onServiceUnregistered);

    m_expiry.setSingleShot(true);
    connect(&m_expiry, &QTimer::timeout, this, &LauncherEntries::removeExpired);

    // Any sender, any path, but only this signature. Without it, QtDBus also
    // hands over messages of the same name with other types in them, and
    // crashes, with the whole shell, when it makes the slot's types of them.
    if (!bus.connect(QString(),
                     QString(),
                     u"com.canonical.Unity.LauncherEntry"_s,
                     u"Update"_s,
                     u"sa{sv}"_s,
                     this,
                     SLOT(update(QString, QVariantMap, QDBusMessage)))) {
        qWarning() << "plasma-wisp: can't listen to com.canonical.Unity.LauncherEntry.Update:" << bus.lastError().message();
    }
}

LauncherEntries::~LauncherEntries() = default;

int LauncherEntries::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_entries.size();
}

QVariant LauncherEntries::data(const QModelIndex &index, int role) const
{
    if (!checkIndex(index, CheckIndexOption::IndexIsValid | CheckIndexOption::ParentIsInvalid)) {
        return {};
    }
    const Entry &entry = m_entries.at(index.row());
    switch (role) {
    case Qt::DisplayRole:
    case DesktopEntryRole:
        return desktopEntryFromUri(entry.appUri);
    case AppUriRole:
        return entry.appUri;
    case ProgressRole:
        return entry.progress;
    case ProgressVisibleRole:
        return entry.progressVisible;
    case CountRole:
        return entry.count;
    case CountVisibleRole:
        return entry.countVisible;
    case UrgentRole:
        return entry.urgent;
    }
    return {};
}

QHash<int, QByteArray> LauncherEntries::roleNames() const
{
    return {
        {Qt::DisplayRole, "display"},
        {AppUriRole, "appUri"},
        {DesktopEntryRole, "desktopEntry"},
        {ProgressRole, "progress"},
        {ProgressVisibleRole, "progressVisible"},
        {CountRole, "count"},
        {CountVisibleRole, "countVisible"},
        {UrgentRole, "urgent"},
    };
}

QString LauncherEntries::desktopEntryFromUri(const QString &appUri)
{
    QString entry = appUri;
    if (entry.startsWith("application://"_L1)) {
        entry = entry.mid(14);
    }
    if (entry.endsWith(".desktop"_L1)) {
        entry.chop(8);
    }
    return entry;
}

void LauncherEntries::apply(Entry &entry, const QVariantMap &properties, QList<int> *changedRoles) const
{
    auto take = [&](const QString &key, auto *field, int role, auto convert) {
        const auto found = properties.constFind(key);
        if (found == properties.constEnd()) {
            return;
        }
        const auto value = convert(*found);
        if (value != *field) {
            *field = value;
            changedRoles->append(role);
        }
    };

    // Sent as 0..1; kept as a percentage so tiny steps don't cause updates.
    take(u"progress"_s, &entry.progress, ProgressRole, [](const QVariant &v) {
        const double fraction = v.toDouble();
        return std::isfinite(fraction) ? qBound(0, qRound(fraction * 100), 100) : 0;
    });
    take(u"progress-visible"_s, &entry.progressVisible, ProgressVisibleRole, [](const QVariant &v) {
        return v.toBool();
    });
    take(u"count"_s, &entry.count, CountRole, [](const QVariant &v) {
        return static_cast<int>(qBound<qint64>(0, v.toLongLong(), qint64(std::numeric_limits<int>::max())));
    });
    take(u"count-visible"_s, &entry.countVisible, CountVisibleRole, [](const QVariant &v) {
        return v.toBool();
    });
    take(u"urgent"_s, &entry.urgent, UrgentRole, [](const QVariant &v) {
        return v.toBool();
    });
}

void LauncherEntries::update(const QString &appUri, const QVariantMap &properties, const QDBusMessage &message)
{
    // "proxied-for": Plasma's job tracker speaking for a KDE job.
    if (appUri.isEmpty() || properties.contains(u"proxied-for"_s)) {
        return;
    }

    for (int row = 0; row < m_entries.size(); ++row) {
        Entry &entry = m_entries[row];
        if (entry.appUri != appUri) {
            continue;
        }
        QList<int> changedRoles;
        apply(entry, properties, &changedRoles);
        if (entry.service != message.service()) {
            const QString oldService = entry.service;
            follow(entry, message.service());
            unwatchIfUnused(oldService);
        }
        if (!changedRoles.isEmpty()) {
            const QModelIndex idx = index(row, 0);
            Q_EMIT dataChanged(idx, idx, changedRoles);
        }
        return;
    }

    Entry entry;
    entry.appUri = appUri;
    QList<int> changedRoles;
    apply(entry, properties, &changedRoles);

    beginInsertRows(QModelIndex(), m_entries.size(), m_entries.size());
    m_entries.append(entry);
    endInsertRows();
    follow(m_entries.last(), message.service());
    Q_EMIT countChanged();
}

void LauncherEntries::follow(Entry &entry, const QString &service)
{
    entry.service = service;
    entry.serviceSince = m_clock.elapsed();
    entry.expires = 0;
    if (service.isEmpty()) {
        return;
    }
    m_watcher->addWatchedService(service);

    // The sender may have left before the watch was in place, and then
    // nothing would ever tell: ask once.
    QDBusConnectionInterface *bus = QDBusConnection::sessionBus().interface();
    if (!bus) {
        return;
    }
    auto *reply = new QDBusPendingCallWatcher(bus->asyncCall(u"NameHasOwner"_s, service), this);
    connect(reply, &QDBusPendingCallWatcher::finished, this, [this, reply, service] {
        reply->deleteLater();
        const QDBusPendingReply<bool> owned = *reply;
        if (!owned.isError() && !owned.value()) {
            drop(service);
        }
    });
}

void LauncherEntries::onServiceUnregistered(const QString &service)
{
    drop(service);
}

void LauncherEntries::drop(const QString &service)
{
    m_watcher->removeWatchedService(service);
    const qint64 now = m_clock.elapsed();
    bool waits = false;
    for (int row = m_entries.size() - 1; row >= 0; --row) {
        Entry &entry = m_entries[row];
        if (entry.service != service) {
            continue;
        }
        if (now - entry.serviceSince < s_shortLived) {
            entry.expires = now + m_orphanTimeout;
            waits = true;
        } else if (entry.expires == 0) {
            removeRowAt(row);
        }
    }
    if (waits) {
        removeExpired();
    }
}

void LauncherEntries::removeExpired()
{
    const qint64 now = m_clock.elapsed();
    qint64 next = 0;
    for (int row = m_entries.size() - 1; row >= 0; --row) {
        const qint64 expires = m_entries.at(row).expires;
        if (expires == 0) {
            continue;
        }
        if (expires <= now) {
            removeRowAt(row);
        } else if (next == 0 || expires < next) {
            next = expires;
        }
    }
    if (next > 0) {
        m_expiry.start(int(next - now));
    }
}

void LauncherEntries::removeRowAt(int row)
{
    beginRemoveRows(QModelIndex(), row, row);
    m_entries.removeAt(row);
    endRemoveRows();
    Q_EMIT countChanged();
}

void LauncherEntries::setOrphanTimeout(int milliseconds)
{
    m_orphanTimeout = milliseconds;
}

void LauncherEntries::unwatchIfUnused(const QString &service)
{
    if (service.isEmpty()) {
        return;
    }
    for (const Entry &entry : std::as_const(m_entries)) {
        if (entry.service == service) {
            return;
        }
    }
    m_watcher->removeWatchedService(service);
}
