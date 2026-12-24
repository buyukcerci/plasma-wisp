/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * A round button with an icon, 30 px by default, as in docs/mockup. Under
 * the pointer it lights up in the accent color, with a thin bright rim; its
 * other colors follow the wisp's mode (tone).
 *
 * One that can't be used (available false) is dimmed. It still takes its
 * clicks: they would otherwise go to what lies under it, and pressing a grey
 * "next" would bring the player's window up.
 */
Item {
    id: button

    property alias iconName: icon.name
    property real iconSize: 14
    property string text
    property real size: 30
    property WispTone tone: WispTone {}
    property bool available: true

    signal clicked()

    width: size
    height: size
    opacity: available ? 1 : 0.4

    MouseArea {
        anchors.fill: parent
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: mouseArea.pressed ? Qt.alpha(button.tone.ink, button.tone.dark ? 0.42 : 0.3)
            : mouseArea.containsMouse ? Qt.alpha(button.tone.ink, button.tone.dark ? 0.26 : 0.18)
            : button.tone.fill
        border.width: 1
        border.color: mouseArea.containsMouse ? Qt.alpha(button.tone.ink, 0.6) : button.tone.hairline

        Behavior on color {
            ColorAnimation { duration: 150 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 150 }
        }
    }

    WispIcon {
        id: icon
        anchors.centerIn: parent
        width: button.iconSize
        height: button.iconSize
        color: button.tone.text
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: button.available
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()

        Accessible.role: Accessible.Button
        Accessible.name: button.text
        Accessible.onPressAction: button.clicked()
    }
}
