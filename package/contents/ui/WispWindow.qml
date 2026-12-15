/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Window

import org.kde.layershell as LayerShell

import io.github.buyukcerci.plasmawisp.private as Private

/*
 * The floating surface the wisp lives in, at an edge of the screen.
 *
 * It is a layer-shell surface: it stays above normal windows, never takes
 * keyboard focus and does not push other windows down. The surface is a fixed
 * size with room for the fully expanded wisp; only the wisp's own area takes
 * pointer input (see InputRegion), and that area grows and shrinks with the
 * wisp, so clicks everywhere else reach the windows below.
 *
 * Where it sits and how large it is follow the settings, and change while it
 * runs: the surface moves to another edge or corner and grows or shrinks.
 */
Window {
    id: root

    // The wisp inside, to set what it shows and connect to its signals.
    readonly property alias wisp: wisp

    enum Position { TopCenter, TopLeft, TopRight, BottomCenter }

    // Where on the screen (WispWindow.Position).
    property int position: WispWindow.TopCenter
    // The distance from the screen edge, in pixels.
    property int edgeOffset: 10
    // The wisp's size, 1 being its usual size.
    property real sizeScale: 1
    // Fades the wisp out and lets every click through, for example over a
    // full-screen window.
    property bool hidden: false

    // The screen the wisp is on, in the coordinates of all screens together.
    readonly property rect screenGeometry: root.screen
        ? Qt.rect(root.screen.virtualX, root.screen.virtualY, root.screen.width, root.screen.height)
        : Qt.rect(0, 0, 0, 0)

    readonly property bool atBottom: position === WispWindow.BottomCenter
    readonly property bool atLeft: position === WispWindow.TopLeft
    readonly property bool atRight: position === WispWindow.TopRight
    // The distance from the side of the screen in a corner.
    readonly property int sideMargin: 24

    // The input area, in the window's coordinates.
    readonly property rect inputRect: {
        const r = wisp.hitRect;
        if (hidden || r.width <= 0) {
            return Qt.rect(0, 0, 0, 0);
        }
        const s = stage.scale;
        return Qt.rect(stage.x + r.x * s, stage.y + r.y * s, r.width * s, r.height * s);
    }

    // Room for the largest wisp, the list of three activities (420 x 260),
    // plus its glow, and the distance from the edge.
    width: Math.ceil(480 * sizeScale) + 2 * sideMargin
    height: Math.ceil(310 * sizeScale) + edgeOffset
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus

    // Declared inside the plasmoid, the window would otherwise become a
    // transient child of the panel or desktop view.
    transientParent: null

    // Shown from Component.onCompleted, after the layer-shell properties
    // below are set, so the surface is created as a layer surface.
    visible: false

    LayerShell.Window.scope: "plasma-wisp"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: {
        if (root.atBottom) {
            return LayerShell.Window.AnchorBottom;
        }
        if (root.atLeft) {
            return LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft;
        }
        if (root.atRight) {
            return LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight;
        }
        return LayerShell.Window.AnchorTop;
    }
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    // 0: sit below a top panel instead of over it, and push nothing aside.
    LayerShell.Window.exclusionZone: 0

    Component.onCompleted: root.show()

    // Everything at the wisp's own scale. The wisp works in its usual sizes;
    // the stage scales it.
    Item {
        id: stage

        width: root.width / scale
        height: root.height / scale
        scale: root.sizeScale
        transformOrigin: Item.TopLeft

        opacity: root.hidden ? 0 : 1
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation { duration: 250 }
        }

        Wisp {
            id: wisp

            readonly property real side: root.sideMargin / stage.scale

            alignment: root.atLeft ? Qt.AlignLeft : root.atRight ? Qt.AlignRight : Qt.AlignHCenter
            growUp: root.atBottom
            edgeGap: root.edgeOffset / stage.scale
            x: root.atLeft ? side : root.atRight ? stage.width - side - width : (stage.width - width) / 2
            y: root.atBottom ? stage.height - edgeGap - height : edgeGap
        }
    }

    Private.InputRegion {
        window: root
        rect: root.inputRect
    }
}
