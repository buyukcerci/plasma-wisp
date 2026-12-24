// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

// Small text helpers for the activity rows and notifications.
//
// Not a ".pragma library": i18n() is only there for scripts that share the
// context of the QML file that imports them.

// A byte count in binary units, as Plasma shows them: "512 MiB", "1.2 GiB",
// with the desktop's decimal sign.
function bytes(count) {
    let value = Math.max(0, Number(count) || 0);
    let unit = 0;
    // From 1023.5 on it would be rounded to "1024".
    while (value >= 1023.5 && unit < 4) {
        value /= 1024;
        ++unit;
    }
    const decimals = unit === 0 || value >= 99.95 ? 0 : 1;
    const number = value.toFixed(decimals).replace(".", Qt.locale().decimalPoint);
    switch (unit) {
    case 0:
        return i18nc("amount of data: bytes", "%1 B", number);
    case 1:
        return i18nc("amount of data: kibibytes", "%1 KiB", number);
    case 2:
        return i18nc("amount of data: mebibytes", "%1 MiB", number);
    case 3:
        return i18nc("amount of data: gibibytes", "%1 GiB", number);
    }
    return i18nc("amount of data: tebibytes", "%1 TiB", number);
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

// Rich text as plain lines, split where it breaks lines. No more of them, and
// no more of each, than any real notification needs: the text comes from
// whoever sent it, and reading it must not take long.
function lines(text) {
    return String(text || "")
        .split(/<br\s*\/?>|<\/p>|\n/i)
        .slice(0, 50)
        .map(line => plain(line).slice(0, 500))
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

// KDE's mail notifier writes its notices with these texts, in the desktop's
// language, from this catalog; or in English, where that isn't installed or
// KMail runs in a sandbox.
const kdeMailCatalog = "akonadi_newmailnotifier_agent";

// Whether line is this text, with anything in place of its "%1", "%2"...:
// an array with those (from index 1, in the order of the text), or null.
function filledIn(line, text) {
    const pattern = oneLine(text).replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/\s?%\d\s?/g, "\\s?(.*)\\s?");
    return new RegExp("^" + pattern + "$").exec(line);
}

// What KDE's mail notifier tells of one mail, from its lines "From: …",
// "Subject: …" and "In: …", each of which can be turned off in KMail; or null
// if they tell of something else. Not every language has a colon there.
function kdeMail(lines) {
    const rest = lines.slice();
    const take = (...texts) => {
        const found = rest.length > 0 ? texts.map(text => filledIn(rest[0], text)).find(match => match) : null;
        if (found) {
            rest.shift();
        }
        return found ?? null;
    };
    const sender = take(i18nd(kdeMailCatalog, "From: %1", "%1"), "From: %1");
    const subject = take(i18nd(kdeMailCatalog, "Subject: %1", "%1"), "Subject: %1");
    const folder = take(i18nd(kdeMailCatalog, "In: %1", "%1"), i18nd(kdeMailCatalog, "In: %1 (%2)", "%1", "%2"), "In: %1");
    if (rest.length > 0 || !(sender || subject || folder)) {
        return null;
    }
    return { sender: sender ? sender[1] : "", subject: subject ? subject[1] : "" };
}

// The same in a language whose texts aren't there: "Label: value" lines, the
// sender's first. Two of them at least, each with a label of its own, since a
// folder's name may hold a colon too.
function labelledMail(lines) {
    const label = /^([^:：\d]{1,24})[:：]\s*/;
    const labels = lines.map(line => label.exec(line)?.[1]).filter(found => found);
    if (lines.length > 3 || labels.length < 2 || new Set(labels).size < labels.length) {
        return null;
    }
    const values = lines.map(line => line.replace(label, ""));
    return { sender: values[0], subject: values[1] };
}

// How many mails a line of a summary tells of: "3 new emails in Inbox" is 3;
// or 0 when it doesn't tell, or has a number that may be something else, such
// as one in the folder's name ("Team 12").
function mailCount(line) {
    if (line === i18nd(kdeMailCatalog, "New mail arrived") || line === "New mail arrived") {
        return 0;
    }
    // What the notifier would write for each number the line has. Some
    // languages write one, or two, as a word.
    const numbers = [1, 2].concat((line.match(/\d{1,6}/g) || []).slice(0, 5).map(digits => parseInt(digits, 10)));
    for (const count of numbers) {
        const text = i18ndcp(kdeMailCatalog, "%2 = name of mail folder; %3 = name of Akonadi POP3/IMAP/etc resource (as user named it)",
                             "One new email in %2 from \"%3\"", "%1 new emails in %2 from \"%3\"", count, "%2", "%3");
        const english = count === 1 ? "One new email in %2 from \"%3\"" : count + " new emails in %2 from \"%3\"";
        if (filledIn(line, text) || filledIn(line, english)) {
            return count;
        }
    }
    const first = /^(\d{1,3})\s+new\b/i.exec(line);
    if (first) {
        return parseInt(first[1], 10);
    }
    return /\d/.test(line) ? 0 : 1;
}

// Whether a notification comes from KDE's mail notifier.
function isKdeMailNotifier(notice) {
    return kdeMailNotifier.test(notice.notifyRcName + " " + notice.desktopEntry);
}

// A notification ({appName, desktopEntry, notifyRcName, originName, category,
// summary, body, lines}) with what kind it is added (kind: "mail", "event" or
// ""). New mail also gets sender, subject and count (how many mails it tells
// of; 0 when that isn't clear). The body stays whole, for when mail is shown
// as any other notification.
//
// KDE's mail notifier sends one mail as "From: …", "Subject: …", "In: …"
// lines, in the desktop's language, and several as "3 new emails in …". It
// gives no title, and then KDE puts the notifier's own name there.
// Gmail open in a browser tab sends the sender as the title and the subject
// in the text. Which site it is, Chromium-based browsers tell Plasma apart
// from the text (originName), and then only that counts, since the text is the
// site's own; others may put it on the text's first line, or tell nothing
// (Firefox).
function classified(notice) {
    const app = [notice.desktopEntry, notice.notifyRcName, notice.appName].join(" ");
    const lines = notice.lines || [];
    const result = Object.assign({}, notice, { kind: "", sender: "", subject: "", count: 0 });
    const origin = isBrowser(app) ? notice.originName || lines[0] || "" : "";
    const site = /^(mail|calendar)\.google\.com$/i.test(origin) ? origin : "";
    const reminder = calendarApps.test(app) || /^calendar\./i.test(site);

    if (!reminder && (/^email\.arrived/.test(notice.category) || mailApps.test(app) || /^mail\./i.test(site))) {
        result.kind = "mail";
        const rest = lines.filter(line => line !== site);
        const kde = isKdeMailNotifier(notice);
        const untitled = !notice.summary || (kde && notice.summary === notice.appName);
        const one = untitled ? (kde ? kdeMail(rest) : null) ?? labelledMail(rest) : null;
        if (one) {
            result.sender = one.sender;
            result.subject = one.subject;
            result.count = 1;
        } else if (untitled && rest.length > 0) {
            // A summary of several folders: add up their counts.
            const counts = rest.map(mailCount);
            result.count = counts.includes(0) ? 0 : counts.reduce((sum, count) => sum + count, 0);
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
