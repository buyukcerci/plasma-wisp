// SPDX-License-Identifier: GPL-2.0-or-later
// The windows the stand-in TasksModel lists, the active one, the current
// desktop and activity, and the row it was last asked to activate; set and
// read by the preview.
pragma Singleton
import QtQml
QtObject {
    // Each window: { id, appId, appName, title, pid, lastActivated,
    // fullScreen, minimized, screen, geometry, maximized, desktop
    // ("desktop-1" by default, "all" for every desktop), activity
    // ("activity-1" by default, "all" for every activity), attention (it
    // demands attention) }. Without an id a
    // window is known by its place in the list.
    property var windows: []
    // The place in windows of the window last asked to activate, or -1.
    property int activated: -1
    // The place in windows of the active window, or -1.
    property int active: -1
    property string currentDesktop: "desktop-1"
    property string currentActivity: "activity-1"
    // How a change of windows reaches the models: "rows" as Plasma's model
    // sends it (rows inserted and removed, and data changed for just the
    // rows and roles that changed), or "layoutChanged" alone.
    property string changeSignal: "rows"
    // How many signals the models sent, by kind, for the preview to check.
    property var sent: ({})
}
