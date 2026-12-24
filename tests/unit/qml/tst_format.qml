// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtTest

import "../../../package/contents/ui/format.js" as Format

TestCase {
    name: "Format"

    function test_bytes(): void {
        compare(Format.bytes(0), "0 B");
        compare(Format.bytes(-5), "0 B");
        compare(Format.bytes(1023), "1023 B");
        compare(Format.bytes(512 * 1024 * 1024), "512 MiB");
        compare(Format.bytes(1.2 * 1024 * 1024 * 1024), "1.2 GiB");
        // Never "1024" of something, nor "100.0".
        compare(Format.bytes(1024 * 1024 - 1), "1.0 MiB");
        compare(Format.bytes(99.97 * 1024), "100 KiB");
    }

    function test_remaining(): void {
        compare(Format.remaining(0), "");
        compare(Format.remaining(Infinity), "");
        compare(Format.remaining(0.2), "1 s left");
        compare(Format.remaining(8), "8 s left");
        compare(Format.remaining(180), "3 min left");
        compare(Format.remaining(3900), "1 h 5 min left");
        compare(Format.remaining(59.4), "59 s left");
        compare(Format.remaining(59.6), "1 min left");
        compare(Format.remaining(3570), "1 h left");
        compare(Format.remaining(3 * 24 * 3600), "3 d left");
        compare(Format.remaining(75 * 3600 + 120), "3 d 3 h left");
    }

    function test_plain(): void {
        compare(Format.plain('<a href="file:///home/osman/big.iso">big.iso</a> to <b>Backup</b>'),
                "big.iso to Backup");
        compare(Format.plain("one<br>two</p>three"), "one two three");
        compare(Format.plain("&lt;x&gt; &amp;&nbsp;y"), "<x> & y");
        compare(Format.plain(undefined), "");
        // Not quadratic.
        const started = Date.now();
        Format.plain("<".repeat(200000));
        verify(Date.now() - started < 1000, `took ${Date.now() - started} ms`);
    }

    function test_oneLine(): void {
        compare(Format.oneLine(" vector<int> build:\n a < b &amp; c "), "vector<int> build: a < b &amp; c");
        compare(Format.oneLine(undefined), "");
    }

    function test_percent(): void {
        compare(Format.percent(42.4), "42%");
    }

    function test_joined(): void {
        compare(Format.joined(["a", "", null, "c"]), "a · c");
        compare(Format.joined([]), "");
    }

    function test_lines(): void {
        compare(Format.lines("one<br/>two\n\n<b>three</b>"), ["one", "two", "three"]);
    }

    function notice(values: var): var {
        return Object.assign({ appName: "", desktopEntry: "", notifyRcName: "", originName: "", category: "", summary: "",
                               body: "", lines: [] }, values);
    }

    function test_kdeMailOne(): void {
        const result = Format.classified(notice({
            appName: "New Mail Notifier",
            notifyRcName: "akonadi_newmailnotifier_agent",
            lines: ["From: Ayşe <ayse@example.org>", "Subject: Toplantı", "In: Inbox"],
        }));
        compare(result.kind, "mail");
        compare(result.sender, "Ayşe <ayse@example.org>");
        compare(result.subject, "Toplantı");
        compare(result.count, 1);
    }

    function test_kdeMailFolders(): void {
        const result = Format.classified(notice({
            appName: "New Mail Notifier",
            notifyRcName: "akonadi_newmailnotifier_agent",
            lines: ["3 new emails in Inbox", "2 new emails in Work"],
        }));
        compare(result.kind, "mail");
        compare(result.count, 5);
        compare(result.subject, "3 new emails in Inbox · 2 new emails in Work");
    }

    // As it really comes: KNotification puts the notifier's own name where
    // the title is missing.
    function test_kdeMailTitledAfterItself(): void {
        const agent = values => notice(Object.assign({
            appName: "New email notify", summary: "New email notify",
            notifyRcName: "akonadi_newmailnotifier_agent",
        }, values));
        const one = Format.classified(agent({ lines: ["From: Ali", "Subject: Lunch?", "In: Inbox (Work)"] }));
        compare([one.kind, one.sender, one.subject, one.count], ["mail", "Ali", "Lunch?", 1]);
        // No subject.
        const blank = Format.classified(agent({ lines: ["From: Ali", "Subject:", "In: Inbox"] }));
        compare([blank.sender, blank.subject, blank.count], ["Ali", "", 1]);
        const chinese = Format.classified(agent({ lines: ["来自：Ali", "主题：午餐", "位于：收件箱"] }));
        compare([chinese.sender, chinese.subject, chinese.count], ["Ali", "午餐", 1]);
        const several = Format.classified(agent({
            lines: ["3 new emails in Inbox from \"Work\"", "2 new emails in Lists from \"Work\""],
        }));
        compare([several.sender, several.count], ["", 5]);
    }

    function test_mailCount(): void {
        compare(Format.mailCount("3 new emails in Inbox"), 3);
        compare(Format.mailCount("12 new emails in 2026 Projects from \"Work\""), 12);
        compare(Format.mailCount("One new email in Inbox"), 1);
        // Other languages: the count may come last.
        compare(Format.mailCount("Gelen Kutusu klasöründe 4 yeni e-posta"), 4);
        compare(Format.mailCount("\"Hesap 2\" hesabında 2026 klasöründe 5 yeni e-posta"), 5);
        // A number that is not a count.
        compare(Format.mailCount("Re: 2026 bütçe"), 1);
        compare(Format.mailCount("Proje 7 klasöründe 3 yeni e-posta"), 1);
    }

    function test_mailSummaryWithYear(): void {
        const result = Format.classified(notice({
            appName: "Thunderbird",
            desktopEntry: "thunderbird",
            lines: ["2026 bütçe taslağı geldi"],
        }));
        compare(result.kind, "mail");
        compare(result.count, 1);
    }

    function test_gmailInBrowser(): void {
        const result = Format.classified(notice({
            appName: "Brave",
            desktopEntry: "brave-browser",
            summary: "Ali",
            lines: ["mail.google.com", "Lunch on Friday?"],
        }));
        compare(result.kind, "mail");
        compare(result.sender, "Ali");
        compare(result.subject, "Lunch on Friday?");
        compare(result.count, 1);
    }

    // Chromium-based browsers give the site apart from the text.
    function test_siteApartFromText(): void {
        const mail = Format.classified(notice({
            appName: "Brave", desktopEntry: "brave-browser", originName: "mail.google.com",
            summary: "Ali", lines: ["Lunch on Friday?"],
        }));
        compare([mail.kind, mail.sender, mail.subject], ["mail", "Ali", "Lunch on Friday?"]);
        const event = Format.classified(notice({
            appName: "Brave", desktopEntry: "brave-browser", originName: "calendar.google.com",
            summary: "Standup", lines: ["10:00 – 10:15"],
        }));
        compare([event.kind, event.body], ["event", "10:00 – 10:15"]);
        // Another site, or another app that names one.
        compare(Format.classified(notice({
            appName: "Brave", desktopEntry: "brave-browser", originName: "mail.google.com.example.net", summary: "Ali",
        })).kind, "");
        compare(Format.classified(notice({ appName: "Chat", originName: "mail.google.com", summary: "Ali" })).kind, "");
    }

    function test_calendar(): void {
        compare(Format.classified(notice({ desktopEntry: "org.kde.korgac", summary: "Standup" })).kind, "event");
        const google = Format.classified(notice({
            appName: "Firefox", desktopEntry: "firefox", summary: "Standup",
            lines: ["calendar.google.com", "10:00 – 10:15"],
        }));
        compare(google.kind, "event");
        compare(google.body, "10:00 – 10:15");
    }

    function test_isBrowser(): void {
        for (const name of ["brave-browser", "google-chrome", "org.chromium.Chromium", "com.microsoft.Edge",
                            "microsoft-edge", "app.zen_browser.zen", "Zen Browser", "org.mozilla.firefox",
                            "firefox-esr", "mullvad-browser", "org.gnome.Epiphany", "opera"]) {
            verify(Format.isBrowser(name), name);
        }
        for (const name of ["zenity", "org.kde.knowledge", "org.kde.filebrowser", "operator", "chromatic",
                            "", undefined]) {
            verify(!Format.isBrowser(name), String(name));
        }
    }

    function test_mailAppsByWholeName(): void {
        compare(Format.classified(notice({ desktopEntry: "org.kde.kube", summary: "Ali" })).kind, "mail");
        // KMail's own notices are not new mail.
        compare(Format.classified(notice({
            desktopEntry: "org.kde.kmail2", notifyRcName: "kmail2", summary: "Sending failed",
        })).kind, "");
        // Nor is Evolution's reminder.
        compare(Format.classified(notice({
            desktopEntry: "org.gnome.Evolution-alarm-notify", appName: "Evolution Alarm Notify", summary: "Standup",
        })).kind, "event");
        compare(Format.classified(notice({ appName: "kubectl", summary: "Pod restarted" })).kind, "");
        compare(Format.classified(notice({ appName: "kubernetes", summary: "Deploy done" })).kind, "");
    }

    function test_otherApps(): void {
        compare(Format.classified(notice({ appName: "Discord", desktopEntry: "discord", summary: "Hi" })).kind, "");
    }
}
