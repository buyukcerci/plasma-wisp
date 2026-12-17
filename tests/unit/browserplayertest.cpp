/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "browserplayer.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QTest>

using namespace Qt::StringLiterals;

// A browser's own MPRIS player, on the session bus, owned by this process.
class FakePlayer : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus MEMBER status)
    Q_PROPERTY(QVariantMap Metadata MEMBER metadata)
    Q_PROPERTY(bool CanControl READ yes)
    Q_PROPERTY(bool CanPause READ yes)
    Q_PROPERTY(qlonglong Position MEMBER position)

public:
    using QObject::QObject;
    bool yes() const
    {
        return true;
    }

    QString status = u"Playing"_s;
    QVariantMap metadata{{u"xesam:title"_s, u"Duvet"_s},
                         {u"xesam:artist"_s, QStringList{u"Bôa"_s}},
                         {u"mpris:artUrl"_s, u"file:///tmp/cover.jpg"_s},
                         {u"mpris:length"_s, qlonglong(212000000)}};
    qlonglong position = 5000000;
    QStringList calls;

    void announce(const QVariantMap &changed)
    {
        QDBusMessage signal =
            QDBusMessage::createSignal(u"/org/mpris/MediaPlayer2"_s, u"org.freedesktop.DBus.Properties"_s, u"PropertiesChanged"_s);
        signal << u"org.mpris.MediaPlayer2.Player"_s << changed << QStringList();
        QDBusConnection::sessionBus().send(signal);
    }

public Q_SLOTS:
    Q_SCRIPTABLE void Pause()
    {
        calls << u"Pause"_s;
    }
};

class BrowserPlayerTest : public QObject
{
    Q_OBJECT

    const QString m_service = u"org.mpris.MediaPlayer2.wisptest.instance1"_s;

private Q_SLOTS:
    void initTestCase()
    {
        if (!QDBusConnection::sessionBus().isConnected()) {
            QSKIP("no session bus");
        }
    }

    void followsTheBrowsersOwnPlayer()
    {
        QDBusConnection bus = QDBusConnection::sessionBus();
        FakePlayer fake;
        QVERIFY(bus.registerObject(u"/org/mpris/MediaPlayer2"_s, &fake, QDBusConnection::ExportAllProperties | QDBusConnection::ExportScriptableSlots));

        BrowserPlayer player;
        player.setBrowserPid(QCoreApplication::applicationPid());
        QCOMPARE(player.player(), nullptr);

        QVERIFY(bus.registerService(m_service));
        QTRY_COMPARE(player.player(), &player);
        QTRY_COMPARE(player.track(), u"Duvet"_s);
        QCOMPARE(player.artist(), u"Bôa"_s);
        QCOMPARE(player.artUrl(), u"file:///tmp/cover.jpg"_s);
        QCOMPARE(player.length(), 212000000.0);
        QCOMPARE(player.playbackStatus(), 2);
        QCOMPARE(player.instancePid(), quint32(QCoreApplication::applicationPid()));
        QCOMPARE(player.kdePid(), quint32(0));
        QVERIFY(player.canPause());

        fake.status = u"Paused"_s;
        fake.announce({{u"PlaybackStatus"_s, fake.status}});
        QTRY_COMPARE(player.playbackStatus(), 3);

        player.updatePosition();
        QTRY_COMPARE(player.position(), 5000000);

        player.Pause();
        QTRY_COMPARE(fake.calls, QStringList{u"Pause"_s});

        // Another browser's player is not this one's.
        player.setBrowserPid(1);
        QTRY_COMPARE(player.player(), nullptr);
        QCOMPARE(player.track(), QString());
        player.setBrowserPid(QCoreApplication::applicationPid());
        QTRY_COMPARE(player.track(), u"Duvet"_s);

        QVERIFY(bus.unregisterService(m_service));
        QTRY_COMPARE(player.player(), nullptr);
        bus.unregisterObject(u"/org/mpris/MediaPlayer2"_s);
    }

    void skipsTheIntegrationsPlayer()
    {
        QDBusConnection bus = QDBusConnection::sessionBus();
        FakePlayer fake;
        QVERIFY(bus.registerObject(u"/org/mpris/MediaPlayer2"_s, &fake, QDBusConnection::ExportAllProperties));
        QVERIFY(bus.registerService(u"org.mpris.MediaPlayer2.plasma-browser-integration"_s));

        BrowserPlayer player;
        player.setBrowserPid(QCoreApplication::applicationPid());
        QTest::qWait(300);
        QCOMPARE(player.player(), nullptr);

        bus.unregisterService(u"org.mpris.MediaPlayer2.plasma-browser-integration"_s);
        bus.unregisterObject(u"/org/mpris/MediaPlayer2"_s);
    }
};

QTEST_GUILESS_MAIN(BrowserPlayerTest)

#include "browserplayertest.moc"
