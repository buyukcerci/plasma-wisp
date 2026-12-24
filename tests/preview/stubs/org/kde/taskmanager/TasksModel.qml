// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's TasksModel, for the preview only: one row per window
// of TaskTest.windows that passes the model's filters, the active one being
// TaskTest.active.
//
// Like Plasma's model it filters by virtual desktop and activity when asked
// to, and tells of a change the way Plasma's model does: rows inserted and
// removed for windows that come and go (closed, moved to another desktop, or
// the desktop switched), and data changed for just the rows and roles that
// changed. A view that only works when every change comes as "everything
// changed" fails here as it would in Plasma.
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
    readonly property var activeTask: {
        const row = rows.indexOf(TaskTest.active);
        return row >= 0 ? index(row, 0) : { row: -1, valid: false };
    }
    signal dataChanged(var topLeft, var bottomRight, var roles)
    signal rowsInserted(var parent, int first, int last)
    signal rowsRemoved(var parent, int first, int last)
    signal rowsMoved()
    signal layoutChanged()
    signal modelReset()

    // The places in TaskTest.windows of the rows, in order, and a copy of
    // each row's window as last told.
    property var rows: []
    property var told: []

    function key(place) {
        const w = TaskTest.windows[place];
        return w.id !== undefined ? String(w.id) : "place-" + place;
    }
    function passes(w) {
        const desktop = w.desktop ?? "desktop-1";
        const activity = w.activity ?? "activity-1";
        // One that demands attention shows wherever it is.
        return Boolean(w.attention) || (!filterByVirtualDesktop || desktop === "all" || desktop === String(virtualDesktop))
            && (!filterByActivity || activity === "all" || activity === model.activity);
    }
    function count(kind) {
        const sent = Object.assign({}, TaskTest.sent);
        sent[kind] = (sent[kind] ?? 0) + 1;
        TaskTest.sent = sent;
    }
    // The roles whose values differ between two copies of a window.
    function changedRoles(a, b) {
        const roles = [];
        const fields = [["title", 0], ["appId", 257], ["appName", 258], ["minimized", 271],
                        ["fullScreen", 272], ["screen", 273], ["geometry", 274], ["maximized", 275],
                        ["pid", 280], ["lastActivated", 290], ["desktop", 286], ["activity", 287],
                        ["attention", 288]];
        for (const [field, role] of fields) {
            if (String(a[field]) !== String(b[field])) {
                roles.push(role);
            }
        }
        return roles;
    }
    function refresh() {
        const places = [];
        for (let place = 0; place < TaskTest.windows.length; ++place) {
            if (passes(TaskTest.windows[place])) {
                places.push(place);
            }
        }
        const newKeys = places.map(key);
        const oldKeys = told.map(w => w.__key);
        const copies = places.map(place => Object.assign({ __key: key(place) }, TaskTest.windows[place]));
        if (TaskTest.changeSignal === "layoutChanged") {
            rows = places;
            told = copies;
            count("layoutChanged");
            layoutChanged();
            return;
        }
        // Removed rows, last first, as a model removes them.
        let current = told.slice();
        let currentPlaces = rows.slice();
        for (let row = current.length - 1; row >= 0; --row) {
            if (!newKeys.includes(current[row].__key)) {
                current.splice(row, 1);
                currentPlaces.splice(row, 1);
                rows = currentPlaces.slice();
                told = current.slice();
                count("rowsRemoved");
                rowsRemoved(null, row, row);
            }
        }
        // Inserted rows, at their new places.
        for (let row = 0; row < copies.length; ++row) {
            if (!oldKeys.includes(copies[row].__key)) {
                current.splice(row, 0, copies[row]);
                currentPlaces.splice(row, 0, places[row]);
                rows = currentPlaces.slice();
                told = current.slice();
                count("rowsInserted");
                rowsInserted(null, row, row);
            }
        }
        rows = places;
        told = copies;
        // Changed rows, with just the roles that changed.
        for (let row = 0; row < copies.length; ++row) {
            const before = current[row];
            const roles = before ? changedRoles(before, copies[row]) : [];
            if (roles.length > 0) {
                count("dataChanged");
                dataChanged(index(row, 0), index(row, 0), roles);
            }
        }
    }
    onVirtualDesktopChanged: refresh()
    onActivityChanged: refresh()
    onFilterByVirtualDesktopChanged: refresh()
    onFilterByActivityChanged: refresh()
    Component.onCompleted: refresh()

    property Connections test: Connections {
        target: TaskTest
        function onWindowsChanged() {
            model.refresh();
        }
        function onActiveChanged() {
            // Plasma's model tells of the active window as IsActive data.
            model.count("dataChanged");
            model.dataChanged(model.index(0, 0), model.index(Math.max(0, model.rows.length - 1), 0), [270]);
        }
    }
    function rowCount() { return rows.length; }
    function index(row, column) { return { row: row, valid: row >= 0 && row < rows.length }; }
    function data(index, role) {
        if (!index || !index.valid || index.row >= rows.length) {
            return undefined;
        }
        const place = rows[index.row];
        const w = TaskTest.windows[place];
        if (!w) {
            return undefined;
        }
        switch (role) {
        case 0: return w.title || "";
        case 257: return w.appId;
        case 258: return w.appName || "";
        case 262: return [w.id !== undefined ? "window-" + w.id : "window-" + place];
        case 265: return true;
        case 270: return place === TaskTest.active;
        case 271: return w.minimized === true;
        case 272: return w.fullScreen === true;
        case 273: return w.screen ?? Qt.rect(0, 0, 1920, 1080);
        case 274: return w.geometry ?? Qt.rect(100, 100, 800, 600);
        case 275: return w.maximized === true;
        case 280: return w.pid;
        case 285: return w.desktop === "all";
        case 286: return w.desktop === "all" ? [] : [w.desktop ?? "desktop-1"];
        case 287: return w.activity === "all" ? [] : [w.activity ?? "activity-1"];
        case 290: return w.lastActivated;
        }
        return undefined;
    }
    function requestActivate(index) { TaskTest.activated = rows[index.row]; }
}
