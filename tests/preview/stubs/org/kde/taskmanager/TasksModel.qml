// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's TasksModel, for the preview only: one window per
// entry of TaskTest.windows ({ appId, appName, title, pid, lastActivated }).
import QtQml
QtObject {
    id: model
    enum GroupMode { GroupDisabled, GroupApplications }
    property int groupMode
    property bool filterByVirtualDesktop
    property bool filterByScreen
    property bool filterByActivity
    signal dataChanged()
    signal rowsInserted()
    property Connections test: Connections {
        target: TaskTest
        function onWindowsChanged() { model.dataChanged(); }
    }
    function rowCount() { return TaskTest.windows.length; }
    function index(row, column) { return { row: row }; }
    function data(index, role) {
        const w = TaskTest.windows[index.row];
        switch (role) {
        case 0: return w.title || "";
        case 257: return w.appId;
        case 258: return w.appName || "";
        case 262: return ["window-" + index.row];
        case 265: return true;
        case 280: return w.pid;
        case 290: return w.lastActivated;
        }
        return undefined;
    }
    function requestActivate(index) { TaskTest.activated = index.row; }
}
