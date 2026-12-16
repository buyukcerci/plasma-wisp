/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "launcherentries.h"

#include <QDBusMessage>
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

    void ignoresEmptyUri()
    {
        LauncherEntries model;
        send(model, QString(), {{u"progress"_s, 0.5}});
        QCOMPARE(model.rowCount(), 0);
    }
};

QTEST_GUILESS_MAIN(LauncherEntriesTest)

#include "launcherentriestest.moc"
