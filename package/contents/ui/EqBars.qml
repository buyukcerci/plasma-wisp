/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick

/*
 * Three small bars that bounce while music plays and hold still when it is
 * paused. One animation drives all three.
 */
Row {
    id: bars

    property color color: "#3daee9"
    property bool playing: false

    // 0..1 over one bounce cycle (1.8 s, as in the mockup).
    property real phase: 0

    spacing: 2
    height: 14

    // Advances only while playing and visible, so a paused meter holds
    // still where it was and nothing runs while it is hidden.
    FrameAnimation {
        running: bars.visible && bars.playing
        onTriggered: bars.phase = (bars.phase + frameTime / 1.8) % 1
    }

    Repeater {
        model: 3

        Rectangle {
            id: bar

            required property int index

            width: 3
            height: bars.height
            radius: 1.5
            color: bars.color

            transform: Scale {
                origin.y: bars.height
                // Each bar runs a sixth of a cycle (0.3 s) behind the previous one.
                yScale: 0.35 + 0.65 * (0.5 - 0.5 * Math.cos(2 * Math.PI * (bars.phase + bar.index / 6)))
            }
        }
    }
}
