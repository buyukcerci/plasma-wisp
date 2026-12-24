// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtTest

import "../../../package/contents/ui/events.js" as Events

// Run in the time zone of Beirut, where the clocks go from midnight to one
// o'clock on the last Sunday of March: that day has no midnight.
TestCase {
    name: "Midnight"

    readonly property real minute: 60000
    // One o'clock on Sunday, 28 March 2027, a minute after 23:59.
    readonly property real sunday: Date.UTC(2027, 2, 27, 22)

    function initTestCase(): void {
        if (new Date(sunday - minute).getHours() !== 23 || new Date(sunday).getHours() !== 1) {
            skip("This system doesn't know Beirut's time.");
        }
    }

    function test_nextDay(): void {
        for (const before of [1, 60, 23 * 60]) {
            compare(Events.nextDay(sunday - before * minute), sunday);
        }
        compare(Events.nextDay(sunday), sunday + 23 * 60 * minute);
        compare(Events.nextDay(sunday + 5 * 60 * minute), sunday + 23 * 60 * minute);
    }

    function test_noon(): void {
        compare(Events.noon(sunday - minute, 0).getDate(), 27);
        compare(Events.noon(sunday - minute, 1).getDate(), 28);
        compare(Events.noon(sunday, 0).getDate(), 28);
        compare(Events.noon(sunday, 1).getDate(), 29);
    }
}
