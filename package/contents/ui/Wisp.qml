/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

/*
 * The wisp itself. For now only its idle state: a thin, softly glowing line
 * of light that widens a little on hover (see docs/mockup).
 *
 * At rest nothing animates. Both glows are static effects, so an idle wisp
 * costs no GPU time; the only animations run while the pointer enters or
 * leaves, and stop when they finish.
 */
Item {
    id: wisp

    property color accentColor: "#3daee9"

    readonly property bool hovered: hoverHandler.hovered

    // The area that takes pointer input, in the parent's coordinates. Taller
    // than the 4 px line so it is easy to hit.
    readonly property rect hitRect: Qt.rect(x - 8, 0, width + 16, y + height + 10)

    width: line.width
    height: line.height

    // A wide, soft halo behind the line.
    Rectangle {
        anchors.centerIn: line
        width: line.width
        height: 12
        radius: height / 2
        opacity: wisp.hovered ? 0.7 : 0.45

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(wisp.accentColor, 0) }
            GradientStop { position: 0.3; color: wisp.accentColor }
            GradientStop { position: 0.7; color: wisp.accentColor }
            GradientStop { position: 1.0; color: Qt.alpha(wisp.accentColor, 0) }
        }

        layer.enabled: true
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            blurEnabled: true
            blur: 1.0
            blurMax: 32
        }

        Behavior on opacity {
            NumberAnimation { duration: 300 }
        }
    }

    // The line of light: accent at the sides, white-hot in the middle, with a
    // tight glow of its own.
    Rectangle {
        id: line

        anchors.horizontalCenter: parent.horizontalCenter
        width: wisp.hovered ? 220 : 160
        height: 4
        radius: height / 2
        opacity: wisp.hovered ? 1 : 0.85

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(wisp.accentColor, 0) }
            GradientStop { position: 0.28; color: wisp.accentColor }
            GradientStop { position: 0.5; color: "white" }
            GradientStop { position: 0.72; color: wisp.accentColor }
            GradientStop { position: 1.0; color: Qt.alpha(wisp.accentColor, 0) }
        }

        layer.enabled: true
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: wisp.accentColor
            shadowBlur: 0.6
            shadowOpacity: 1
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            blurMax: 16
        }

        Behavior on width {
            NumberAnimation {
                duration: 550
                // A slight overshoot, as in the mockup.
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 1.25, 0.36, 1, 1, 1]
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: 300 }
        }
    }

    // Hover is tracked on the whole input area, not just the thin line.
    Item {
        x: wisp.hitRect.x - wisp.x
        y: wisp.hitRect.y - wisp.y
        width: wisp.hitRect.width
        height: wisp.hitRect.height

        HoverHandler {
            id: hoverHandler
        }
    }
}
