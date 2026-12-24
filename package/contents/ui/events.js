// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

// Helpers for calendar events (CalendarSource.qml): which one to show, its
// meeting link, and how long until it starts.
//
// Not a ".pragma library": i18n() is only there for scripts that share the
// context of the QML file that imports them.

// Video meeting services whose links get a Join button, by host and by what
// the path of a meeting looks like. Only https links that match both count,
// so a stray link in an invitation (Zoom's download page, a help article) is
// never offered as "Join".
const meetings = [
    { host: /^meet\.google\.com$/, path: /^\/(lookup\/[\w-]+|[a-z]{3}-?[a-z]{4}-?[a-z]{3})\/?([?#]|$)/i },
    { host: /^([a-z0-9-]+\.)*zoom(\.us|gov\.com)$/, path: /^\/(j|s|w|my|wc)\/[^\/?#]/i },
    { host: /^teams\.(microsoft|live)\.com$/, path: /^\/(l\/meetup-join|meet)\/[^\/?#]/i },
    { host: /^([a-z0-9-]+\.)*webex\.com$/, path: /^\/((meet|join)\/[^\/?#]|[^?#]*(\/j\.php\?|\/joinservice\/|\/meeting\/))/i },
    { host: /^meet\.jit\.si$/, path: /^\/[^\/?#]/ },
    { host: /^([a-z0-9-]+\.)*whereby\.com$/, path: /^\/(?!(information|blog|user|org)([\/?#]|$))[^\/?#]/i },
];

// Longer than any real meeting link or invitation: the text comes from
// whoever sent it, and reading it must not take long.
const longestLink = 2048;
const longestText = 100000;

// A "." or ".." in a path, with which a browser goes to another page than the
// path begins with. It takes "\" for "/", and "%2e" for ".".
const dots = /[\/\\](\.|%2e){1,2}([\/\\?#]|$)/i;

// Whether link is a video meeting's.
function isMeetingLink(link) {
    const parts = /^https:\/\/([^\/?#]+)([^?#]*)(.*)$/i.exec(String(link || ""));
    return parts !== null && link.length <= longestLink && !dots.test(parts[2])
        && meetings.some(service => service.host.test(parts[1].toLowerCase()) && service.path.test(parts[2] + parts[3]));
}

// The first video meeting link in some text (an event's description or
// title), or "". The text may be HTML, with "&amp;" in its links.
function meetingLink(text) {
    const readable = String(text || "").slice(0, longestText)
        .replace(/&(nbsp|lt|gt|quot|#39|apos);/gi, " ").replace(/&amp;/gi, "&");
    for (const raw of readable.match(/https:\/\/[^\s<>"'()\[\]]+/gi) || []) {
        // The punctuation of the sentence around it. Not with a regular
        // expression: on a long run of it, one takes ages.
        let end = raw.length;
        while (end > 0 && ".,;:!?".includes(raw[end - 1])) {
            --end;
        }
        const link = raw.slice(0, end);
        if (isMeetingLink(link)) {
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
// - A dismissed event is not the next one either: it was hidden.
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
        if (now >= until || (dismissed || []).includes(key(event))) {
            continue;
        }
        if (current === null && now >= event.start - leadMs) {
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
            if (short) {
                return i18nc("time until an event, short: hours", "%1 h", hours);
            }
            return minutes % 60 === 0 ? i18nc("time until an event: hours", "in %1 h", hours)
                : i18nc("time until an event: hours, minutes", "in %1 h %2 min", hours, minutes % 60);
        }
        return short ? i18nc("time until an event, short: minutes", "%1 min", minutes)
            : i18nc("time until an event: minutes", "in %1 min", minutes);
    }
    if (minutes === 0 || short) {
        return i18nc("an event starts now", "Now");
    }
    return i18nc("an event started this many minutes ago", "Started %1 min ago", -minutes);
}

// Noon of the day that is offset days after time's (ms since the epoch).
// Stands for that day. Its midnight doesn't: in some time zones daylight
// saving time starts at midnight, and the one asked for is the evening before.
function noon(time, offset) {
    const day = new Date(time);
    return new Date(day.getFullYear(), day.getMonth(), day.getDate() + offset, 12);
}

// When the day after time's begins, in ms since the epoch.
function nextDay(time) {
    const tomorrow = noon(time, 1);
    const at = hour => new Date(tomorrow.getFullYear(), tomorrow.getMonth(), tomorrow.getDate(), hour);
    const midnight = at(0);
    return (midnight.getDate() === tomorrow.getDate() ? midnight : at(1)).getTime();
}

// A time of day in the desktop's format ("14:00", "2:00 PM").
function timeOfDay(time) {
    // Locale.ShortFormat (1). Not Qt.formatTime(): it always writes AM and
    // PM in English.
    return new Date(time).toLocaleTimeString(Qt.locale(), 1);
}

// "14:00 – 14:30", in the desktop's time format.
function timeRange(event) {
    const start = timeOfDay(event.start);
    if (!(event.end > event.start)) {
        return start;
    }
    return start + " – " + timeOfDay(event.end);
}
