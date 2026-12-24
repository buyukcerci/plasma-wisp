// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtTest

import "../../../package/contents/ui/events.js" as Events
import "../../../package/contents/ui/format.js" as Format

// Run with a Turkish desktop's language and formats.
TestCase {
    name: "Turkish"

    readonly property real now: 1800000000000

    function test_events(): void {
        compare(Events.countdown({ start: now + 12 * 60000 }, now, false), "12 dk sonra");
        compare(Events.countdown({ start: now + 95 * 60000 }, now, false), "1 sa 35 dk sonra");
        compare(Events.countdown({ start: now + 60 * 60000 }, now, false), "1 sa sonra");
        compare(Events.countdown({ start: now - 3 * 60000 }, now, false), "3 dk önce başladı");
        compare(Events.timeOfDay(new Date(2027, 0, 15, 14, 5).getTime()), "14:05");
    }

    function test_amounts(): void {
        compare(Format.bytes(1.2 * 1024 * 1024 * 1024), "1,2 GiB");
        compare(Format.remaining(3900), "1 sa 5 dk kaldı");
        compare(Format.percent(42), "%42");
    }

    // KMail's notices, in the words of its own Turkish texts.
    function test_mail(): void {
        const mail = (...lines) => {
            const result = Format.classified({
                appName: "New Email Notifier", desktopEntry: "", notifyRcName: "akonadi_newmailnotifier_agent",
                originName: "", category: "", summary: "New Email Notifier", body: lines.join(" "), lines: lines,
            });
            return [result.sender, result.subject, result.count];
        };
        compare(mail("Kimden: Ali", "Konu: Öğle yemeği?", "Şurada: Gelen Kutusu (İş)"), ["Ali", "Öğle yemeği?", 1]);
        // A number or a colon in a folder's or an account's name.
        const one = "“İş: 2” hesabının Proje 7 klasöründe 1 yeni e-posta";
        const some = "“İş: 2” hesabının Takım: A klasöründe 12 yeni e-posta";
        compare(mail(one), ["", one, 1]);
        compare(mail(some, one), ["", some + " · " + one, 13]);
        compare(mail("Yeni e-posta alındı"), ["", "Yeni e-posta alındı", 0]);
    }
}
