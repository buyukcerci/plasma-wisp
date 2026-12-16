// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the private AppLauncher: notes the apps it is asked to start.
pragma Singleton
import QtQuick
QtObject {
    property var started: []
    function start(desktopEntry) {
        started = started.concat([desktopEntry]);
        return true;
    }
}
