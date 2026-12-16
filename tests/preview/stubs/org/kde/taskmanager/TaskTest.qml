// SPDX-License-Identifier: GPL-2.0-or-later
// The windows the stand-in TasksModel lists, the active one, and the row it
// was last asked to activate; set and read by the preview.
pragma Singleton
import QtQml
QtObject {
    property var windows: []
    property int activated: -1
    // The row of the active window, or -1.
    property int active: -1
    // The signal a change of windows comes with: "dataChanged" or
    // "layoutChanged", as after a switch to another desktop.
    property string changeSignal: "dataChanged"
}
