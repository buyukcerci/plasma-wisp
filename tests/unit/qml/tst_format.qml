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
    }

    function test_remaining(): void {
        compare(Format.remaining(0), "");
        compare(Format.remaining(Infinity), "");
        compare(Format.remaining(0.2), "1 s left");
        compare(Format.remaining(8), "8 s left");
        compare(Format.remaining(180), "3 min left");
        compare(Format.remaining(3900), "1 h 5 min left");
    }

    function test_plain(): void {
        compare(Format.plain('<a href="file:///home/osman/big.iso">big.iso</a> to <b>Backup</b>'),
                "big.iso to Backup");
        compare(Format.plain("one<br>two</p>three"), "one two three");
        compare(Format.plain("&lt;x&gt; &amp;&nbsp;y"), "<x> & y");
        compare(Format.plain(undefined), "");
    }

    function test_joined(): void {
        compare(Format.joined(["a", "", null, "c"]), "a · c");
        compare(Format.joined([]), "");
    }

    function test_lines(): void {
        compare(Format.lines("one<br/>two\n\n<b>three</b>"), ["one", "two", "three"]);
    }

    function notice(values: var): var {
        return Object.assign({ appName: "", desktopEntry: "", notifyRcName: "", category: "", summary: "",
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
        compare(Format.classified(notice({ desktopEntry: "org.kde.kmail2", summary: "Ali" })).kind, "mail");
        compare(Format.classified(notice({ appName: "kubectl", summary: "Pod restarted" })).kind, "");
        compare(Format.classified(notice({ appName: "kubernetes", summary: "Deploy done" })).kind, "");
    }

    function test_otherApps(): void {
        compare(Format.classified(notice({ appName: "Discord", desktopEntry: "discord", summary: "Hi" })).kind, "");
    }
}
