/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import "events.js" as Events

/*
 * The collapsed capsule before a calendar event: a calendar mark in the
 * event's calendar color, its title, how long until it starts, and a button
 * to join when the event has a video meeting link.
 */
ContentLayer {
    id: compact

    // What CalendarSource gives: title, start, end, color, link.
    property var event: null
    property real now: Date.now()

    signal joinRequested()

    readonly property bool soon: event !== null && Events.minutesUntil(event, now) <= 1

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 6
        spacing: 10

        EventMark {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            tone: compact.tone
            eventColor: compact.event?.color ?? ""
            iconSize: 15
        }

        Text {
            Layout.fillWidth: true
            text: compact.event?.title ?? ""
            color: compact.tone.text
            font.pixelSize: 13
            font.weight: Font.Medium
            elide: Text.ElideRight
            maximumLineCount: 1
            textFormat: Text.PlainText
        }

        Text {
            text: compact.event ? Events.countdown(compact.event, compact.now, true) : ""
            color: compact.soon ? compact.tone.ink : compact.tone.textFigures
            font.pixelSize: 12
            font.weight: compact.soon ? Font.DemiBold : Font.Normal
            font.features: { "tnum": 1 }
            textFormat: Text.PlainText
        }

        IconButton {
            visible: (compact.event?.link ?? "").length > 0
            tone: compact.tone
            iconName: "video"
            iconSize: 15
            text: i18nc("@action:button a video meeting", "Join")
            onClicked: compact.joinRequested()
        }

        // Room for the countdown at the end when there is no button.
        Item {
            visible: (compact.event?.link ?? "").length === 0
            Layout.preferredWidth: 8
        }
    }
}
