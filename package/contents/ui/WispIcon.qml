/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Shapes

/*
 * A small icon drawn from an SVG path in a 24 x 24 box, so the wisp looks the
 * same whatever icon theme is in use (the paths come from docs/mockup).
 */
Item {
    id: icon

    // One of the icons the wisp uses: "play", "pause", "previous", "next"
    // or "note". Set path instead for any other shape.
    property string name
    property string path: {
        switch (icon.name) {
        case "play":
            return "M8 5l11 7-11 7z";
        case "pause":
            return "M7 5h3.5v14H7zM13.5 5H17v14h-3.5z";
        case "previous":
            return "M18 6v12l-9-6zM6 6h2v12H6z";
        case "next":
            return "M6 6v12l9-6zM16 6h2v12h-2z";
        case "note":
            return "M9 18V5l12-2v13M9 18a3 3 0 1 1-6 0a3 3 0 1 1 6 0M21 16a3 3 0 1 1-6 0a3 3 0 1 1 6 0";
        default:
            return "";
        }
    }
    property color color: "#e9ecf3"
    // Filled shape, or an outline drawn with strokeWidth (in 24 x 24 units).
    property bool filled: true
    property real strokeWidth: 2

    implicitWidth: 16
    implicitHeight: 16

    Shape {
        anchors.centerIn: parent
        width: 24
        height: 24
        scale: icon.width / 24
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: icon.filled ? icon.color : "transparent"
            strokeColor: icon.color
            strokeWidth: icon.filled ? -1 : icon.strokeWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: icon.path
            }
        }
    }
}
