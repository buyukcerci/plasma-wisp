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
        compare(Events.meetingLink("https://example.org/doc then https://teams.microsoft.com/l/meetup-join/19%3ax/0"),
                "https://teams.microsoft.com/l/meetup-join/19%3ax/0");
        compare(Events.meetingLink(undefined), "");
    }

    function test_meetingLinkKinds_data(): var {
        return [
            { link: "https://meet.google.com/abc-defg-hij", meeting: true },
            { link: "https://meet.google.com/abc-defg-hij?authuser=0&hs=122", meeting: true },
            { link: "https://meet.google.com/lookup/abcdef123", meeting: true },
            { link: "https://meet.google.com/linkredirect?dest=https://example.org", meeting: false },
            { link: "https://meet.google.com/", meeting: false },
            { link: "https://meet.google.com/abc-defg-hij/", meeting: true },
            { link: "https://meet.google.com/abc-defg-hij/more", meeting: false },
            // Pages the browser would open instead.
            { link: "https://meet.google.com/abc-defg-hij/../linkredirect?dest=https://example.org", meeting: false },
            { link: "https://zoom.us/j/1/../../download", meeting: false },
            { link: "https://zoom.us/j/1/%2E./%2e%2E/download", meeting: false },
            { link: "https://teams.microsoft.com/meet/1\\..\\..\\downloads", meeting: false },
            { link: "https://acme.webex.com/meet/..", meeting: false },
            { link: "https://meet.jit.si/Wisp..Room", meeting: true },
            { link: "https://zoom.us/j/1?back=/../x", meeting: true },
            { link: "https://zoom.us/j/1234567890", meeting: true },
            { link: "https://us02web.zoom.us/w/123?tk=x", meeting: true },
            { link: "https://acme.zoom.us/my/ali", meeting: true },
            { link: "https://zoom.us/download", meeting: false },
            { link: "https://support.zoom.us/hc/en-us", meeting: false },
            { link: "https://teams.microsoft.com/meet/123?p=x", meeting: true },
            { link: "https://teams.live.com/meet/9876", meeting: true },
            { link: "https://teams.microsoft.com/downloads", meeting: false },
            { link: "https://acme.webex.com/meet/ali", meeting: true },
            { link: "https://acme.webex.com/acme/j.php?MTID=m1", meeting: true },
            { link: "https://www.webex.com/downloads.html", meeting: false },
            { link: "https://meet.jit.si/WispRoom", meeting: true },
            { link: "https://meet.jit.si", meeting: false },
            { link: "https://whereby.com/wisp", meeting: true },
            { link: "https://whereby.com/blog/", meeting: false },
        ].map(row => Object.assign({ tag: row.link }, row));
    }

    function test_meetingLinkKinds(data: var): void {
        compare(Events.isMeetingLink(data.link), data.meeting);
        compare(Events.meetingLink("Hi, " + data.link + " .\nBye"), data.meeting ? data.link : "");
    }

    function test_meetingLinkInHtml(): void {
        compare(Events.meetingLink("<a href=\"https://acme.webex.com/acme/j.php?MTID=m1&amp;pwd=X\">Join</a>"),
                "https://acme.webex.com/acme/j.php?MTID=m1&pwd=X");
        compare(Events.meetingLink("https://meet.google.com/abc-defg-hij&nbsp;(video)"),
                "https://meet.google.com/abc-defg-hij");
        // The first that is a meeting, not the first of the service.
        compare(Events.meetingLink("Get Zoom: https://zoom.us/download. Join: https://zoom.us/j/1!"),
                "https://zoom.us/j/1");
    }

    // The text is whatever the sender of an invitation wrote; reading it
    // blocks the shell.
    function test_longTextIsQuick(): void {
        const started = Date.now();
        const marks = "!".repeat(90000);
        compare(Events.meetingLink("https://zoom.us/j/1" + marks + "x"), "");
        compare(Events.meetingLink("https://zoom.us/" + marks), "");
        compare(Events.meetingLink("https://zoom.us/j/1".repeat(20000)), "");
        compare(Events.meetingLink("&".repeat(200000)), "");
        verify(Date.now() - started < 1000, `took ${Date.now() - started} ms`);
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

        // Dismissed: it doesn't come back as the next one either.
        picked = Events.pick(events, now, 5 * minute, 10 * minute, [Events.key(soon)]);
        compare(picked.current, null);
        compare(picked.next, later);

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
        compare(Events.countdown({ start: now + 60 * minute }, now, false), "in 1 h");
        compare(Events.countdown({ start: now + 61 * minute }, now, false), "in 1 h 1 min");
        compare(Events.countdown({ start: now + 30000 }, now, false), "in 1 min");
        compare(Events.countdown({ start: now - 30000 }, now, false), "Now");
        compare(Events.countdown({ start: now - 3 * minute }, now, false), "Started 3 min ago");
        compare(Events.countdown({ start: now - 3 * minute }, now, true), "Now");
    }

    function test_timeRange(): void {
        const day = new Date(2027, 0, 15, 9, 5).getTime();
        const nine = new Date(day).toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
        const ten = new Date(day + 60 * minute).toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
        compare(Events.timeOfDay(day), nine);
        compare(Events.timeRange({ start: day, end: day + 60 * minute }), `${nine} – ${ten}`);
        compare(Events.timeRange({ start: day, end: day }), nine);
    }

    function test_days(): void {
        const evening = new Date(2027, 0, 31, 23, 59, 30).getTime();
        compare(Events.nextDay(evening), new Date(2027, 1, 1).getTime());
        compare(Events.noon(evening, 0), new Date(2027, 0, 31, 12));
        compare(Events.noon(evening, 1), new Date(2027, 1, 1, 12));
    }

    function test_nextChange(): void {
        compare(Events.nextChange({ current: { start: now + 90500 }, wake: 0 }, now, minute), 30550);
        compare(Events.nextChange({ current: null, wake: now + 200 }, now, minute), 1000);
        compare(Events.nextChange({ current: null, wake: 0 }, now, minute), minute + 50);
    }
}
