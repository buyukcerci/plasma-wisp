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
 *
 * Around windows (see FullScreenWatch), it can make room: it reserves a strip
 * along its edge, as a panel does, so maximized windows start past the
 * capsule. That only works at the top or bottom center; a strip from a
 * corner is not something layer-shell surfaces can reserve here. Or it can be
 * tucked: it stays the line and takes no clicks, so whatever is under it (a
 * browser's tabs, say) can be clicked.
 *
 * The line always lies flat against the screen edge; only the capsule keeps
 * its distance (edgeOffset).
 */
Window {
    id: root

    // The wisp inside, to set what it shows and connect to its signals.
    readonly property alias wisp: wisp

    enum Position { TopCenter, TopLeft, TopRight, BottomCenter }

    // Where on the screen (WispWindow.Position).
    property int position: WispWindow.TopCenter
    // The capsule's distance from the screen edge, in pixels.
    property int edgeOffset: 10
    // The wisp's size, 1 being its usual size.
    property real sizeScale: 1
    // Fades the wisp out and lets every click through, for example over a
    // full-screen window.
    property bool hidden: false
    // Reserves a strip along the edge so maximized windows start past the
    // capsule, as a panel does. Only at the top or bottom center.
    property bool makeRoom: false
    // Tucked out of the way of a window under it (see Wisp.tucked).
    property bool tucked: false
    // Plasma's Corona, which knows the primary screen; may be null.
    property QtObject corona: null
    // Off: no window at all, as when the widget is being removed.
    property bool up: true
    // How far panels keep windows from the top and bottom screen edges, for
    // where the wisp sits on screen (zone).
    property int topInset: 0
    property int bottomInset: 0

    readonly property bool canMakeRoom: position === WispWindow.TopCenter || position === WispWindow.BottomCenter
    // The strip reserved for the capsule, from the screen edge.
    readonly property int reservedSize: makeRoom && canMakeRoom
        ? edgeOffset + Math.ceil(40 * sizeScale) + 6 : 0

    // The idle line's length on screen.
    readonly property real lineLength: wisp.lineLength * sizeScale

    // Where the capsule and the line sit on screen, in the coordinates of all
    // screens together, with a little room round them: windows that reach
    // into it are under the wisp.
    readonly property rect zone: {
        const g = screenGeometry;
        if (g.width <= 0) {
            return Qt.rect(0, 0, 0, 0);
        }
        const s = sizeScale;
        const w = Math.ceil(Math.max(380 * s, lineLength)) + 16;
        const h = edgeOffset + Math.ceil(40 * s) + 6;
        const x = atLeft ? g.x + sideMargin - 8
            : atRight ? g.x + g.width - sideMargin - w + 8
            : g.x + (g.width - w) / 2;
        const y = atBottom ? g.y + g.height - bottomInset - h : g.y + topInset;
        return Qt.rect(x, y, w, h);
    }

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
    // plus its glow, and the distance from the edge. A long line, which
    // hovering widens, can be wider.
    width: Math.ceil(Math.max(480 * sizeScale, wisp.hoveredLineLength * sizeScale)) + 2 * sideMargin
    height: Math.ceil(310 * sizeScale) + edgeOffset
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus

    // Declared inside the plasmoid, the window would otherwise become a
    // transient child of the panel or desktop view.
    transientParent: null

    // WindowKeeper shows it, after the layer-shell properties below are set,
    // so the surface is created as a layer surface.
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
    // 0: sit below a top panel instead of over it, and push nothing aside;
    // when making room, keep maximized windows clear of the capsule.
    LayerShell.Window.exclusionZone: root.reservedSize
    // The compositor takes the new strip with the next frame, and nothing
    // else may be asking for one.
    onReservedSizeChanged: root.update()

    property bool completed: false
    Component.onCompleted: completed = true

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
            // As the line, it lies flat against the screen edge.
            property real gap: capsuleShown ? root.edgeOffset : 0
            Behavior on gap {
                NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
            }

            linePixel: 1 / stage.scale
            alignment: root.atLeft ? Qt.AlignLeft : root.atRight ? Qt.AlignRight : Qt.AlignHCenter
            growUp: root.atBottom
            tucked: root.tucked
            edgeGap: gap / stage.scale
            // Further from the edge there may be a window's title bar or
            // tabs in between.
            reachesEdge: root.edgeOffset <= 24
            x: root.atLeft ? side : root.atRight ? stage.width - side - width : (stage.width - width) / 2
            y: root.atBottom ? stage.height - edgeGap - height : edgeGap
        }
    }

    Private.WindowKeeper {
        window: root
        corona: root.corona
        shown: root.completed && root.up
    }

    Private.InputRegion {
        window: root
        rect: root.inputRect
    }
}
