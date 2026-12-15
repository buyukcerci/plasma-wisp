/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

/*
 * The wisp itself (see docs/mockup).
 *
 * - Idle: a thin, softly glowing line of light that widens a little on hover.
 * - Music: the line curls into a glowing capsule with the title and
 *   play/pause. Hovering it expands the capsule with the cover, artist,
 *   progress and previous/next. Clicking the capsule asks to show the
 *   player (activated()).
 *
 * At rest nothing animates. The glows are static effects that only render
 * again while the shape changes; the only thing that moves for long is the
 * small bar meter while music plays.
 *
 * The wisp's size is the size it is heading for, not the animated one, so the
 * window and its input region follow the target shape right away.
 */
Item {
    id: wisp

    property color accentColor: "#3daee9"

    // What is playing, filled in from MPRIS by WispController.
    property bool mediaActive: false
    property bool mediaPlaying: false
    property string mediaTitle
    property string mediaArtist
    property string mediaPlayerName
    property url mediaArtUrl
    property real mediaLength: 0 // microseconds
    property real mediaPosition: 0 // microseconds
    property bool mediaCanPlayPause: false
    property bool mediaCanPrevious: false
    property bool mediaCanNext: false

    signal playPauseRequested()
    signal previousRequested()
    signal nextRequested()
    // The capsule body was clicked.
    signal activated()

    readonly property bool hovered: hoverHandler.hovered
    readonly property bool expanded: hovered && mediaActive

    // The loaded cover art, for picking an accent color from it, and its
    // Image.status.
    readonly property Item coverItem: coverProbe
    readonly property int coverStatus: coverProbe.status

    // The area that takes pointer input, in the parent's coordinates. A little
    // larger than the shape, so the thin line is easy to hit.
    readonly property rect hitRect: Qt.rect(x - 8, 0, width + 16, y + height + 10)

    width: !mediaActive ? (hovered ? 220 : 160) : (expanded ? 400 : 300)
    height: !mediaActive ? 4 : (expanded ? 124 : 40)

    // The animated outline everything else follows: the line, the capsule
    // and the expanded capsule are all this one shape.
    Item {
        id: shape

        readonly property real radius: Math.min(height / 2, 26)

        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: wisp.width
        height: wisp.height

        Behavior on width {
            NumberAnimation {
                duration: 550
                // A slight overshoot, as in the mockup.
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 1.25, 0.36, 1, 1, 1]
            }
        }
        Behavior on height {
            SequentialAnimation {
                PauseAnimation { duration: 60 }
                NumberAnimation {
                    duration: 420
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.22, 1.15, 0.36, 1, 1, 1]
                }
            }
        }
    }

    // A wide, soft halo behind the idle line.
    Rectangle {
        anchors.centerIn: shape
        width: shape.width
        height: shape.height + 8
        radius: height / 2
        opacity: wisp.mediaActive ? 0 : wisp.hovered ? 0.7 : 0.45
        visible: opacity > 0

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
    // tight glow of its own. It stretches with the shape as it fades into the
    // capsule.
    Rectangle {
        anchors.fill: shape
        radius: shape.radius
        opacity: wisp.mediaActive ? 0 : wisp.hovered ? 1 : 0.85
        visible: opacity > 0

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

        Behavior on opacity {
            NumberAnimation { duration: 300 }
        }
    }

    // The capsule: a dark body with a thin rim and a soft glow, both in the
    // accent color.
    Rectangle {
        anchors.fill: shape
        radius: shape.radius
        color: Qt.rgba(11 / 255, 13 / 255, 19 / 255, 0.95)
        border.width: 1
        border.color: Qt.alpha(wisp.accentColor, 0.35)
        opacity: wisp.mediaActive ? 1 : 0
        visible: opacity > 0

        layer.enabled: true
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: wisp.accentColor
            shadowBlur: 1.0
            shadowOpacity: 0.55
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 6
            blurMax: 32
        }

        Behavior on opacity {
            NumberAnimation { duration: 350 }
        }
    }

    // A click on the capsule body (outside its buttons).
    MouseArea {
        anchors.fill: shape
        enabled: wisp.mediaActive
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: wisp.activated()
    }

    Item {
        anchors.fill: shape
        clip: true

        MediaCompact {
            anchors.fill: parent
            shown: wisp.mediaActive && !wisp.expanded
            accentColor: wisp.accentColor
            artUrl: wisp.mediaArtUrl
            title: wisp.mediaTitle
            playing: wisp.mediaPlaying
            canPlayPause: wisp.mediaCanPlayPause
            onPlayPauseRequested: wisp.playPauseRequested()
        }

        MediaExpanded {
            anchors.fill: parent
            shown: wisp.expanded
            accentColor: wisp.accentColor
            artUrl: wisp.mediaArtUrl
            title: wisp.mediaTitle
            artist: wisp.mediaArtist
            playerName: wisp.mediaPlayerName
            playing: wisp.mediaPlaying
            length: wisp.mediaLength
            position: wisp.mediaPosition
            canPlayPause: wisp.mediaCanPlayPause
            canPrevious: wisp.mediaCanPrevious
            canNext: wisp.mediaCanNext
            onPlayPauseRequested: wisp.playPauseRequested()
            onPreviousRequested: wisp.previousRequested()
            onNextRequested: wisp.nextRequested()
        }
    }

    // The cover, loaded once more off screen, for picking the accent color.
    Image {
        id: coverProbe
        width: 64
        height: 64
        source: wisp.mediaArtUrl
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    // Hover is tracked on the whole input area, not just the shape. It sits
    // on top but takes no clicks, so they reach the capsule and its buttons.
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
