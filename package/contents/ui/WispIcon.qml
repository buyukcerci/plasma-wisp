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
    // and "note" are filled shapes; "folder", "download", "close", "check",
    // "alert", "bell", "calendar", "video" and "mail" are outlines. Set path
    // (and filled) instead for any other shape.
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
        case "folder":
            return "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z";
        case "download":
            return "M12 4v11M7 10l5 5 5-5M5 20h14";
        case "close":
            return "M6 6l12 12M18 6L6 18";
        case "check":
            return "M5 12.5l4.5 4.5L19 7";
        case "alert":
            return "M12 3l9.5 17h-19zM12 10v4.5M12 17.5v.01";
        case "bell":
            return "M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 1.5h-15zM10 20.5a2 2 0 0 0 4 0";
        case "calendar":
            return "M5 5h14a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM3 10h18M8 3v4M16 3v4";
        case "video":
            return "M3 8a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM15 10.5l6-3.5v10l-6-3.5";
        case "mail":
            return "M4 6h16a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1zM3.5 7l8.5 6.5L20.5 7";
        default:
            return "";
        }
    }
    property color color: "#e9ecf3"
    // Filled shape, or an outline drawn with strokeWidth (in 24 x 24 units).
    property bool filled: !["folder", "download", "close", "check", "alert", "bell", "calendar", "video", "mail"].includes(icon.name)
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
