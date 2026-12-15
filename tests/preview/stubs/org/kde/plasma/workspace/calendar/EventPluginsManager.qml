// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's EventPluginsManager: one "pimevents" plugin.
import QtQuick
QtObject {
    property var enabledPlugins: []
    property var model: [{ display: "PIM Events", pluginId: "pimevents", checked: false }]
    Component.onCompleted: CalendarTest.loads += 1
}
