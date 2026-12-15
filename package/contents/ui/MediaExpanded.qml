/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

/*
 * The music capsule while hovered: larger cover, title, artist and player,
 * the track's progress, and previous / play-pause / next.
 */
ContentLayer {
    id: expanded

    property color accentColor: "#3daee9"
    property url artUrl
    property string title
    property string artist
    property string playerName
    property bool playing: false
    // Microseconds, as MPRIS reports them. A length of 0 means unknown
    // (a stream, for example), and then no progress is shown.
    property real length: 0
    property real position: 0
    property bool canPlayPause: false
    property bool canPrevious: false
    property bool canNext: false

    signal playPauseRequested()
    signal previousRequested()
    signal nextRequested()

    function formatTime(microseconds: real): string {
        const total = Math.max(0, Math.floor(microseconds / 1000000));
        const hours = Math.floor(total / 3600);
        const minutes = Math.floor(total / 60) % 60;
        const seconds = String(total % 60).padStart(2, "0");
        return hours > 0
            ? hours + ":" + String(minutes).padStart(2, "0") + ":" + seconds
            : minutes + ":" + seconds;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            CoverArt {
                Layout.preferredWidth: 56
                Layout.preferredHeight: 56
                radius: 12
                source: expanded.artUrl
                accentColor: expanded.accentColor
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: expanded.title
                    color: "#e9ecf3"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: expanded.artist
                    color: "#9aa3b5"
                    font.pixelSize: 13
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: expanded.playerName
                    color: "#8a93a6"
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
            }

            EqBars {
                Layout.alignment: Qt.AlignTop | Qt.AlignRight
                Layout.topMargin: 4
                color: expanded.accentColor
                playing: expanded.playing
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                visible: expanded.length > 0
                text: expanded.formatTime(expanded.position)
                color: "#9aa3b5"
                font.pixelSize: 11
                font.features: { "tnum": 1 }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 3
                radius: 1.5
                color: Qt.rgba(1, 1, 1, 0.12)
                // Keeps the buttons on the right when there is no progress.
                opacity: expanded.length > 0 ? 1 : 0

                Rectangle {
                    width: parent.width * Math.min(1, expanded.position / Math.max(1, expanded.length))
                    height: parent.height
                    radius: parent.radius
                    color: expanded.accentColor
                }
            }

            Text {
                visible: expanded.length > 0
                text: expanded.formatTime(expanded.length)
                color: "#9aa3b5"
                font.pixelSize: 11
                font.features: { "tnum": 1 }
            }

            IconButton {
                iconName: "previous"
                iconSize: 13
                text: qsTr("Previous track")
                enabled: expanded.canPrevious
                onClicked: expanded.previousRequested()
            }
            IconButton {
                iconName: expanded.playing ? "pause" : "play"
                text: expanded.playing ? qsTr("Pause") : qsTr("Play")
                enabled: expanded.canPlayPause
                onClicked: expanded.playPauseRequested()
            }
            IconButton {
                iconName: "next"
                iconSize: 13
                text: qsTr("Next track")
                enabled: expanded.canNext
                onClicked: expanded.nextRequested()
            }
        }
    }
}
