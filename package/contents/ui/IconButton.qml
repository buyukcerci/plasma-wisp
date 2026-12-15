/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * A round button with an icon, 30 px by default, as in docs/mockup. Under
 * the pointer it lights up in the accent color, with a thin bright rim.
 */
Item {
    id: button

    property alias iconName: icon.name
    property real iconSize: 14
    property string text
    property real size: 30
    property color accentColor: "white"

    signal clicked()

    width: size
    height: size
    opacity: enabled ? 1 : 0.4

    Accessible.role: Accessible.Button
    Accessible.name: button.text
    Accessible.onPressAction: button.clicked()

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: mouseArea.pressed ? Qt.alpha(button.accentColor, 0.42)
            : mouseArea.containsMouse ? Qt.alpha(button.accentColor, 0.26)
            : Qt.rgba(1, 1, 1, 0.08)
        border.width: 1
        border.color: mouseArea.containsMouse ? Qt.alpha(button.accentColor, 0.6) : Qt.rgba(1, 1, 1, 0.05)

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
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
