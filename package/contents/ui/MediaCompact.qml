/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

/*
 * The collapsed music capsule: cover, title, bouncing bars and play/pause.
 * While a job runs too, a small chip shows its icon and percentage in place
 * of the bars; before a calendar event, the chip shows a calendar and how
 * long until it starts, and clicking it asks to join (chipClicked()).
 */
ContentLayer {
    id: compact

    property url artUrl
    property string title
    property bool playing: false
    property bool canPlayPause: false
    // The running job's icon and percentage ("42%"), or the coming event's
    // calendar and countdown ("12 min"); no chip when empty.
    property string jobIcon: "folder"
    property string jobText
    // The chip can be clicked (an event with a meeting link).
    property bool chipClickable: false


    signal playPauseRequested()
    signal chipClicked()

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
            accentColor: compact.tone.accent
        }

        Text {
            Layout.fillWidth: true
            text: compact.title
            color: compact.tone.text
            font.pixelSize: 13
            font.weight: Font.Medium
            elide: Text.ElideRight
            maximumLineCount: 1
            textFormat: Text.PlainText
        }

        EqBars {
            visible: compact.jobText.length === 0
            color: compact.tone.ink
            playing: compact.playing
        }

        Item {
            visible: compact.jobText.length > 0
            implicitWidth: chip.implicitWidth
            implicitHeight: chip.implicitHeight

            Row {
                id: chip
                anchors.centerIn: parent
                spacing: 5

                WispIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13
                    height: 13
                    name: compact.jobIcon
                    color: compact.tone.ink
                    strokeWidth: 2.2
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: compact.jobText
                    color: compact.tone.textFigures
                    font.pixelSize: 12
                    font.features: { "tnum": 1 }
                    textFormat: Text.PlainText
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                enabled: compact.chipClickable
                cursorShape: Qt.PointingHandCursor
                onClicked: compact.chipClicked()
            }
        }

        IconButton {
            tone: compact.tone
            iconName: compact.playing ? "pause" : "play"
            text: compact.playing ? qsTr("Pause") : qsTr("Play")
            enabled: compact.canPlayPause
            onClicked: compact.playPauseRequested()
        }
    }
}
