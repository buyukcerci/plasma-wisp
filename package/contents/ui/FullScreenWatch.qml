/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.taskmanager as TaskManager

/*
 * Tells whether the active window is full screen on the wisp's screen, such
 * as a video or a game, so the wisp can step out of the way.
 *
 * It reads the active window from Plasma's task model, and only looks again
 * when the active window or one of the windows changes; nothing polls.
 */
QtObject {
    id: watch

    // Off: never full screen.
    property bool enabled: true
    // The wisp's screen, in the coordinates of all screens together. Empty:
    // any screen counts.
    property rect screenGeometry

    readonly property bool fullScreen: enabled && activeFullScreen

    property bool activeFullScreen: false

    readonly property var watchedRoles: [TaskManager.AbstractTasksModel.IsActive,
        TaskManager.AbstractTasksModel.IsFullScreen, TaskManager.AbstractTasksModel.IsMinimized,
        TaskManager.AbstractTasksModel.ScreenGeometry]

    function update(): void {
        const index = tasks.activeTask;
        if (!enabled || !index || !index.valid) {
            activeFullScreen = false;
            return;
        }
        const fullScreen = tasks.data(index, TaskManager.AbstractTasksModel.IsFullScreen) === true;
        const minimized = tasks.data(index, TaskManager.AbstractTasksModel.IsMinimized) === true;
        activeFullScreen = fullScreen && !minimized && onWispScreen(tasks.data(index, TaskManager.AbstractTasksModel.ScreenGeometry));
    }

    // Whether a window's screen (its geometry) is the wisp's.
    function onWispScreen(geometry: var): bool {
        if (!geometry || geometry.width <= 0 || screenGeometry.width <= 0) {
            return true;
        }
        const x = geometry.x + geometry.width / 2;
        const y = geometry.y + geometry.height / 2;
        return x >= screenGeometry.x && x < screenGeometry.x + screenGeometry.width
            && y >= screenGeometry.y && y < screenGeometry.y + screenGeometry.height;
    }

    onEnabledChanged: update()
    onScreenGeometryChanged: update()

    property TaskManager.TasksModel tasks: TaskManager.TasksModel {
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false

        onActiveTaskChanged: Qt.callLater(watch.update)
        // Only the roles update() reads: not titles or moves, which change
        // all the time.
        onDataChanged: (topLeft, bottomRight, roles) => {
            if (!roles || roles.length === 0 || roles.some(role => watch.watchedRoles.includes(role))) {
                Qt.callLater(watch.update);
            }
        }
        onRowsInserted: Qt.callLater(watch.update)
        onRowsRemoved: Qt.callLater(watch.update)
    }
}
