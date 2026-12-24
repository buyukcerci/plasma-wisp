/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "launcherentries.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QSignalSpy>
#include <QTest>

#include <limits>

using namespace Qt::StringLiterals;

class LauncherEntriesTest : public QObject
{
    Q_OBJECT

private:
    // What an app's com.canonical.Unity.LauncherEntry.Update broadcast does.
    static void send(LauncherEntries &model, const QString &appUri, const QVariantMap &properties)
    {
        QVERIFY(QMetaObject::invokeMethod(&model,
                                          "update",
                                          Q_ARG(QString, appUri),
                                          Q_ARG(QVariantMap, properties),
                                          Q_ARG(QDBusMessage, QDBusMessage())));
    }

    // The same, sent over the session bus by an app of its own.
    static void broadcast(const QDBusConnection &app, const QString &appUri, const QVariantMap &properties)
    {
        QDBusMessage signal = QDBusMessage::createSignal(u"/com/canonical/unity/launcherentry/1"_s,
                                                         u"com.canonical.Unity.LauncherEntry"_s,
                                                         u"Update"_s);
        signal << appUri << properties;
        QVERIFY(app.send(signal));
    }

    static QDBusConnection connectApp(const QString &name)
    {
        return QDBusConnection::connectToBus(QDBusConnection::SessionBus, name);
    }

    static QVariant role(const LauncherEntries &model, int row, int role)
    {
        return model.data(model.index(row, 0), role);
    }

private Q_SLOTS:
    void desktopEntryFromUri_data()
    {
        QTest::addColumn<QString>("uri");
        QTest::addColumn<QString>("entry");
        QTest::newRow("full") << u"application://brave-browser.desktop"_s << u"brave-browser"_s;
        QTest::newRow("file name") << u"org.kde.dolphin.desktop"_s << u"org.kde.dolphin"_s;
        QTest::newRow("bare") << u"firefox"_s << u"firefox"_s;
    }

    void desktopEntryFromUri()
    {
        QFETCH(QString, uri);
        QFETCH(QString, entry);
        QCOMPARE(LauncherEntries::desktopEntryFromUri(uri), entry);
    }

