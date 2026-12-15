/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import "format.js" as Format

/*
 * The collapsed capsule for a job (a file copy, a download): its icon, what
 * it does and how far it is. "+2" when more jobs run.
 */
ContentLayer {
    id: compact

    property color accentColor: "#3daee9"
    // The newest ActivityItem, and how many others there are.
    property var item: null
    property int others: 0

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 10

        ActivityIcon {
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            item: compact.item
            color: compact.accentColor
        }

        Text {
            Layout.fillWidth: true
            text: Format.joined([compact.item?.title, compact.item?.detail || compact.item?.owner])
            color: "#e9ecf3"
            font.pixelSize: 13
            elide: Text.ElideRight
            maximumLineCount: 1
            textFormat: Text.PlainText
        }

        Text {
            visible: compact.others > 0
            text: "+" + compact.others
            color: "#9aa3b5"
            font.pixelSize: 12
            font.features: { "tnum": 1 }
        }

        Text {
            visible: (compact.item?.percent ?? -1) >= 0
            text: qsTr("%1%").arg(Math.round(compact.item?.percent ?? 0))
            color: "#c9cfdb"
            font.pixelSize: 13
            font.features: { "tnum": 1 }
        }
    }
}
