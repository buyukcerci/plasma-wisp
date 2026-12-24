// SPDX-License-Identifier: GPL-2.0-or-later
// The events the stand-in calendar plugin holds: {title, description, start,
// end (ms since the epoch), allDay, color, type ("Events" or "Todo")}. loads
// counts the plugins loaded; startedOn is the day the shell was started, if
// not today; with quiet, nobody is told of a change of events.
pragma Singleton
import QtQuick
QtObject {
    property var events: []
    property int loads: 0
    property var startedOn: undefined
    property bool quiet: false
}
