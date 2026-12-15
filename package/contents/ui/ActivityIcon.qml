/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * An ActivityItem's icon: what it is while it runs, a check mark when it is
 * done, a warning when it failed.
 */
WispIcon {
    property var item: null

    name: item?.status === "done" ? "check"
        : item?.status === "failed" ? "alert"
        : (item?.iconName ?? "folder")
    strokeWidth: 2
}
