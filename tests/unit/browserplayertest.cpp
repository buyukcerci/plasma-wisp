/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "browserplayer.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusVirtualObject>
#include <QSignalSpy>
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

    void seekTo(qlonglong to)
    {
        position = to;
        QDBusMessage signal = QDBusMessage::createSignal(u"/org/mpris/MediaPlayer2"_s, u"org.mpris.MediaPlayer2.Player"_s, u"Seeked"_s);
        signal << to;
        QDBusConnection::sessionBus().send(signal);
    }

public Q_SLOTS:
    Q_SCRIPTABLE void Previous()
    {
        calls << u"Previous"_s;
        position = 0;
    }
    Q_SCRIPTABLE void Pause()
    {
        calls << u"Pause"_s;
    }
};

// One that answers every question with the same odd thing.
class OddPlayer : public QDBusVirtualObject
{
    Q_OBJECT

public:
    QVariantList answer;
    int asked = 0;

    QString introspect(const QString &) const override
    {
        return {};
    }
    bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override
    {
        ++asked;
        return connection.send(message.createReply(answer));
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

    // Browsers tell of a jump only with Seeked.
    void followsSeeks()
    {
        QDBusConnection bus = QDBusConnection::sessionBus();
        FakePlayer fake;
        QVERIFY(bus.registerObject(u"/org/mpris/MediaPlayer2"_s, &fake, QDBusConnection::ExportAllProperties | QDBusConnection::ExportScriptableSlots));
        QVERIFY(bus.registerService(m_service));
        BrowserPlayer player;
        QSignalSpy trackChanged(&player, &BrowserPlayer::trackChanged);
        player.setBrowserPid(QCoreApplication::applicationPid());
        QTRY_COMPARE(player.track(), u"Duvet"_s);
        QCOMPARE(trackChanged.count(), 1);

        fake.seekTo(42000000);
        QTRY_COMPARE(player.position(), 42000000);
        // Back to the start of the song, with no word of it.
        player.Previous();
        QTRY_COMPARE(player.position(), 0);

        fake.announce({{u"Metadata"_s, QVariantMap{{u"xesam:title"_s, u"Cyberia"_s}}}});
        QTRY_COMPARE(player.track(), u"Cyberia"_s);
        QCOMPARE(trackChanged.count(), 2);

        QVERIFY(bus.unregisterService(m_service));
        bus.unregisterObject(u"/org/mpris/MediaPlayer2"_s);
    }

    // Whatever a player sends must not take the shell down.
    void survivesMalformedPlayers_data()
    {
        QTest::addColumn<QVariant>("metadata");
        QTest::newRow("text") << QVariant(u"nonsense"_s);
        QTest::newRow("number") << QVariant(7);
        QTest::newRow("list") << QVariant(QStringList{u"a"_s, u"b"_s});
        QTest::newRow("bytes") << QVariant(QByteArray("abc"));
        QTest::newRow("numbers") << QVariant::fromValue(QList<int>{1, 2, 3});
        QTest::newRow("map of text") << QVariant::fromValue(QMap<QString, QString>{{u"xesam:title"_s, u"x"_s}});
        QTest::newRow("map by number") << QVariant::fromValue(QMap<int, QString>{{1, u"x"_s}});
        QTest::newRow("path") << QVariant::fromValue(QDBusObjectPath(u"/x"_s));
        QTest::newRow("nested") << QVariant(QVariantMap{{u"xesam:title"_s, QVariantMap{{u"a"_s, 1}}}, {u"xesam:artist"_s, 5}});
        QTest::newRow("artist: map") << QVariant(QVariantMap{{u"xesam:artist"_s, QVariantMap{{u"a"_s, 1}}}});
        QTest::newRow("artist: numbers") << QVariant(QVariantMap{{u"xesam:artist"_s, QVariant::fromValue(QList<int>{1, 2, 3})}});
        QTest::newRow("artist: map of text")
            << QVariant(QVariantMap{{u"xesam:artist"_s, QVariant::fromValue(QMap<QString, QString>{{u"a"_s, u"b"_s}})}});
        QTest::newRow("artist: bytes") << QVariant(QVariantMap{{u"xesam:artist"_s, QByteArray("abc")}});
    }

    void survivesMalformedPlayers()
    {
        QFETCH(QVariant, metadata);
        qDBusRegisterMetaType<QMap<QString, QString>>();
        qDBusRegisterMetaType<QMap<int, QString>>();
        qDBusRegisterMetaType<QList<int>>();

        QDBusConnection bus = QDBusConnection::sessionBus();
        FakePlayer fake;
        QVERIFY(bus.registerObject(u"/org/mpris/MediaPlayer2"_s, &fake, QDBusConnection::ExportAllProperties | QDBusConnection::ExportScriptableSlots));
        QVERIFY(bus.registerService(m_service));
        BrowserPlayer player;
        player.setBrowserPid(QCoreApplication::applicationPid());
        QTRY_COMPARE(player.track(), u"Duvet"_s);

        fake.announce({{u"Metadata"_s, metadata}});
        QTRY_VERIFY(player.track() != u"Duvet"_s);
        // All that is made of it only when asked for.
        player.artist();
        player.artUrl();
        player.length();
        // It goes on working.
        fake.announce({{u"Metadata"_s, QVariantMap{{u"xesam:title"_s, u"Cyberia"_s}}}});
        QTRY_COMPARE(player.track(), u"Cyberia"_s);

        QVERIFY(bus.unregisterService(m_service));
        bus.unregisterObject(u"/org/mpris/MediaPlayer2"_s);
    }

    // The signals themselves: QtDBus aborts the process when what comes
    // doesn't fit the slot.
    void survivesMalformedSignals_data()
    {
        qDBusRegisterMetaType<QMap<QString, QString>>();
        qDBusRegisterMetaType<QList<int>>();

        const QString changed = u"PropertiesChanged"_s;
        const QString seeked = u"Seeked"_s;
        const QString name = u"org.mpris.MediaPlayer2.Player"_s;
        const QVariant ofText = QVariant::fromValue(QMap<QString, QString>{{u"PlaybackStatus"_s, u"Stopped"_s}});
        QTest::addColumn<QString>("signal");
        QTest::addColumn<QVariantList>("arguments");
        QTest::newRow("changed: nothing") << changed << QVariantList{};
        QTest::newRow("changed: map of text") << changed << QVariantList{name, ofText, QStringList()};
        QTest::newRow("changed: text for map") << changed << QVariantList{name, u"PlaybackStatus"_s, QStringList()};
        QTest::newRow("changed: numbers for map") << changed << QVariantList{name, QVariant::fromValue(QList<int>{1}), QStringList()};
        QTest::newRow("changed: number for name") << changed << QVariantList{5, QVariantMap(), QStringList()};
        QTest::newRow("changed: numbers for names") << changed << QVariantList{name, QVariantMap(), QVariant::fromValue(QList<int>{1})};
        QTest::newRow("changed: no names") << changed << QVariantList{name, QVariantMap{{u"PlaybackStatus"_s, u"Stopped"_s}}};
        QTest::newRow("seeked: nothing") << seeked << QVariantList{};
        QTest::newRow("seeked: text") << seeked << QVariantList{u"start"_s};
        QTest::newRow("seeked: fraction") << seeked << QVariantList{1.5};
        QTest::newRow("seeked: small number") << seeked << QVariantList{7};
        QTest::newRow("seeked: map") << seeked << QVariantList{ofText};
    }

    void survivesMalformedSignals()
    {
        QFETCH(QString, signal);
        QFETCH(QVariantList, arguments);

        QDBusConnection bus = QDBusConnection::sessionBus();
        FakePlayer fake;
        QVERIFY(bus.registerObject(u"/org/mpris/MediaPlayer2"_s, &fake, QDBusConnection::ExportAllProperties | QDBusConnection::ExportScriptableSlots));
        QVERIFY(bus.registerService(m_service));
        BrowserPlayer player;
        player.setBrowserPid(QCoreApplication::applicationPid());
        QTRY_COMPARE(player.track(), u"Duvet"_s);

        QDBusMessage message = QDBusMessage::createSignal(u"/org/mpris/MediaPlayer2"_s,
                                                          signal == u"Seeked"_s ? u"org.mpris.MediaPlayer2.Player"_s
                                                                                : u"org.freedesktop.DBus.Properties"_s,
                                                          signal);
        message.setArguments(arguments);
        QVERIFY(bus.send(message));
        // It goes on working, and the message before these left nothing.
        fake.seekTo(42000000);
        QTRY_COMPARE(player.position(), 42000000);
        QCOMPARE(player.playbackStatus(), 2);
        fake.announce({{u"PlaybackStatus"_s, u"Paused"_s}});
        QTRY_COMPARE(player.playbackStatus(), 3);

        QVERIFY(bus.unregisterService(m_service));
        bus.unregisterObject(u"/org/mpris/MediaPlayer2"_s);
    }

    void survivesMalformedAnswers_data()
    {
        qDBusRegisterMetaType<QMap<QString, QString>>();
        QTest::addColumn<QVariantList>("answer");
        QTest::newRow("nothing") << QVariantList{};
        QTest::newRow("text") << QVariantList{u"x"_s};
        QTest::newRow("map of text") << QVariantList{QVariant::fromValue(QMap<QString, QString>{{u"Identity"_s, u"x"_s}})};
        QTest::newRow("list") << QVariantList{QStringList{u"x"_s}};
        QTest::newRow("map, and more") << QVariantList{QVariantMap{{u"Metadata"_s, 5}, {u"Position"_s, QStringList{u"x"_s}}}, 5};
        QTest::newRow("map in a variant") << QVariantList{QVariant::fromValue(QDBusVariant(QVariantMap{{u"a"_s, 1}}))};
    }

    void survivesMalformedAnswers()
    {
        QFETCH(QVariantList, answer);
        QDBusConnection bus = QDBusConnection::sessionBus();
        OddPlayer odd;
        odd.answer = answer;
        QVERIFY(bus.registerVirtualObject(u"/org/mpris/MediaPlayer2"_s, &odd));
        QVERIFY(bus.registerService(m_service));
        BrowserPlayer player;
        player.setBrowserPid(QCoreApplication::applicationPid());
        QTRY_COMPARE(player.player(), &player);
        QTRY_VERIFY(odd.asked >= 2);
        player.updatePosition();
        player.Previous();
        QTRY_VERIFY(odd.asked >= 4);
        QTest::qWait(100);
        QCOMPARE(player.track(), QString());
        QCOMPARE(player.position(), 0);

        QVERIFY(bus.unregisterService(m_service));
        bus.unregisterObject(u"/org/mpris/MediaPlayer2"_s);
    }

    // The browser is back under the same name before anyone looked.
    void readsANewOwnerAfresh()
    {
        QDBusConnection bus = QDBusConnection::sessionBus();
        FakePlayer fake;
        QVERIFY(bus.registerObject(u"/org/mpris/MediaPlayer2"_s, &fake, QDBusConnection::ExportAllProperties | QDBusConnection::ExportScriptableSlots));
        QVERIFY(bus.registerService(m_service));
        BrowserPlayer player;
        player.setBrowserPid(QCoreApplication::applicationPid());
        QTRY_COMPARE(player.track(), u"Duvet"_s);

        fake.metadata = {{u"xesam:title"_s, u"Cyberia"_s}};
        fake.status = u"Stopped"_s;
        QVERIFY(bus.unregisterService(m_service));
        QVERIFY(bus.registerService(m_service));
        QTRY_COMPARE(player.track(), u"Cyberia"_s);
        QCOMPARE(player.playbackStatus(), 1);
        QCOMPARE(player.artist(), QString());

        QVERIFY(bus.unregisterService(m_service));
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
