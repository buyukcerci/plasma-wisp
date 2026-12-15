/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Window

import org.kde.layershell as LayerShell

import io.github.buyukcerci.plasmawisp.private as Private

/*
 * The floating surface at the top center of the screen.
 *
 * It is a layer-shell surface: it stays above normal windows, never takes
 * keyboard focus and does not push other windows down. The surface is a fixed
 * size with room for the fully expanded wisp; only the wisp's own area takes
 * pointer input (see InputRegion), and that area grows and shrinks with the
 * wisp, so clicks everywhere else reach the windows below.
 */
Window {
    id: root

    // The wisp inside, to set what it shows and connect to its signals.
    readonly property alias wisp: wisp

    // Room for the largest wisp, the list of three activities (420 x 260),
    // plus its glow.
    width: 480
    height: 320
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
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    // 0: sit below a top panel instead of over it, and push nothing aside.
    LayerShell.Window.exclusionZone: 0

    Component.onCompleted: root.show()

    Wisp {
        id: wisp
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
    }

    Private.InputRegion {
        window: root
        rect: wisp.hitRect
    }
}
