// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtTest

import "../../../package/contents/ui/events.js" as Events

TestCase {
    name: "Events"

    readonly property real now: 1800000000000
    readonly property int minute: 60000

    function test_meetingLink(): void {
        compare(Events.meetingLink("Join: https://us02web.zoom.us/j/123?pwd=x."),
                "https://us02web.zoom.us/j/123?pwd=x");
        compare(Events.meetingLink("<a href=\"https://meet.google.com/abc-defg-hij\">Join</a>"),
                "https://meet.google.com/abc-defg-hij");
        // Only https links, and only on the services' own hosts.
        compare(Events.meetingLink("http://meet.google.com/abc"), "");
        compare(Events.meetingLink("https://meet.google.com.example.net/abc"), "");
        compare(Events.meetingLink("https://evilzoom.us/j/1"), "");
        compare(Events.meetingLink("https://example.org/doc then https://teams.microsoft.com/l/x"),
                "https://teams.microsoft.com/l/x");
        compare(Events.meetingLink(undefined), "");
    }

    function test_meetingService(): void {
        compare(Events.meetingService("https://meet.google.com/abc"), "Google Meet");
        compare(Events.meetingService("https://us02web.zoom.us/j/1"), "Zoom");
        compare(Events.meetingService("https://teams.microsoft.com/l/x"), "Teams");
        compare(Events.meetingService("https://meet.jit.si/room"), "Jitsi Meet");
    }

    function test_pick(): void {
        const soon = { title: "Standup", start: now + 3 * minute, end: now + 33 * minute };
        const later = { title: "Review", start: now + 60 * minute, end: now + 90 * minute };
        const allDay = { title: "Holiday", start: now - 60 * minute, end: now + 600 * minute, allDay: true };
        const events = [later, allDay, soon, Object.assign({}, soon)];

        let picked = Events.pick(events, now, 5 * minute, 10 * minute, []);
        compare(picked.current, soon);
        compare(picked.next, later);
        compare(picked.wake, now + 3 * minute);

        // Dismissed: it is only the next one.
        picked = Events.pick(events, now, 5 * minute, 10 * minute, [Events.key(soon)]);
        compare(picked.current, null);
        compare(picked.next, soon);

        // Ten minutes after it started, it is gone.
        picked = Events.pick(events, now + 13 * minute, 5 * minute, 10 * minute, []);
        compare(picked.current, null);
        compare(picked.next, later);

        compare(Events.pick([], now, 5 * minute, 10 * minute, []).wake, 0);
    }

    function test_countdown(): void {
        compare(Events.countdown({ start: now + 12 * minute }, now, false), "in 12 min");
        compare(Events.countdown({ start: now + 12 * minute }, now, true), "12 min");
        compare(Events.countdown({ start: now + 90 * minute }, now, false), "in 1 h 30 min");
        compare(Events.countdown({ start: now + 90 * minute }, now, true), "1 h");
        compare(Events.countdown({ start: now + 30000 }, now, false), "in 1 min");
        compare(Events.countdown({ start: now - 30000 }, now, false), "Now");
        compare(Events.countdown({ start: now - 3 * minute }, now, false), "Started 3 min ago");
        compare(Events.countdown({ start: now - 3 * minute }, now, true), "Now");
    }

    function test_nextChange(): void {
        compare(Events.nextChange({ current: { start: now + 90500 }, wake: 0 }, now, minute), 30550);
        compare(Events.nextChange({ current: null, wake: now + 200 }, now, minute), 1000);
        compare(Events.nextChange({ current: null, wake: 0 }, now, minute), minute + 50);
    }
}
