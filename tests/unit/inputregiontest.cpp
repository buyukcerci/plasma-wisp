/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "inputregion.h"

#include <QTest>
#include <QWindow>

class InputRegionTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void masksTheWindow()
    {
        QWindow window;
        window.resize(500, 300);
        InputRegion region;
        region.setWindow(&window);

        region.setRect(QRectF(162.4, 0, 176, 14.2));
        // Rounded outwards.
        QCOMPARE(window.mask().boundingRect(), QRect(162, 0, 177, 15));

        region.setRect(QRectF(100, 0, 300, 50));
        QCOMPARE(window.mask().boundingRect(), QRect(100, 0, 300, 50));
    }

    void emptyTakesNoPixelOfTheWindow()
    {
        QWindow window;
        window.resize(500, 300);
        InputRegion region;
        region.setWindow(&window);
        region.setRect(QRectF(0, 0, 0, 0));

        // An empty mask would mean the whole window takes input.
        QVERIFY(!window.mask().isEmpty());
        QVERIFY(!window.mask().intersects(QRect(QPoint(0, 0), window.size())));
    }
};

QTEST_MAIN(InputRegionTest)

#include "inputregiontest.moc"
