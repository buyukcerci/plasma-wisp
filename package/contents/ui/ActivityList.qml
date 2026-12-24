/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "events.js" as Events
import "format.js" as Format

/*
 * Everything that is going on, as a list (docs/mockup): the calendar event
 * coming up, if any, with a button to join its meeting and one that hides
 * it, then the music, then the jobs, newest first. Clicking a row joins the
 * meeting, raises the app or opens where the files went. At most maxRows
 * rows; a line under them counts the rest.
 */
ContentLayer {
    id: list

    // Row sizes, for the wisp to size itself (see rowsHeight()).
    readonly property int rowHeight: 70
    readonly property int rowSpacing: 6
    readonly property int padding: 10
    readonly property int moreHeight: 18
    property int maxRows: 3

    // What CalendarSource gives, or null; and the time to count from.
    property var event: null
    property real now: Date.now()

    property bool mediaShown: false
    property url mediaArtUrl
    property string mediaTitle
    property string mediaArtist
    property string mediaPlayerName
    property bool mediaPlaying: false
    property bool mediaCanPlayPause: false

    // ActivityItems, newest first.
    property var items: []

    signal joinRequested()
    signal dismissRequested()
    signal mediaActivated()
    signal playPauseRequested()

    readonly property int fixedRows: (event ? 1 : 0) + (mediaShown ? 1 : 0)
    readonly property int total: fixedRows + items.length
    readonly property int rowCount: Math.min(total, maxRows)
    readonly property var shownItems: items.slice(0, Math.max(0, rowCount - fixedRows))
    readonly property int more: total - rowCount

    // The height the list needs for count rows, with more rows left out.
    function rowsHeight(count: int, more: int): int {
        return 2 * padding + count * rowHeight + Math.max(0, count - 1) * rowSpacing + (more > 0 ? moreHeight : 0);
    }

    component ListRow: Item {
        id: row

        property bool clickable: true

        signal clicked()

        Layout.fillWidth: true
        Layout.preferredHeight: list.rowHeight

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: Qt.alpha(list.tone.ink, mouseArea.containsMouse ? list.tone.washHover : 0)

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: row.clickable
            cursorShape: row.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (row.clickable) {
                    row.clicked();
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: list.padding
        spacing: list.rowSpacing

        ListRow {
            id: eventRow

            readonly property bool hasLink: (list.event?.link ?? "").length > 0

            visible: list.event !== null
            clickable: hasLink
            onClicked: list.joinRequested()

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12

                EventMark {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    tone: list.tone
                    eventColor: list.event?.color ?? ""
                    iconSize: 20
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: list.event?.title ?? ""
                        color: list.tone.text
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: list.event ? Format.joined([Events.countdown(list.event, list.now, false),
                                                          Events.timeRange(list.event), list.event.service]) : ""
                        color: list.tone.textSecondary
                        font.pixelSize: 12
                        font.features: { "tnum": 1 }
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                }

                IconButton {
                    visible: eventRow.hasLink
                    tone: list.tone
                    iconName: "video"
                    iconSize: 15
                    text: i18nc("@action:button a video meeting", "Join")
                    onClicked: list.joinRequested()
                }
                IconButton {
                    tone: list.tone
                    iconName: "close"
                    iconSize: 12
                    text: i18nc("@action:button", "Hide this event")
                    onClicked: list.dismissRequested()
                }
            }
        }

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
                    accentColor: list.tone.accent
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: list.mediaTitle
                        color: list.tone.text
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
                        color: list.tone.textSecondary
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }
                }

                EqBars {
                    color: list.tone.ink
                    playing: list.mediaPlaying
                }

                IconButton {
                    tone: list.tone
                    iconName: list.mediaPlaying ? "pause" : "play"
                    text: list.mediaPlaying ? i18nc("@action:button media", "Pause") : i18nc("@action:button media", "Play")
                    available: list.mediaCanPlayPause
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
                            color: list.tone.ink
                        }
                        Text {
                            Layout.fillWidth: true
                            text: Format.joined([jobRow.modelData.title, jobRow.modelData.detail])
                            color: list.tone.text
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            textFormat: Text.PlainText
                        }
                        Text {
                            visible: jobRow.modelData.percent >= 0
                            text: Format.percent(jobRow.modelData.percent)
                            color: list.tone.textFigures
                            font.pixelSize: 12
                            font.features: { "tnum": 1 }
                        }
                        JobButtons {
                            item: jobRow.modelData
                            tone: list.tone
                            size: 22
                        }
                    }

                    ProgressBar {
                        Layout.fillWidth: true
                        tone: list.tone
                        percent: jobRow.modelData.percent
                        paused: jobRow.modelData.paused
                    }

                    Text {
                        Layout.fillWidth: true
                        text: jobRow.modelData.paused
                            ? Format.joined([jobRow.modelData.owner, i18nc("a job is paused", "Paused")])
                            : Format.joined([jobRow.modelData.owner, jobRow.modelData.progressText])
                        color: list.tone.textMuted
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
            text: i18ncp("more things in progress than the list shows", "and %1 more", "and %1 more", list.more)
            horizontalAlignment: Text.AlignHCenter
            color: list.tone.textMuted
            font.pixelSize: 11
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
