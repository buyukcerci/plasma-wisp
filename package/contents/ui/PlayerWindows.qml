/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.taskmanager as TaskManager

/*
 * Brings a media player's window to the front.
 *
 * On Wayland an app's own MPRIS Raise is often refused by the compositor's
 * focus stealing prevention, so the window is found in Plasma's task model
 * (as the task manager does) and activated from there. MPRIS Raise is the
 * fallback when no window matches.
 */
QtObject {
    id: windows

    property TaskManager.TasksModel tasks: TaskManager.TasksModel {
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
    }

    // The best matching window of player, or an invalid index.
    function windowFor(player: var): var {
        const pids = [player.instancePid, player.kdePid].filter(pid => pid > 0);
        const entry = String(player.desktopEntry || "").toLowerCase();

        let best = null;
        let bestScore = 0;
        let bestTime = -1;
        for (let row = 0; row < windows.tasks.rowCount(); ++row) {
            const index = windows.tasks.index(row, 0);
            if (!windows.tasks.data(index, TaskManager.AbstractTasksModel.IsWindow)) {
                continue;
            }

            // A window of the very process is the best match; one of the
            // same app (desktop file) the next best.
            const pid = windows.tasks.data(index, TaskManager.AbstractTasksModel.AppPid);
            const appId = String(windows.tasks.data(index, TaskManager.AbstractTasksModel.AppId) || "").toLowerCase();
            let score = 0;
            if (pids.includes(pid)) {
                score = 2;
            } else if (entry.length > 0 && appId.length > 0
                       && (appId === entry || appId.endsWith("." + entry) || entry.endsWith("." + appId))) {
                score = 1;
            }
            if (score === 0) {
                continue;
            }

            // Among equal matches, the window used most recently.
            const lastActivated = windows.tasks.data(index, TaskManager.AbstractTasksModel.LastActivated);
            const time = lastActivated ? new Date(lastActivated).getTime() : 0;
            if (score > bestScore || (score === bestScore && time > bestTime)) {
                best = index;
                bestScore = score;
                bestTime = time;
            }
        }
        return best;
    }

    function raise(player: var): void {
        if (!player) {
            return;
        }
        const index = windowFor(player);
        if (index) {
            windows.tasks.requestActivate(index);
        } else if (player.canRaise) {
            player.Raise();
        }
    }
}
