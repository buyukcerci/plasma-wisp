// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

// Helpers for calendar events (CalendarSource.qml): which one to show, its
// meeting link, and how long until it starts.

.pragma library

// Video meeting services whose links get a Join button. Only https links on
// these hosts count, so a stray link in an invitation is never offered as
// "Join".
const meetingHosts = [
    /^meet\.google\.com$/,
    /^([a-z0-9-]+\.)*zoom\.us$/,
    /^([a-z0-9-]+\.)*zoomgov\.com$/,
    /^teams\.microsoft\.com$/,
    /^teams\.live\.com$/,
    /^([a-z0-9-]+\.)*webex\.com$/,
    /^meet\.jit\.si$/,
    /^([a-z0-9-]+\.)*whereby\.com$/,
];

// The first video meeting link in some text (an event's description or
// title), or "".
function meetingLink(text) {
    const links = String(text || "").match(/https:\/\/[^\s<>"'()\[\]]+/gi) || [];
    for (const raw of links) {
        const link = raw.replace(/[.,;:!?]+$/, "");
        const host = link.slice("https://".length).split(/[\/?#]/)[0].toLowerCase();
        if (meetingHosts.some(pattern => pattern.test(host))) {
            return link;
        }
    }
    return "";
}

// The name of a meeting link's service, for the expanded capsule.
function meetingService(link) {
    const host = String(link || "").slice("https://".length).split(/[\/?#]/)[0].toLowerCase();
    if (host === "meet.google.com") {
        return "Google Meet";
    }
    if (/zoom(gov)?\.(us|com)$/.test(host)) {
        return "Zoom";
    }
    if (host.startsWith("teams.")) {
        return "Teams";
    }
    if (host.endsWith("webex.com")) {
        return "Webex";
    }
    if (host === "meet.jit.si") {
        return "Jitsi Meet";
    }
    if (host.endsWith("whereby.com")) {
        return "Whereby";
    }
    return host;
}

// What identifies an event between two reads: the plugin gives no id.
function key(event) {
    return event.title + "@" + event.start;
}

// From the events of today and tomorrow ({title, description, start, end,
// allDay, color}, times in ms), the one to show now (current) and the next
// one to start after now (next), or null for either; and wake, the next
// moment either of them can change (or 0).
// - An event shows from leadMs before it starts until graceMs after (or
//   until it ends, if that is sooner), unless dismissed (keys of dismissed
//   events).
// - All-day events never show: there is no time to count down to.
// - Of two at once, the one starting first.
function pick(events, now, leadMs, graceMs, dismissed) {
    const seen = {};
    const timed = [];
    for (const event of events || []) {
        if (event.allDay || !(event.start > 0)) {
            continue;
        }
        // A multi-day event comes once for each day.
        const k = key(event);
        if (seen[k]) {
            continue;
        }
        seen[k] = true;
        timed.push(event);
    }
    timed.sort((a, b) => a.start - b.start || String(a.title).localeCompare(String(b.title)));

    let current = null;
    let next = null;
    let wake = 0;
    for (const event of timed) {
        const until = shownUntil(event, graceMs);
        for (const moment of [event.start - leadMs, event.start, until]) {
            if (moment > now && (wake === 0 || moment < wake)) {
                wake = moment;
            }
        }
        if (now >= until) {
            continue;
        }
        if (current === null && now >= event.start - leadMs && !(dismissed || []).includes(key(event))) {
            current = event;
        } else if (next === null && event.start > now && event !== current) {
            next = event;
        }
    }
    return { current: current, next: next, wake: wake };
}

// When an event stops showing.
function shownUntil(event, graceMs) {
    return event.end > event.start ? Math.min(event.start + graceMs, event.end) : event.start + graceMs;
}

// Milliseconds from now until the shown event's countdown changes its minute,
// or the events shown change (picked.wake). At least a second, at most maxMs.
function nextChange(picked, now, maxMs) {
    let wait = maxMs;
    const current = picked.current;
    if (current) {
        const toStart = current.start - now;
        // The countdown shows whole minutes, rounded up.
        const step = toStart > 0 ? (toStart % 60000 || 60000) : 60000 - ((now - current.start) % 60000);
        wait = Math.min(wait, step);
    }
    if (picked.wake > now) {
        wait = Math.min(wait, picked.wake - now);
    }
    return Math.max(1000, Math.round(wait) + 50);
}

// Whole minutes until start, rounded up; 0 or less once it has started.
function minutesUntil(event, now) {
    return Math.ceil((event.start - now) / 60000);
}

// How long until it starts, as the capsule says it: "in 12 min", "Now",
// "Started 3 min ago". Short, for the chip next to music: "12 min", "Now".
function countdown(event, now, short) {
    const minutes = minutesUntil(event, now);
    if (minutes > 0) {
        if (minutes >= 60) {
            const hours = Math.floor(minutes / 60);
            return short ? qsTr("%1 h").arg(hours) : qsTr("in %1 h %2 min").arg(hours).arg(minutes % 60);
        }
        return short ? qsTr("%1 min").arg(minutes) : qsTr("in %1 min").arg(minutes);
    }
    if (minutes === 0 || short) {
        return qsTr("Now");
    }
    return qsTr("Started %1 min ago").arg(-minutes);
}

// "14:00 – 14:30", in the desktop's time format.
function timeRange(event) {
    // Locale.ShortFormat (1): the enum is not reachable from a .pragma library.
    const format = Qt.locale().timeFormat(1);
    const start = Qt.formatTime(new Date(event.start), format);
    if (!(event.end > event.start)) {
        return start;
    }
    return start + " – " + Qt.formatTime(new Date(event.end), format);
}
