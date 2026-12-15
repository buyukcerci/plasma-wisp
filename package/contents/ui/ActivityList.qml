/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "format.js" as Format

/*
 * Everything that is going on, as a list (docs/mockup): the music, if any,
 * then the jobs, newest first. Clicking a row raises its app or opens where
 * its files went. At most maxRows rows; a line under them counts the rest.
 */
ContentLayer {
    id: list

    // Row sizes, for the wisp to size itself (see rowsHeight()).
    readonly property int rowHeight: 70
    readonly property int rowSpacing: 6
    readonly property int padding: 10
    readonly property int moreHeight: 18
    property int maxRows: 3

    property color accentColor: "#3daee9"

    property bool mediaShown: false
    property url mediaArtUrl
    property string mediaTitle
    property string mediaArtist
    property string mediaPlayerName
    property bool mediaPlaying: false
    property bool mediaCanPlayPause: false

    // ActivityItems, newest first.
    property var items: []

    signal mediaActivated()
    signal playPauseRequested()

    readonly property int total: (mediaShown ? 1 : 0) + items.length
    readonly property int rowCount: Math.min(total, maxRows)
    readonly property var shownItems: items.slice(0, Math.max(0, rowCount - (mediaShown ? 1 : 0)))
    readonly property int more: total - rowCount

    // The height the list needs for count rows, with more rows left out.
    function rowsHeight(count: int, more: int): int {
        return 2 * padding + count * rowHeight + Math.max(0, count - 1) * rowSpacing + (more > 0 ? moreHeight : 0);
    }

    component ListRow: Item {
        id: row

        signal clicked()

        Layout.fillWidth: true
        Layout.preferredHeight: list.rowHeight

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: Qt.alpha(list.accentColor, mouseArea.containsMouse ? 0.1 : 0)

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: list.padding
        spacing: list.rowSpacing

        ListRow {
            visible: list.mediaShown
            onClicked: list.mediaActivated()

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                CoverArt {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    radius: 11
                    source: list.mediaArtUrl
                    accentColor: list.accentColor
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: list.mediaTitle
                        color: "#e9ecf3"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: Format.joined([list.mediaArtist, list.mediaPlayerName])
                        color: "#9aa3b5"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                }

                EqBars {
                    color: list.accentColor
                    playing: list.mediaPlaying
                }

                IconButton {
                    accentColor: list.accentColor
                    iconName: list.mediaPlaying ? "pause" : "play"
                    text: list.mediaPlaying ? qsTr("Pause") : qsTr("Play")
                    enabled: list.mediaCanPlayPause
                    onClicked: list.playPauseRequested()
                }
            }
        }

        Repeater {
            model: list.shownItems

            delegate: ListRow {
                id: jobRow

                required property var modelData

                onClicked: jobRow.modelData.activateRequested()

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    anchors.topMargin: 10
                    anchors.bottomMargin: 10
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 22
                        spacing: 10

                        ActivityIcon {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            item: jobRow.modelData
                            color: list.accentColor
                        }
                        Text {
                            Layout.fillWidth: true
                            text: Format.joined([jobRow.modelData.title, jobRow.modelData.detail])
                            color: "#e9ecf3"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            textFormat: Text.PlainText
                        }
                        Text {
                            visible: jobRow.modelData.percent >= 0
                            text: qsTr("%1%").arg(Math.round(jobRow.modelData.percent))
                            color: "#c9cfdb"
                            font.pixelSize: 12
                            font.features: { "tnum": 1 }
                        }
                        JobButtons {
                            item: jobRow.modelData
                            accentColor: list.accentColor
                            size: 22
                        }
                    }

                    ProgressBar {
                        Layout.fillWidth: true
                        accentColor: list.accentColor
                        percent: jobRow.modelData.percent
                        paused: jobRow.modelData.paused
                    }

                    Text {
                        Layout.fillWidth: true
                        text: jobRow.modelData.paused
                            ? Format.joined([jobRow.modelData.owner, qsTr("Paused")])
                            : Format.joined([jobRow.modelData.owner, jobRow.modelData.progressText])
                        color: "#8a93a6"
                        font.pixelSize: 11
                        font.features: { "tnum": 1 }
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.preferredHeight: list.moreHeight - list.rowSpacing
            visible: list.more > 0
            text: qsTr("and %1 more").arg(list.more)
            horizontalAlignment: Text.AlignHCenter
            color: "#8a93a6"
            font.pixelSize: 11
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
