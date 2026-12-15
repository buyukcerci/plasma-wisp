/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * A round, 30 px button with an icon, as in docs/mockup.
 */
Item {
    id: button

    property alias iconName: icon.name
    property real iconSize: 14
    property string text

    signal clicked()

    width: 30
    height: 30
    opacity: enabled ? 1 : 0.4

    Accessible.role: Accessible.Button
    Accessible.name: button.text
    Accessible.onPressAction: button.clicked()

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Qt.rgba(1, 1, 1, mouseArea.pressed ? 0.26 : mouseArea.containsMouse ? 0.18 : 0.08)

        Behavior on color {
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
