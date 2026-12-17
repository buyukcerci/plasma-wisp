// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

// Small text helpers for the activity rows.

.pragma library

// A byte count in binary units, as Plasma shows them: "512 MiB", "1.2 GiB".
function bytes(count) {
    const units = ["B", "KiB", "MiB", "GiB", "TiB"];
    let value = Math.max(0, Number(count) || 0);
    let unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
        value /= 1024;
        ++unit;
    }
    const decimals = unit === 0 || value >= 100 ? 0 : 1;
    return value.toFixed(decimals) + " " + units[unit];
}

// Time left, rounded the way people say it: "8 s left", "3 min left",
// "1 h 5 min left". Empty when unknown.
function remaining(seconds) {
    if (!(seconds > 0) || !isFinite(seconds)) {
        return "";
    }
    if (seconds < 60) {
        return qsTr("%1 s left").arg(Math.max(1, Math.round(seconds)));
    }
    const minutes = Math.round(seconds / 60);
    if (minutes < 60) {
        return qsTr("%1 min left").arg(minutes);
    }
    return qsTr("%1 h %2 min left").arg(Math.floor(minutes / 60)).arg(minutes % 60);
}

// Rich text (a job's text can hold links, a notification's body line
// breaks) as plain text on one line.
function plain(text) {
    return String(text || "")
        .replace(/<br\s*\/?>|<\/p>/gi, " ")
        .replace(/<[^>]*>/g, "")
        .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
        .replace(/&#39;/g, "'").replace(/&apos;/g, "'").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&")
        .replace(/\s+/g, " ").trim();
}

// "a · b · c", leaving out empty parts.
function joined(parts) {
    return parts.filter(part => part && String(part).length > 0).join(" · ");
}

// Rich text as plain lines, split where it breaks lines.
function lines(text) {
    return String(text || "")
        .split(/<br\s*\/?>|<\/p>|\n/i)
        .map(line => plain(line))
        .filter(line => line.length > 0);
}

// Matches any of words as a whole part of an app's name or desktop entry:
// "kube" matches "org.kde.kube" but not "kubectl", "edge" matches
// "microsoft-edge" but not "knowledge". Parts are split by anything but a
// letter or a digit; a digit may follow ("kmail2").
function nameParts(words) {
    return new RegExp("(?:^|[^a-z0-9])(?:" + words.join("|") + ")(?![a-z])", "i");
}

// Apps that send new-mail notifications: KDE's mail notifier (Akonadi, for
// KMail), KMail itself and the usual mail apps.
const mailApps = nameParts(["newmailnotifier", "kmail", "thunderbird", "betterbird", "evolution", "geary",
                            "mailspring", "claws-mail", "sylpheed", "kube"]);
// Calendar reminders: Merkuro's and KOrganizer's reminder daemons and apps.
const calendarApps = /kalendarac|korgac|korganizer|merkuro\.calendar|gnome-calendar|org\.gnome\.calendar/i;
const browsers = nameParts(["brave", "chrome", "chromium", "firefox", "vivaldi", "opera", "edge", "librewolf",
                            "zen", "floorp", "epiphany", "falkon", "yandex", "thorium", "waterfox", "browser"]);

// Whether an app (its name or desktop entry) is a web browser.
function isBrowser(name) {
    return browsers.test(String(name || ""));
}

// How many mails a line of the mail notifier's summary tells of: "3 new
// emails in Inbox" is 3. In other languages the count can come anywhere in
// the line, so a line with one small plain number (not in quotes, as an
// account's name is) counts that. Anything else ("Re: 2026 budget", a
// folder with a number of its own) counts as one mail.
function mailCount(line) {
    const english = String(line).match(/(\d+)\s+new\b/i);
    if (english) {
        return parseInt(english[1], 10) || 1;
    }
    const numbers = String(line).replace(/"[^"]*"|“[^”]*”|„[^“”]*[“”]|«[^»]*»/g, " ")
        .split(/\s+/).filter(word => /^\d{1,3}$/.test(word));
    return numbers.length === 1 ? (parseInt(numbers[0], 10) || 1) : 1;
}

// A notification ({appName, desktopEntry, notifyRcName, category, summary,
// body, lines}) with what kind it is added (kind: "mail", "event" or "").
// New mail also gets sender, subject and count (how many mails it tells of).
//
// KDE's mail notifier sends one mail as "From: …", "Subject: …", "In: …"
// lines, in the desktop's language, and several as "3 new emails in …".
// Gmail open in a browser tab sends the sender as the title and the subject
// in the text, after the site's name.
function classified(notice) {
    const app = [notice.desktopEntry, notice.notifyRcName, notice.appName].join(" ");
    const lines = notice.lines || [];
    const result = Object.assign({}, notice, { kind: "", sender: "", subject: "", count: 0 });
    const fromBrowser = isBrowser(app);
    const site = fromBrowser ? lines.find(line => /^(mail|calendar)\.google\.com$/i.test(line)) || "" : "";

    if (/^email\.arrived/.test(notice.category) || mailApps.test(app) || /^mail\./i.test(site)) {
        result.kind = "mail";
        const rest = lines.filter(line => line !== site);
        // "Label: value" lines (KDE's mail notifier): from, subject, folder.
        const labelled = rest.length > 0 && rest.every(line => /^[^:]{1,24}:\s/.test(line));
        if (labelled && !notice.summary) {
            const values = rest.map(line => line.replace(/^[^:]{1,24}:\s+/, ""));
            result.sender = values[0] || "";
            result.subject = values.length > 1 ? values[1] : "";
            result.count = 1;
        } else if (!notice.summary && rest.length > 0) {
            // A summary of several folders: add up their counts.
            result.count = rest.reduce((sum, line) => sum + mailCount(line), 0);
            result.subject = rest.join(" · ");
        } else {
            result.sender = notice.summary;
            result.subject = rest.join(" ");
            result.count = 1;
        }
        result.body = result.subject;
    } else if (calendarApps.test(app) || /^calendar\./i.test(site)) {
        result.kind = "event";
        if (site) {
            result.body = lines.filter(line => line !== site).join(" ");
        }
    }
    return result;
}
