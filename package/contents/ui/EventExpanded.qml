/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import "events.js" as Events
import "format.js" as Format

/*
 * A calendar event while hovered: its title, time and meeting service, how
 * long until it starts, the event after it, a Join button when it has a
 * video meeting link, and a button that hides it.
 */
ContentLayer {
    id: expanded

    // What CalendarSource gives: title, description, start, end, color,
    // link, service; and the next event after now, or null.
    property var event: null
    property var nextEvent: null
    property real now: Date.now()

    signal joinRequested()
    signal dismissRequested()

    readonly property bool hasLink: (event?.link ?? "").length > 0
    readonly property bool soon: event !== null && Events.minutesUntil(event, now) <= 1

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 14
        anchors.topMargin: 14
        anchors.bottomMargin: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            EventMark {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                tone: expanded.tone
                eventColor: expanded.event?.color ?? ""
                iconSize: 20
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: expanded.event?.title ?? ""
                    color: expanded.tone.text
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    text: expanded.event
                        ? Format.joined([Events.timeRange(expanded.event), expanded.event.service])
                        : ""
                    color: expanded.tone.textSecondary
                    font.pixelSize: 12
                    font.features: { "tnum": 1 }
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
            }

            Text {
                Layout.alignment: Qt.AlignTop
                text: expanded.event ? Events.countdown(expanded.event, expanded.now, false) : ""
                color: expanded.soon ? expanded.tone.ink : expanded.tone.text
                font.pixelSize: 13
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
                textFormat: Text.PlainText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: expanded.nextEvent
                    ? i18nc("the event after this one: time, title", "Next: %1", Format.joined([
                        Events.timeOfDay(expanded.nextEvent.start), expanded.nextEvent.title]))
                    : ""
                color: expanded.tone.textMuted
                font.pixelSize: 11
                font.features: { "tnum": 1 }
                elide: Text.ElideRight
                maximumLineCount: 1
                textFormat: Text.PlainText
            }

            // Join: a pill with the camera and the word, the one action
            // that matters here.
            Item {
                id: joinButton

                visible: expanded.hasLink
                Layout.preferredWidth: joinRow.implicitWidth + 26
                Layout.preferredHeight: 30

                Accessible.role: Accessible.Button
                Accessible.name: i18nc("@action:button a video meeting", "Join")
                Accessible.onPressAction: expanded.joinRequested()

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: joinArea.pressed ? Qt.alpha(expanded.tone.ink, expanded.tone.dark ? 0.5 : 0.36)
                        : joinArea.containsMouse ? Qt.alpha(expanded.tone.ink, expanded.tone.dark ? 0.36 : 0.26)
                        : Qt.alpha(expanded.tone.ink, expanded.tone.dark ? 0.24 : 0.16)
                    border.width: 1
                    border.color: Qt.alpha(expanded.tone.ink, joinArea.containsMouse ? 0.7 : 0.45)

                    Behavior on color {
                        ColorAnimation { duration: 150 }
                    }
                }

                Row {
                    id: joinRow
                    anchors.centerIn: parent
                    spacing: 6

                    WispIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 15
                        height: 15
                        name: "video"
                        color: expanded.tone.text
                        strokeWidth: 2
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: i18nc("@action:button a video meeting", "Join")
                        color: expanded.tone.text
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        textFormat: Text.PlainText
                    }
                }

                MouseArea {
                    id: joinArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: expanded.joinRequested()
                }
            }

            IconButton {
                tone: expanded.tone
                iconName: "close"
                iconSize: 12
                text: i18nc("@action:button", "Hide this event")
                onClicked: expanded.dismissRequested()
            }
        }
    }
}
