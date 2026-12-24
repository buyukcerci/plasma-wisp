// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtTest

import "../../../package/contents/ui/events.js" as Events
import "../../../package/contents/ui/format.js" as Format

// Run with a Turkish desktop's language and formats.
TestCase {
    name: "Turkish"

    readonly property real now: 1800000000000

    function test_events(): void {
        compare(Events.countdown({ start: now + 12 * 60000 }, now, false), "12 dk sonra");
        compare(Events.countdown({ start: now + 95 * 60000 }, now, false), "1 sa 35 dk sonra");
        compare(Events.countdown({ start: now - 3 * 60000 }, now, false), "3 dk önce başladı");
        compare(Events.timeOfDay(new Date(2027, 0, 15, 14, 5).getTime()), "14:05");
    }

    function test_amounts(): void {
        compare(Format.bytes(1.2 * 1024 * 1024 * 1024), "1,2 GiB");
        compare(Format.remaining(3900), "1 sa 5 dk kaldı");
        compare(Format.percent(42), "%42");
    }
}
