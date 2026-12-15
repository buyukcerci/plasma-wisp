/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * Content shown inside the wisp's capsule. It fades in a moment after the
 * capsule starts to change shape, and disappears at once when hidden, so the
 * old content never squeezes into the new shape (docs/mockup).
 */
Item {
    id: layer

    property bool shown: false
    // The wisp's colors (light or dark mode, and the accent).
    property WispTone tone: WispTone {}

    opacity: 0
    visible: opacity > 0

    transform: Translate {
        y: (1 - layer.opacity) * 3
    }

    onShownChanged: sync()
    Component.onCompleted: sync()

    function sync(): void {
        if (shown) {
            fadeIn.restart();
        } else {
            fadeIn.stop();
            opacity = 0;
        }
    }

    SequentialAnimation {
        id: fadeIn

        PauseAnimation { duration: 160 }
        NumberAnimation {
            target: layer
            property: "opacity"
            to: 1
            duration: 300
            easing.type: Easing.OutQuad
        }
    }
}
