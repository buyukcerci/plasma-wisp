/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

/*
 * What the wisp tells while it is the line, drawn in place of the line's soft
 * light (all but the dots, which sit beside it):
 *
 * - "progress": a job runs. The line fills from the left as far as it has
 *   come, with a bright head; a faint track shows the rest. Without a known
 *   percentage only the track and the head show. Dimmer while paused.
 * - "meeting": an event is coming up. An orange bar over the track that
 *   shortens from both sides as the time runs out.
 * - "paused": music is paused. The line parts in two.
 * - "done", "failed": a job ended and nobody has looked yet. A full green
 *   bar, or a red one that breaks off where the job stopped.
 * - Dots: notifications nobody has looked at, one each up to three; with
 *   more, the last one is longer.
 *
 * A soft line has nothing to tell; a crisp bar does. So the states can be
 * told apart by their shape, not only by their color, on a line two pixels
 * thick and next to a line that takes its color from a cover.
 *
 * It draws only when one of these changes, and then for 0.3 seconds.
 */
Item {
    id: marks

    // The wisp's colors (light or dark mode, and the accent).
    property WispTone tone: WispTone {}
    // One of the names above, or "" for none.
    property string mark: ""
    // How far the job is or was, or how much of the time to the meeting is
    // left, 0 to 1; below 0 when unknown.
    property real share: -1
    // The job is paused.
    property bool halted: false
    // Notifications not looked at yet.
    property int unread: 0
    // How strong the glows are: 0 (off) to 1.5.
    property real glow: 1
    // One pixel on screen, in the wisp's own units.
    property real pixel: 1
    // The line hangs from the bottom edge of the screen.
    property bool growUp: false
    // The dots sit at the line's left end, where there is room.
    property bool dotsLeft: false

    // What is drawn: the last state stays while it fades away.
    property string drawn: ""
    onMarkChanged: {
        if (mark.length > 0) {
            drawn = mark;
        }
    }
    property int drawnUnread: 0
    onUnreadChanged: {
        if (unread > 0) {
            drawnUnread = unread;
        }
    }
    Component.onCompleted: {
        drawn = mark;
        drawnUnread = unread;
    }

    // The colors of the state: Breeze's green, orange and red, as light as a
    // cover's accent is made (WispController.glowColor()), else the accent.
    readonly property WispTone barTone: WispTone {
        dark: marks.tone.dark
        accent: {
            switch (marks.drawn) {
            case "done":
                return Qt.hsla(145 / 360, 0.63, 0.55, 1);
            case "meeting":
                return Qt.hsla(28 / 360, 1, 0.55, 1);
            case "failed":
                return Qt.hsla(354 / 360, 0.67, 0.56, 1);
            }
            return marks.tone.accent;
        }
    }

    readonly property bool centered: drawn === "meeting" || drawn === "done"

    // The share the bar shows, eased to new values. Not while hidden, where
    // it would only keep the window awake.
    property real shown: {
        if (drawn === "done") {
            return 1;
        }
        if (share < 0) {
            return drawn === "failed" ? 1 : 0;
        }
        return Math.min(1, share);
    }
    Behavior on shown {
        enabled: marks.visible
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    // The distance of a spot of this height from the screen edge: a little
    // over the edge on a slim line, in the middle of a thicker one.
    function spotPlace(size: real, least: real): real {
        const inward = Math.max(least, (height - size) / 2);
        return growUp ? height - size - inward : inward;
    }

    Item {
        id: bar

        anchors.fill: parent
        opacity: marks.mark.length === 0 ? 0 : marks.mark === "paused" ? 0.95 : marks.halted && marks.mark === "progress" ? 0.6 : 1
        visible: opacity > 0

        Behavior on opacity {
            enabled: marks.visible
            NumberAnimation { duration: 300 }
        }

        // The way still to go. After a failed job it starts past a gap.
        Rectangle {
            visible: marks.drawn !== "paused"
            x: marks.drawn === "failed" ? Math.min(parent.width, marks.shown * parent.width + 5 * marks.pixel) : 0
            width: parent.width - x
            height: parent.height
            radius: marks.pixel
            color: marks.barTone.lineTrack
        }

        // The light, with room round it for what sticks out, since a layer
        // cuts off at its item's edges.
        Item {
            id: light

            readonly property real room: 5 * marks.pixel

            anchors.fill: parent
            anchors.margins: -room

            layer.enabled: bar.visible && marks.glow > 0
            layer.effect: MultiEffect {
                autoPaddingEnabled: true
                shadowEnabled: true
                shadowColor: marks.barTone.glow
                shadowBlur: 0.5
                shadowOpacity: Math.min(1, marks.barTone.lineGlow * marks.glow)
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
                blurMax: 12
            }

            Rectangle {
                id: fill

                visible: marks.drawn !== "paused" && width > 0
                x: light.room + (marks.drawn === "meeting" ? (1 - marks.shown) / 2 * marks.width : 0)
                y: light.room
                width: marks.shown * marks.width
                height: marks.height
                radius: marks.pixel

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: marks.centered ? marks.barTone.ink : Qt.alpha(marks.barTone.ink, 0.45)
                    }
                    GradientStop {
                        position: marks.centered ? 0.5 : 0.4
                        color: marks.centered ? marks.barTone.lineCore : marks.barTone.ink
                    }
                    GradientStop { position: 1.0; color: marks.barTone.ink }
                }
            }

            // The head of a running job.
            Rectangle {
                visible: marks.drawn === "progress"
                width: 5 * marks.pixel
                height: width
                radius: width / 2
                x: Math.max(light.room, fill.x + fill.width + 2 * marks.pixel - width)
                y: light.room + marks.spotPlace(height, -marks.pixel)
                color: marks.barTone.lineHead
            }

            // Paused music: the two parts of the line, brightest at the gap.
            Repeater {
                model: 2

                Rectangle {
                    id: half

                    required property int index
                    readonly property bool leftOne: index === 0
                    readonly property real gap: 5 * marks.pixel
                    readonly property color faint: Qt.alpha(marks.barTone.lineEnd, 0.25)

                    visible: marks.drawn === "paused"
                    width: Math.max(0, Math.min(30 * marks.pixel, marks.width / 2 - gap))
                    height: marks.height
                    radius: marks.pixel
                    x: light.room + marks.width / 2 + (leftOne ? -gap - width : gap)
                    y: light.room

                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: half.leftOne ? half.faint : marks.barTone.lineEnd }
                        GradientStop { position: half.leftOne ? 0.45 : 0.55; color: marks.barTone.lineEnd }
                        GradientStop { position: 1.0; color: half.leftOne ? marks.barTone.lineEnd : half.faint }
                    }
                }
            }
        }
    }

    Row {
        id: dots

        x: marks.dotsLeft ? 4 * marks.pixel - width : marks.width - 4 * marks.pixel
        y: marks.spotPlace(height, marks.pixel)
        spacing: 4 * marks.pixel
        layoutDirection: marks.dotsLeft ? Qt.RightToLeft : Qt.LeftToRight
        opacity: marks.unread > 0 ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            enabled: marks.visible
            NumberAnimation { duration: 300 }
        }

        layer.enabled: visible && marks.glow > 0
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: marks.tone.glow
            shadowBlur: 0.5
            shadowOpacity: Math.min(1, 0.9 * marks.glow)
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            blurMax: 12
        }

        Repeater {
            model: Math.min(3, marks.drawnUnread)

            Rectangle {
                required property int index

                width: (index === 2 && marks.drawnUnread > 3 ? 14 : 5) * marks.pixel
                height: 5 * marks.pixel
                radius: height / 2
                color: marks.tone.dot
            }
        }
    }
}
