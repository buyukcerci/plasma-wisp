/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtTest

import "../../../package/contents/ui" as Ui
import "../../../package/contents/ui/format.js" as Format

// What a notification's summary says (NotificationCompact.qml).
TestCase {
    name: "Notice"

    Ui.WispTone {
        id: tone
    }
    Ui.NotificationCompact {
        id: compact
        tone: tone
    }

    // One mail, as KDE's mail notifier tells of it.
    function kmail(): var {
        const lines = ["From: Ayşe <ayse@example.org>", "Subject: Toplantı", "In: Inbox"];
        return Format.classified({
            appName: "New Email Notifier", desktopEntry: "", notifyRcName: "akonadi_newmailnotifier_agent",
            category: "", summary: "New Email Notifier", body: lines.join(" "), lines: lines,
        });
    }

    function test_mail(): void {
        compact.notice = kmail();
        compare(compact.title, "Ayşe <ayse@example.org>");
        compare(compact.body, "Toplantı");
    }

    // With the "Mail" setting off (WispController takes the kind away), it is
    // a notification like any other, with all it says.
    function test_mailAsAnyOther(): void {
        const notice = kmail();
        notice.kind = "";
        compact.notice = notice;
        compare(compact.title, "New Email Notifier");
        compare(compact.body, "From: Ayşe <ayse@example.org> Subject: Toplantı In: Inbox");
    }

    // Gmail in a browser: the site's name, where the text begins with it, is
    // no part of the mail.
    function test_gmail_data(): var {
        return [
            { tag: "mail", kind: "mail" },
            { tag: "as any other", kind: "" },
        ];
    }
    function test_gmail(data: var): void {
        const notice = Format.classified({
            appName: "Brave", desktopEntry: "brave-browser", notifyRcName: "", category: "",
            summary: "Ali", body: "mail.google.com Lunch on Friday?", lines: ["mail.google.com", "Lunch on Friday?"],
        });
        notice.kind = data.kind;
        compact.notice = notice;
        compare(compact.title, "Ali");
        compare(compact.body, "Lunch on Friday?");
    }
}
