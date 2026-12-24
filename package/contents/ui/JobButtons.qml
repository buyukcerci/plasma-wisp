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
    property WispTone tone: WispTone {}

    spacing: 6
    visible: (item?.canPause ?? false) || (item?.canCancel ?? false)

    IconButton {
        tone: buttons.tone
        visible: buttons.item?.canPause ?? false
        size: buttons.size
        iconSize: 11
        iconName: buttons.item?.paused ? "play" : "pause"
        text: buttons.item?.paused ? i18nc("@action:button a job", "Resume") : i18nc("@action:button a job", "Pause")
        onClicked: buttons.item?.pauseToggleRequested()
    }
    IconButton {
        tone: buttons.tone
        visible: buttons.item?.canCancel ?? false
        size: buttons.size
        iconSize: 11
        iconName: "close"
        text: i18nc("@action:button a job", "Cancel")
        onClicked: buttons.item?.cancelRequested()
    }
}
