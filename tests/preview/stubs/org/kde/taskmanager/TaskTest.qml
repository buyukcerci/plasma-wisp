// SPDX-License-Identifier: GPL-2.0-or-later
// The windows the stand-in TasksModel lists, and the row it was last asked
// to activate; set and read by the preview.
pragma Singleton
import QtQml
QtObject {
    property var windows: []
    property int activated: -1
}
