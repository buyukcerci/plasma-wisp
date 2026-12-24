// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

// Small text helpers for the activity rows and notifications.
//
// Not a ".pragma library": i18n() is only there for scripts that share the
// context of the QML file that imports them.

// A byte count in binary units, as Plasma shows them: "512 MiB", "1.2 GiB",
// with the desktop's decimal sign.
function bytes(count) {
    const units = ["B", "KiB", "MiB", "GiB", "TiB"];
    let value = Math.max(0, Number(count) || 0);
    let unit = 0;
    // From 1023.5 on it would be rounded to "1024".
    while (value >= 1023.5 && unit < units.length - 1) {
        value /= 1024;
        ++unit;
    }
    const decimals = unit === 0 || value >= 99.95 ? 0 : 1;
    return value.toFixed(decimals).replace(".", Qt.locale().decimalPoint) + " " + units[unit];
}

// Time left, rounded the way people say it: "8 s left", "3 min left",
// "1 h 5 min left", "2 d 3 h left". Empty when unknown.
function remaining(seconds) {
    if (!(seconds > 0) || !isFinite(seconds)) {
        return "";
    }
    if (Math.round(seconds) < 60) {
        return i18nc("time left: seconds", "%1 s left", Math.max(1, Math.round(seconds)));
    }
    const minutes = Math.round(seconds / 60);
    if (minutes < 60) {
        return i18nc("time left: minutes", "%1 min left", minutes);
    }
    const hours = Math.floor(minutes / 60);
    if (hours < 24) {
        return minutes % 60 === 0 ? i18nc("time left: hours", "%1 h left", hours)
            : i18nc("time left: hours, minutes", "%1 h %2 min left", hours, minutes % 60);
    }
    return hours % 24 === 0 ? i18nc("time left: days", "%1 d left", hours / 24)
        : i18nc("time left: days, hours", "%1 d %2 h left", Math.floor(hours / 24), hours % 24);
}

// Plain text on one line, as it is: a title may well hold "<" or "&amp;".
function oneLine(text) {
    return String(text || "").replace(/\s+/g, " ").trim();
}

// Rich text (a job's text can hold links, a notification's body line
// breaks) as plain text on one line.
function plain(text) {
    return String(text || "")
        .replace(/<br\s*\/?>|<\/p>/gi, " ")
        .replace(/<[^<>]*>/g, "")
        .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
        .replace(/&#39;/g, "'").replace(/&apos;/g, "'").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&")
        .replace(/\s+/g, " ").trim();
}

// "42%", as the language writes it.
function percent(value) {
    return i18nc("a percentage", "%1%", Math.round(value));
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

// KDE's mail notifier (Akonadi), which speaks for KMail.
const kdeMailNotifier = /newmailnotifier/i;
// Apps that send new-mail notifications: KDE's mail notifier and the usual
// mail apps. Not KMail: what it sends itself is not new mail but, say, that
// sending failed.
const mailApps = nameParts(["newmailnotifier", "thunderbird", "betterbird", "evolution", "geary",
                            "mailspring", "claws-mail", "sylpheed", "kube"]);
// Calendar reminders: Merkuro's, KOrganizer's and Evolution's reminder
// daemons and apps.
const calendarApps = /kalendarac|korgac|korganizer|merkuro\.calendar|gnome-calendar|org\.gnome\.calendar|evolution-alarm-notify/i;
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

// Whether a notification comes from KDE's mail notifier.
function isKdeMailNotifier(notice) {
    return kdeMailNotifier.test(notice.notifyRcName + " " + notice.desktopEntry);
}

// A notification ({appName, desktopEntry, notifyRcName, originName, category,
// summary, body, lines}) with what kind it is added (kind: "mail", "event" or
// ""). New mail also gets sender, subject and count (how many mails it tells
// of). The body stays whole, for when mail is shown as any other notification.
//
// KDE's mail notifier sends one mail as "From: …", "Subject: …", "In: …"
// lines, in the desktop's language, and several as "3 new emails in …". It
// gives no title, and then KDE puts the notifier's own name there.
// Gmail open in a browser tab sends the sender as the title and the subject
// in the text. Which site it is, Chromium-based browsers tell Plasma apart
// from the text (originName); others may put it on the text's first line, or
// tell nothing (Firefox).
function classified(notice) {
    const app = [notice.desktopEntry, notice.notifyRcName, notice.appName].join(" ");
    const lines = notice.lines || [];
    const result = Object.assign({}, notice, { kind: "", sender: "", subject: "", count: 0 });
    const site = isBrowser(app)
        ? [notice.originName].concat(lines).find(line => /^(mail|calendar)\.google\.com$/i.test(line || "")) || "" : "";
    const reminder = calendarApps.test(app) || /^calendar\./i.test(site);

    if (!reminder && (/^email\.arrived/.test(notice.category) || mailApps.test(app) || /^mail\./i.test(site))) {
        result.kind = "mail";
        const rest = lines.filter(line => line !== site);
        const untitled = !notice.summary || (isKdeMailNotifier(notice) && notice.summary === notice.appName);
        // "Label: value" lines (KDE's mail notifier): from, subject, folder.
        // The value may be missing (a mail with no subject), and Chinese
        // writes a colon of its own, with no space after it.
        const label = isKdeMailNotifier(notice) ? /^[^:：]{1,24}[:：]\s*/ : /^[^:]{1,24}:\s+/;
        const labelled = rest.length > 0 && rest.every(line => label.test(line));
        if (labelled && untitled) {
            const values = rest.map(line => line.replace(label, ""));
            result.sender = values[0];
            result.subject = values.length > 1 ? values[1] : "";
            result.count = 1;
        } else if (untitled && rest.length > 0) {
            // A summary of several folders: add up their counts.
            result.count = rest.reduce((sum, line) => sum + mailCount(line), 0);
            result.subject = rest.join(" · ");
        } else {
            result.sender = notice.summary;
            result.subject = rest.join(" ");
            result.count = 1;
        }
    } else if (reminder) {
        result.kind = "event";
    }
    if (site) {
        result.body = lines.filter(line => line !== site).join(" ");
    }
    return result;
}
