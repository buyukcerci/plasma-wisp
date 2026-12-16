// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's TasksModel, for the preview only: one window per
// entry of TaskTest.windows ({ appId, appName, title, pid, lastActivated,
// fullScreen, minimized, screen, geometry, maximized }), the active one being
// TaskTest.active.
import QtQml
QtObject {
    id: model
    enum GroupMode { GroupDisabled, GroupApplications }
    property int groupMode
    property bool filterByVirtualDesktop
    property bool filterByScreen
    property bool filterByActivity
    property var virtualDesktop
    property string activity
    readonly property var activeTask: TaskTest.active >= 0 ? index(TaskTest.active, 0) : { row: -1, valid: false }
    signal dataChanged(var topLeft, var bottomRight, var roles)
    signal rowsInserted()
    signal rowsRemoved()
    signal rowsMoved()
    signal layoutChanged()
    signal modelReset()
    property Connections test: Connections {
        target: TaskTest
        function onWindowsChanged() {
            if (TaskTest.changeSignal === "layoutChanged") {
                model.layoutChanged();
            } else {
                model.dataChanged(null, null, []);
            }
        }
    }
    function rowCount() { return TaskTest.windows.length; }
    function index(row, column) { return { row: row, valid: row >= 0 && row < TaskTest.windows.length }; }
    function data(index, role) {
        const w = TaskTest.windows[index.row];
        switch (role) {
        case 0: return w.title || "";
        case 257: return w.appId;
        case 258: return w.appName || "";
        case 262: return ["window-" + index.row];
        case 265: return true;
        case 270: return index.row === TaskTest.active;
        case 271: return w.minimized === true;
        case 272: return w.fullScreen === true;
        case 273: return w.screen ?? Qt.rect(0, 0, 1920, 1080);
        case 274: return w.geometry ?? Qt.rect(100, 100, 800, 600);
        case 275: return w.maximized === true;
        case 280: return w.pid;
        case 290: return w.lastActivated;
        }
        return undefined;
    }
    function requestActivate(index) { TaskTest.activated = index.row; }
}
