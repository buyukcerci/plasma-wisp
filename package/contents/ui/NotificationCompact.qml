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
 */
ContentLayer {
    id: compact

    // What NotificationPulse.arrived() gives: appName, iconName, summary,
    // body.
    property var notice: null

    readonly property string title: notice?.summary || notice?.appName || ""
    readonly property string body: notice?.body ?? ""
    // The app's name next to the title, unless the title already is it.
    readonly property string appName: (notice?.appName ?? "") === title ? "" : (notice?.appName ?? "")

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
                name: "bell"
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
