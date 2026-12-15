/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

/*
 * The collapsed music capsule: cover, title, bouncing bars and play/pause.
 */
ContentLayer {
    id: compact

    property color accentColor: "#3daee9"
    property url artUrl
    property string title
    property bool playing: false
    property bool canPlayPause: false

    signal playPauseRequested()

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 7
        anchors.rightMargin: 6
        spacing: 10

        CoverArt {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            radius: 8
            source: compact.artUrl
            accentColor: compact.accentColor
        }

        Text {
            Layout.fillWidth: true
            text: compact.title
            color: "#e9ecf3"
            font.pixelSize: 13
            font.weight: Font.Medium
            elide: Text.ElideRight
            maximumLineCount: 1
            textFormat: Text.PlainText
        }

        EqBars {
            color: compact.accentColor
            playing: compact.playing
        }

        IconButton {
            iconName: compact.playing ? "pause" : "play"
            text: compact.playing ? qsTr("Pause") : qsTr("Play")
            enabled: compact.canPlayPause
            onClicked: compact.playPauseRequested()
        }
    }
}
