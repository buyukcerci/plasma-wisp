/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "clockwatch.h"

#include <QSignalSpy>
#include <QTest>

// The clock itself can't be set here (that takes root); this checks that the
// kernel accepts the watch and that nothing fires without a jump.
class ClockWatchTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void watchesOnlyWhileEnabled()
    {
        ClockWatch watch;
        QSignalSpy jumped(&watch, &ClockWatch::jumped);
        QVERIFY(!watch.isWatching());

        watch.setEnabled(true);
        QVERIFY(watch.isWatching());
        QTest::qWait(200);
        QCOMPARE(jumped.count(), 0);

        watch.setEnabled(false);
        QVERIFY(!watch.isWatching());
        watch.setEnabled(true);
        QVERIFY(watch.isWatching());
    }
};

QTEST_GUILESS_MAIN(ClockWatchTest)

#include "clockwatchtest.moc"
