/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * A calendar mark on a soft square, with a dot in the event's calendar
 * color (the color Merkuro or KOrganizer give the calendar), if it has one.
 */
Rectangle {
    id: mark

    property WispTone tone: WispTone {}
    property string eventColor
    property real iconSize: 18

    radius: Math.round(width * 0.32)
    color: Qt.alpha(tone.ink, tone.washIcon)

    WispIcon {
        anchors.centerIn: parent
        width: mark.iconSize
        height: mark.iconSize
        name: "calendar"
        color: mark.tone.ink
        strokeWidth: 2
    }

    Rectangle {
        visible: mark.eventColor.length > 0
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: -1
        width: Math.max(6, Math.round(mark.width * 0.24))
        height: width
        radius: width / 2
        color: mark.eventColor.length > 0 ? mark.eventColor : "transparent"
        border.width: 1.5
        border.color: mark.tone.glass
    }
}
