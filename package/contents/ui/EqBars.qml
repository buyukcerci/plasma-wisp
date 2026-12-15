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

    // Steps per second. The bars are 14 pixels tall, so 30 steps look as
    // smooth as one per screen refresh, while the wisp and the compositor
    // redraw far less often than at 60 to 165 frames a second.
    property int stepsPerSecond: 30

    // Advances only while playing and visible, so a paused meter holds
    // still where it was and nothing runs while it is hidden. It goes by the
    // clock, not by counting steps, so it keeps its pace when a step is late.
    property real lastStep: 0
    Timer {
        interval: Math.round(1000 / bars.stepsPerSecond)
        repeat: true
        running: bars.visible && bars.playing
        onRunningChanged: bars.lastStep = Date.now()
        onTriggered: {
            const now = Date.now();
            // A long gap (the machine slept) counts as one step.
            const elapsed = Math.min(now - bars.lastStep, 4 * interval);
            bars.lastStep = now;
            bars.phase = (bars.phase + elapsed / 1800) % 1;
        }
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
