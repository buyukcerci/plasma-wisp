// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtTest

import "../../../package/contents/ui/format.js" as Format

// Run with a Ukrainian desktop's language, in which the mail notifier's lines
// don't all have a colon. The wisp itself has no Ukrainian texts.
TestCase {
    name: "Ukrainian"

    function mail(...lines) {
        const result = Format.classified({
            appName: "New Email Notifier", desktopEntry: "", notifyRcName: "akonadi_newmailnotifier_agent", originName: "",
            category: "", summary: "New Email Notifier", body: lines.join(" "), lines: lines,
        });
        return [result.kind, result.sender, result.subject, result.count];
    }

    function test_oneMail(): void {
        compare(mail("Від Олена <olena@example.org>", "Тема: 3 питання", "У Вхідні (Робота)"),
                ["mail", "Олена <olena@example.org>", "3 питання", 1]);
        compare(mail("Від Олена", "У Вхідні"), ["mail", "Олена", "", 1]);
    }

    function test_severalMails(): void {
        const one = "Одне нове повідомлення від «Робота» у Проєкт 12";
        const some = "3 нових повідомлення від «Робота 2» у Вхідні";
        compare(mail(one), ["mail", "", one, 1]);
        compare(mail(some, one), ["mail", "", some + " · " + one, 4]);
        compare(mail("Надійшла пошта"), ["mail", "", "Надійшла пошта", 0]);
    }

    // KMail from a Flatpak may speak English.
    function test_english(): void {
        compare(mail("From: Ali", "Subject: Lunch?", "In: Inbox"), ["mail", "Ali", "Lunch?", 1]);
        const several = "2 new emails in Team 12 from \"Work\"";
        compare(mail(several), ["mail", "", several, 2]);
    }
}