    void addsAndUpdatesRows()
    {
        LauncherEntries model;
        QSignalSpy countChanged(&model, &LauncherEntries::countChanged);

        send(model, u"application://brave-browser.desktop"_s, {{u"progress"_s, 0.425}, {u"progress-visible"_s, true}});
        QCOMPARE(model.rowCount(), 1);
        QCOMPARE(countChanged.count(), 1);
        QCOMPARE(role(model, 0, LauncherEntries::DesktopEntryRole).toString(), u"brave-browser"_s);
        QCOMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), 43);
        QCOMPARE(role(model, 0, LauncherEntries::ProgressVisibleRole).toBool(), true);

        // The same app again: the row changes, no new row.
        QSignalSpy dataChanged(&model, &QAbstractItemModel::dataChanged);
        send(model, u"application://brave-browser.desktop"_s, {{u"progress"_s, 0.9}});
        QCOMPARE(model.rowCount(), 1);
        QCOMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), 90);
        QCOMPARE(dataChanged.count(), 1);
        // Keys left out keep their values.
        QCOMPARE(role(model, 0, LauncherEntries::ProgressVisibleRole).toBool(), true);

        // Nothing changes: no signal.
        send(model, u"application://brave-browser.desktop"_s, {{u"progress"_s, 0.901}});
        QCOMPARE(dataChanged.count(), 1);

        send(model, u"application://org.kde.dolphin.desktop"_s, {{u"count"_s, 3}, {u"count-visible"_s, true}});
        QCOMPARE(model.rowCount(), 2);
        QCOMPARE(role(model, 1, LauncherEntries::CountRole).toInt(), 3);
        QCOMPARE(role(model, 1, LauncherEntries::CountVisibleRole).toBool(), true);
    }

    void clampsValues()
    {
        LauncherEntries model;
        send(model, u"a.desktop"_s, {{u"progress"_s, 7.0}, {u"count"_s, qint64(1) << 40}});
        QCOMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), 100);
        QCOMPARE(role(model, 0, LauncherEntries::CountRole).toInt(), std::numeric_limits<int>::max());

        send(model, u"a.desktop"_s, {{u"progress"_s, -1.0}, {u"count"_s, -5}});
        QCOMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), 0);
        QCOMPARE(role(model, 0, LauncherEntries::CountRole).toInt(), 0);

        send(model, u"a.desktop"_s, {{u"progress"_s, 0.5}});
        send(model, u"a.desktop"_s, {{u"progress"_s, std::numeric_limits<double>::quiet_NaN()}});
        QCOMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), 0);
    }

    // Plasma tells a KDE job's progress for its app too: the job itself is
    // shown, so this would be the same thing twice.
    void ignoresJobsPlasmaPassesOn()
    {
        LauncherEntries model;
        send(model, u"application://org.kde.dolphin.desktop"_s,
             {{u"progress"_s, 0.4}, {u"progress-visible"_s, true}, {u"proxied-for"_s, u"kuiserver"_s}});
        QCOMPARE(model.rowCount(), 0);

        // The app's own progress carries on through them.
        send(model, u"application://org.kde.dolphin.desktop"_s, {{u"progress"_s, 0.4}, {u"progress-visible"_s, true}});
        send(model, u"application://org.kde.dolphin.desktop"_s,
             {{u"progress"_s, 0.9}, {u"progress-visible"_s, false}, {u"proxied-for"_s, u"kuiserver"_s}});
        QCOMPARE(model.rowCount(), 1);
        QCOMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), 40);
        QCOMPARE(role(model, 0, LauncherEntries::ProgressVisibleRole).toBool(), true);
    }

    void rowGoesWithItsApp()
    {
        if (!QDBusConnection::sessionBus().isConnected()) {
            QSKIP("no session bus");
        }
        LauncherEntries model;
        const QVariantMap progress{{u"progress"_s, 0.4}, {u"progress-visible"_s, true}};
        {
            const QDBusConnection app = connectApp(u"browser"_s);
            broadcast(app, u"application://brave-browser.desktop"_s, progress);
            QTRY_COMPARE(model.rowCount(), 1);
            // Not at once, as one that only came to send this, but soon.
            QTest::qWait(1000);
            QCOMPARE(model.rowCount(), 1);
        }
        QDBusConnection::disconnectFromBus(u"browser"_s);
        QTRY_COMPARE(model.rowCount(), 0);
    }

    // A script that runs "gdbus emit" for each step.
    void rowOfAShortLivedSenderGoesInAWhile()
    {
        if (!QDBusConnection::sessionBus().isConnected()) {
            QSKIP("no session bus");
        }
        LauncherEntries model;
        model.setOrphanTimeout(1200);
        for (const double progress : {0.2, 0.4, 0.6}) {
            {
                const QDBusConnection step = connectApp(u"step"_s);
                broadcast(step, u"application://backup.desktop"_s, {{u"progress"_s, progress}, {u"progress-visible"_s, true}});
                QVERIFY(step.interface()->isServiceRegistered(step.baseService()));
            }
            QDBusConnection::disconnectFromBus(u"step"_s);
            QTRY_COMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), qRound(progress * 100));
            QTest::qWait(700);
            QCOMPARE(model.rowCount(), 1);
        }
        // Stopped halfway.
        QTRY_COMPARE_WITH_TIMEOUT(model.rowCount(), 0, 3000);
    }

    // The browser quits and starts again before it is looked up.
    void rowFollowsANewSender()
    {
        if (!QDBusConnection::sessionBus().isConnected()) {
            QSKIP("no session bus");
        }
        LauncherEntries model;
        const QVariantMap progress{{u"progress"_s, 0.4}, {u"progress-visible"_s, true}};
        {
            const QDBusConnection first = connectApp(u"first"_s);
            const QDBusConnection second = connectApp(u"second"_s);
            broadcast(first, u"application://brave-browser.desktop"_s, progress);
            QTRY_COMPARE(model.rowCount(), 1);
            broadcast(second, u"application://brave-browser.desktop"_s, {{u"progress"_s, 0.7}});
            QTRY_COMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), 70);
        }
        QTest::qWait(1000);
        QDBusConnection::disconnectFromBus(u"first"_s);
        QTest::qWait(300);
        QCOMPARE(model.rowCount(), 1);
        QDBusConnection::disconnectFromBus(u"second"_s);
        QTRY_COMPARE(model.rowCount(), 0);
    }

    // Any program can send this, and QtDBus aborts the process when what comes
    // doesn't fit the slot: a typing mistake in a script must not take the
    // shell down.
    void survivesMalformedUpdates_data()
    {
        qDBusRegisterMetaType<QMap<QString, QString>>();
        qDBusRegisterMetaType<QMap<QString, double>>();
        qDBusRegisterMetaType<QMap<int, QString>>();
        qDBusRegisterMetaType<QList<int>>();

        const QString app = u"application://brave-browser.desktop"_s;
        QTest::addColumn<QVariantList>("arguments");
        QTest::newRow("nothing") << QVariantList{};
        QTest::newRow("app only") << QVariantList{app};
        QTest::newRow("number for app") << QVariantList{5, QVariantMap{{u"progress"_s, 0.5}}};
        QTest::newRow("text for map") << QVariantList{app, u"progress"_s};
        QTest::newRow("number for map") << QVariantList{app, 0.5};
        QTest::newRow("map of text") << QVariantList{app, QVariant::fromValue(QMap<QString, QString>{{u"progress"_s, u"0.5"_s}})};
        QTest::newRow("map of numbers") << QVariantList{app, QVariant::fromValue(QMap<QString, double>{{u"progress"_s, 0.5}})};
        QTest::newRow("map by number") << QVariantList{app, QVariant::fromValue(QMap<int, QString>{{1, u"x"_s}})};
        QTest::newRow("list of text") << QVariantList{app, QStringList{u"progress"_s, u"0.5"_s}};
        QTest::newRow("list of numbers") << QVariantList{app, QVariant::fromValue(QList<int>{1, 2, 3})};
        QTest::newRow("one too many") << QVariantList{app, QVariantMap{{u"progress"_s, 0.5}}, 5};
        QTest::newRow("wrong way round") << QVariantList{QVariantMap{{u"progress"_s, 0.5}}, app};
    }

    void survivesMalformedUpdates()
    {
        QFETCH(QVariantList, arguments);
        LauncherEntries model;
        const QDBusConnection app = connectApp(u"malformed"_s);
        QDBusMessage signal = QDBusMessage::createSignal(u"/com/canonical/unity/launcherentry/1"_s,
                                                         u"com.canonical.Unity.LauncherEntry"_s,
                                                         u"Update"_s);
        signal.setArguments(arguments);
        QVERIFY(app.send(signal));
        // It goes on working, and the message before this one left nothing.
        broadcast(app, u"application://firefox.desktop"_s, {{u"progress"_s, 0.3}});
        QTRY_COMPARE(model.rowCount(), 1);
        QCOMPARE(role(model, 0, LauncherEntries::DesktopEntryRole).toString(), u"firefox"_s);
        QDBusConnection::disconnectFromBus(u"malformed"_s);
    }

    // The right kind of message, with values that make no sense.
    void survivesMalformedValues()
    {
        qDBusRegisterMetaType<QMap<QString, QString>>();
        LauncherEntries model;
        const QDBusConnection app = connectApp(u"malformed"_s);
        const QVariantList odd{u"half"_s,
                               QStringList{u"a"_s},
                               QVariantMap{{u"a"_s, 1}},
                               QVariant::fromValue(QMap<QString, QString>{{u"a"_s, u"b"_s}}),
                               std::numeric_limits<double>::quiet_NaN()};
        for (const QVariant &value : odd) {
            broadcast(app,
                      u"application://firefox.desktop"_s,
                      {{u"progress"_s, value}, {u"progress-visible"_s, value}, {u"count"_s, value}, {u"urgent"_s, value}});
        }
        broadcast(app, u"application://brave-browser.desktop"_s, {{u"progress"_s, 0.3}});
        QTRY_COMPARE(model.rowCount(), 2);
        QCOMPARE(role(model, 0, LauncherEntries::ProgressRole).toInt(), 0);
        QCOMPARE(role(model, 1, LauncherEntries::ProgressRole).toInt(), 30);
        QDBusConnection::disconnectFromBus(u"malformed"_s);
    }

    void ignoresEmptyUri()
    {
        LauncherEntries model;
        send(model, QString(), {{u"progress"_s, 0.5}});
        QCOMPARE(model.rowCount(), 0);
    }
};

QTEST_GUILESS_MAIN(LauncherEntriesTest)

#include "launcherentriestest.moc"
