/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

/*
 * The collapsed music capsule: cover, title, bouncing bars and play/pause.
 * While a job runs too, a small chip shows its icon and percentage in place
 * of the bars.
 */
ContentLayer {
    id: compact

    property color accentColor: "#3daee9"
    property url artUrl
    property string title
    property bool playing: false
    property bool canPlayPause: false
    // The running job's icon and percentage ("42%"); no chip when empty.
    property string jobIcon: "folder"
    property string jobText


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
            visible: compact.jobText.length === 0
            color: compact.accentColor
            playing: compact.playing
        }

        Row {
            visible: compact.jobText.length > 0
            spacing: 5

            WispIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: 13
                height: 13
                name: compact.jobIcon
                color: compact.accentColor
                strokeWidth: 2.2
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: compact.jobText
                color: "#c9cfdb"
                font.pixelSize: 12
                font.features: { "tnum": 1 }
                textFormat: Text.PlainText
            }
        }

        IconButton {
            accentColor: compact.accentColor
            iconName: compact.playing ? "pause" : "play"
            text: compact.playing ? qsTr("Pause") : qsTr("Play")
            enabled: compact.canPlayPause
            onClicked: compact.playPauseRequested()
        }
    }
}
