/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

/*
 * A notification's short summary in the capsule: its icon, its title with
 * the app's name, and the start of its text on one line, cut to fit.
 * Plasma's own popup still shows the whole notification.
 *
 * New mail shows its sender and subject, with an envelope, and how many
 * mails came since the wisp's mail was last clicked ("3 new"). A calendar
 * reminder gets a calendar mark. When the wisp is asked for what was missed,
 * the newest one shows, with how many there are.
 */
ContentLayer {
    id: compact

    // What NotificationPulse.arrived() gives: appName, iconName, summary,
    // body, kind; for mail also sender, subject and newCount; and missed, how
    // many it stands for, when it shows because someone looked.
    property var notice: null

    readonly property bool mail: notice?.kind === "mail"
    readonly property string title: mail ? (notice?.sender || i18n("New mail")) : (notice?.summary || notice?.appName || "")
    readonly property string body: (mail ? notice?.subject : notice?.body) ?? ""
    // The app's name next to the title, unless the title already is it; for
    // mail, how many came, and for missed ones, how many there are.
    readonly property string appName: {
        if ((notice?.missed ?? 0) > 1) {
            return i18ncp("notifications missed since the last look", "%1 new", "%1 new", notice.missed);
        }
        if (mail && (notice?.newCount ?? 0) > 1) {
            return i18ncp("new mails since one was last opened", "%1 new", "%1 new", notice.newCount);
        }
        return (notice?.appName ?? "") === title ? "" : (notice?.appName ?? "");
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 18
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            radius: 11
            color: Qt.alpha(compact.tone.ink, compact.tone.washIcon)

            Kirigami.Icon {
                id: appIcon
                anchors.centerIn: parent
                width: 22
                height: 22
                source: compact.notice?.iconName ?? ""
                visible: String(source).length > 0 && valid
            }

            WispIcon {
                anchors.centerIn: parent
                width: 18
                height: 18
                visible: !appIcon.visible
                name: compact.mail ? "mail" : compact.notice?.kind === "event" ? "calendar" : "bell"
                color: compact.tone.ink
                strokeWidth: 2
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: compact.title
                    color: compact.tone.text
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }

                Text {
                    Layout.maximumWidth: 110
                    visible: compact.appName.length > 0
                    text: compact.appName
                    color: compact.tone.textSecondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
            }

            Text {
                Layout.fillWidth: true
                visible: compact.body.length > 0
                text: compact.body
                color: compact.tone.textBody
                font.pixelSize: 12
                elide: Text.ElideRight
                maximumLineCount: 1
                textFormat: Text.PlainText
            }
        }
    }
}
