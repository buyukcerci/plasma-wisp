/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Effects

/*
 * Album art with rounded corners. Until the art has loaded, or when the track
 * has none, it shows a note on a square of the accent color (docs/mockup).
 */
Item {
    id: art

    property url source
    property color accentColor: "#3daee9"
    property real radius: 8

    readonly property bool hasImage: image.status === Image.Ready

    Rectangle {
        anchors.fill: parent
        radius: art.radius
        color: art.accentColor
        visible: !art.hasImage

        WispIcon {
            anchors.centerIn: parent
            width: Math.round(art.width / 2)
            height: width
            name: "note"
            filled: false
            strokeWidth: 2.4
            color: "#0b0d13"
        }
    }

    Image {
        id: image
        anchors.fill: parent
        source: art.source
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: art.radius
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: image
        source: image
        visible: art.hasImage
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
}
