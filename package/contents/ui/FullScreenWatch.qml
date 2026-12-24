/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.kwindowsystem
import org.kde.taskmanager as TaskManager

/*
 * Watches the windows around the wisp, so it can step out of their way:
 *
 * - fullScreen: the active window is full screen on the wisp's screen, such
 *   as a video or a game.
 * - covered: a window on the current desktop and activity reaches into the
 *   wisp's spot (zone), such as a maximized browser whose tabs run along the
 *   top of the screen under the wisp.
 *
 * Neither holds while the desktop is shown (Meta+D, Peek at Desktop): that
 * hides the windows without minimizing them, so the task model still lists
 * them where they were.
 *
 * It reads Plasma's task model, and only looks again when the active window
 * or one of the windows changes; nothing polls.
 */
QtObject {
    id: watch

    // Off: never full screen.
    property bool enabled: true
    // Off: never covered.
    property bool watchCovered: false
    // The wisp's screen, in the coordinates of all screens together. Empty:
    // any screen counts.
    property rect screenGeometry
    // Where the wisp sits, in the coordinates of all screens together: a
    // window that overlaps it is under the wisp.
    property rect zone

    // Whether the desktop is shown, with every window hidden.
    readonly property bool showingDesktop: KWindowSystem.showingDesktop

    readonly property bool fullScreen: enabled && activeFullScreen && !showingDesktop
    readonly property bool covered: watchCovered && !showingDesktop && coveringWindows.length > 0
    // The windows that reach into the wisp's spot.
    readonly property var coveringWindows: zone.width > 0
        ? windowRects.filter(r => r.x < zone.x + zone.width && r.x + r.width > zone.x
                                  && r.y < zone.y + zone.height && r.y + r.height > zone.y)
        : []

    // Says in the journal why the wisp steps aside, so a stray window can be
    // found: journalctl --user -u plasma-plasmashell -f | grep plasma-wisp
    onCoveredChanged: {
        if (covered) {
            console.info("plasma-wisp: stepping aside for", coveringWindows.map(r =>
                `${r.appId || "?"} at ${r.x},${r.y} ${r.width}x${r.height}`).join("; "),
                "- wisp spot", `${zone.x},${zone.y} ${zone.width}x${zone.height}`);
        } else {
            console.info("plasma-wisp: back out", showingDesktop ? "(desktop shown)" : "");
        }
    }

    // How far maximized windows on the wisp's screen stay from its top and
    // bottom edges, which is where panels are; -1 until one has been seen.
    property int maximizedTop: -1
    property int maximizedBottom: -1

    property bool activeFullScreen: false
    // The shown windows on the wisp's screen, as { x, y, width, height }.
    property var windowRects: []

    // The current desktop on the wisp's screen: KWin can keep a current
    // desktop for each screen, in the versions of Plasma that have
    // currentDesktopByScreenGeometry().
    property var currentDesktop: desktopInfo.currentDesktop

    function updateDesktop(): void {
        const onScreen = screenGeometry.width > 0 && typeof desktopInfo.currentDesktopByScreenGeometry === "function"
            ? desktopInfo.currentDesktopByScreenGeometry(screenGeometry) : undefined;
        currentDesktop = onScreen || desktopInfo.currentDesktop;
        Qt.callLater(update);
    }

    // The roles update() reads. Moves and resizes count only while it looks
    // for windows under the wisp, which a window dragged there can be.
    readonly property var watchedRoles: [TaskManager.AbstractTasksModel.IsActive,
        TaskManager.AbstractTasksModel.IsFullScreen, TaskManager.AbstractTasksModel.IsMinimized,
        TaskManager.AbstractTasksModel.ScreenGeometry].concat(watchCovered
        ? [TaskManager.AbstractTasksModel.Geometry, TaskManager.AbstractTasksModel.IsMaximized,
           TaskManager.AbstractTasksModel.IsWindow, TaskManager.AbstractTasksModel.VirtualDesktops,
           TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops, TaskManager.AbstractTasksModel.Activities]
        : [])

    function update(): void {
        updateFullScreen();
        updateWindows();
    }

    function updateFullScreen(): void {
        const index = tasks.activeTask;
        if (!enabled || !index || !index.valid) {
            activeFullScreen = false;
            return;
        }
        const fullScreen = tasks.data(index, TaskManager.AbstractTasksModel.IsFullScreen) === true;
        const minimized = tasks.data(index, TaskManager.AbstractTasksModel.IsMinimized) === true;
        activeFullScreen = fullScreen && !minimized && onWispScreen(tasks.data(index, TaskManager.AbstractTasksModel.ScreenGeometry));
    }

    function updateWindows(): void {
        const rects = [];
        let top = -1;
        let bottom = -1;
        const count = watchCovered ? tasks.rowCount() : 0;
        for (let row = 0; row < count; ++row) {
            const index = tasks.index(row, 0);
            if (tasks.data(index, TaskManager.AbstractTasksModel.IsWindow) !== true
                    || tasks.data(index, TaskManager.AbstractTasksModel.IsMinimized) === true
                    || !isHere(index)) {
                continue;
            }
            const geometry = tasks.data(index, TaskManager.AbstractTasksModel.Geometry);
            if (!geometry || !(geometry.width > 0) || !onWispScreen(geometry)) {
                continue;
            }
            rects.push({ x: geometry.x, y: geometry.y, width: geometry.width, height: geometry.height,
                         appId: tasks.data(index, TaskManager.AbstractTasksModel.AppId) || "" });
            if (tasks.data(index, TaskManager.AbstractTasksModel.IsMaximized) === true && screenGeometry.width > 0) {
                const above = Math.max(0, geometry.y - screenGeometry.y);
                const below = Math.max(0, screenGeometry.y + screenGeometry.height - geometry.y - geometry.height);
                top = top < 0 ? above : Math.min(top, above);
                bottom = bottom < 0 ? below : Math.min(bottom, below);
            }
        }
        // Kept while no maximized window shows, since panels rarely move.
        if (top >= 0) {
            maximizedTop = top;
            maximizedBottom = bottom;
        }
        const key = r => `${r.appId}:${r.x},${r.y},${r.width},${r.height}`;
        if (rects.map(key).join(";") !== windowRects.map(key).join(";")) {
            windowRects = rects;
        }
    }

    // Whether a window is on the current desktop and activity. The task
    // model lets one that demands attention through its filters wherever it
    // is, for the task manager to show.
    function isHere(index: var): bool {
        const among = (list, current) => {
            const names = Array.from(list || []).map(String);
            return names.length === 0 || !current || names.includes(String(current));
        };
        return (tasks.data(index, TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops) === true
                || among(tasks.data(index, TaskManager.AbstractTasksModel.VirtualDesktops), currentDesktop))
            && among(tasks.data(index, TaskManager.AbstractTasksModel.Activities), activityInfo.currentActivity);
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
    onWatchCoveredChanged: update()
    onScreenGeometryChanged: {
        updateDesktop();
        update();
    }

    property TaskManager.VirtualDesktopInfo desktopInfo: TaskManager.VirtualDesktopInfo {}
    property Connections desktopChanges: Connections {
        target: watch.desktopInfo
        ignoreUnknownSignals: true
        function onCurrentDesktopChanged(): void {
            watch.updateDesktop();
        }
        function onCurrentDesktopForScreenChanged(): void {
            watch.updateDesktop();
        }
    }
    property TaskManager.ActivityInfo activityInfo: TaskManager.ActivityInfo {
        onCurrentActivityChanged: Qt.callLater(watch.update)
    }

    // Only the windows on the current desktop and activity: the active
    // window is always one of them, and the others cannot be under the wisp.
    property TaskManager.TasksModel tasks: TaskManager.TasksModel {
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: true
        filterByScreen: false
        filterByActivity: true
        virtualDesktop: watch.currentDesktop
        activity: watch.activityInfo.currentActivity

        onActiveTaskChanged: Qt.callLater(watch.update)
        // Only the roles update() reads: not titles, which change all the
        // time, nor moves unless they matter (watchedRoles).
        onDataChanged: (topLeft, bottomRight, roles) => {
            if (!roles || roles.length === 0 || roles.some(role => watch.watchedRoles.includes(role))) {
                Qt.callLater(watch.update);
            }
        }
        onRowsInserted: Qt.callLater(watch.update)
        onRowsRemoved: Qt.callLater(watch.update)
        onRowsMoved: Qt.callLater(watch.update)
        // Sorting and some filter changes, such as a switch to another
        // desktop, come only as a new layout.
        onLayoutChanged: Qt.callLater(watch.update)
        onModelReset: Qt.callLater(watch.update)
    }
}
