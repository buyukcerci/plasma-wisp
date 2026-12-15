// SPDX-License-Identifier: GPL-2.0-or-later
// The events the stand-in calendar plugin holds: {title, description, start,
// end (ms since the epoch), allDay, color}. loads counts the plugins loaded.
pragma Singleton
import QtQuick
QtObject {
    property var events: []
    property int loads: 0
}
