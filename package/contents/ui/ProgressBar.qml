/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * A thin bar of light for progress (a job's, or the track's): like the
 * wisp's line, it brightens toward its end, where a small white-hot head
 * glows, as at the head of the trail. Empty when the percentage is unknown.
 */
Rectangle {
    id: bar

    property color accentColor: "#3daee9"
    // 0 to 100, or -1 when unknown.
    property real percent: -1
    property bool paused: false
    // Eases between values; off for the track, which moves on its own.
    property bool animated: true

    readonly property real fraction: Math.max(0, Math.min(100, percent)) / 100

    implicitHeight: 4
    radius: height / 2
    color: Qt.rgba(1, 1, 1, 0.1)

    Item {
        id: fill

        width: bar.width * bar.fraction
        height: parent.height
        opacity: bar.paused ? 0.55 : 1
        visible: width > 0

        Behavior on width {
            enabled: bar.animated
            NumberAnimation { duration: 250 }
        }

        Rectangle {
            anchors.fill: parent
            radius: bar.radius

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.alpha(bar.accentColor, 0.35) }
                GradientStop { position: 0.75; color: bar.accentColor }
                GradientStop { position: 1.0; color: Qt.tint(bar.accentColor, Qt.rgba(1, 1, 1, 0.55)) }
            }
        }

        // The head: a white spot in a small halo, while not yet full.
        Rectangle {
            visible: bar.fraction > 0 && bar.fraction < 1
            x: parent.width - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: bar.height + 7
            height: width
            radius: width / 2
            color: Qt.alpha(bar.accentColor, 0.35)

            Rectangle {
                anchors.centerIn: parent
                width: bar.height + 2
                height: width
                radius: width / 2
                color: "white"
            }
        }
    }
}
