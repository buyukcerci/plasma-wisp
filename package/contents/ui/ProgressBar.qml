/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * A thin glowing bar for a job's progress (docs/mockup). Empty when the
 * percentage is unknown.
 */
Rectangle {
    id: bar

    property color accentColor: "#3daee9"
    // 0 to 100, or -1 when unknown.
    property real percent: -1
    property bool paused: false

    implicitHeight: 4
    radius: height / 2
    color: Qt.rgba(1, 1, 1, 0.1)

    Rectangle {
        width: parent.width * Math.max(0, Math.min(100, bar.percent)) / 100
        height: parent.height
        radius: parent.radius
        color: bar.accentColor
        opacity: bar.paused ? 0.55 : 1

        Behavior on width {
            NumberAnimation { duration: 250 }
        }
    }
}
