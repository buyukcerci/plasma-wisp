/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import "format.js" as Format

/*
 * One job while hovered (docs/mockup): what it does, how far it is, the
 * amounts, speed and time left, and pause/cancel where the job allows it.
 */
ContentLayer {
    id: expanded

    property color accentColor: "#3daee9"
    property var item: null

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        anchors.topMargin: 14
        anchors.bottomMargin: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 12
                color: Qt.alpha(expanded.accentColor, 0.12)

                ActivityIcon {
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    item: expanded.item
                    color: expanded.accentColor
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: expanded.item?.title ?? ""
                    color: "#e9ecf3"
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: expanded.item?.detail ?? ""
                    color: "#9aa3b5"
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
            }

            Text {
                visible: (expanded.item?.percent ?? -1) >= 0
                text: qsTr("%1%").arg(Math.round(expanded.item?.percent ?? 0))
                color: "#e9ecf3"
                font.pixelSize: 15
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        ProgressBar {
            Layout.fillWidth: true
            accentColor: expanded.accentColor
            percent: expanded.item?.percent ?? -1
            paused: expanded.item?.paused ?? false
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: expanded.item?.paused
                    ? Format.joined([expanded.item?.owner, qsTr("Paused")])
                    : Format.joined([expanded.item?.owner, expanded.item?.progressText])
                color: "#8a93a6"
                font.pixelSize: 11
                font.features: { "tnum": 1 }
                elide: Text.ElideRight
                maximumLineCount: 1
                textFormat: Text.PlainText
            }

            JobButtons {
                item: expanded.item
                accentColor: expanded.accentColor
            }
        }
    }
}
