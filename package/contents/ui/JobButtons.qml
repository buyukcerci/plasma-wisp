/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * Pause/resume and cancel for an ActivityItem, for the jobs that allow them.
 */
Row {
    id: buttons

    property var item: null
    property real size: 24
    property color accentColor: "white"

    spacing: 6
    visible: (item?.canPause ?? false) || (item?.canCancel ?? false)

    IconButton {
        accentColor: buttons.accentColor
        visible: buttons.item?.canPause ?? false
        size: buttons.size
        iconSize: 11
        iconName: buttons.item?.paused ? "play" : "pause"
        text: buttons.item?.paused ? qsTr("Resume") : qsTr("Pause")
        onClicked: buttons.item?.pauseToggleRequested()
    }
    IconButton {
        accentColor: buttons.accentColor
        visible: buttons.item?.canCancel ?? false
        size: buttons.size
        iconSize: 11
        iconName: "close"
        text: qsTr("Cancel")
        onClicked: buttons.item?.cancelRequested()
    }
}
