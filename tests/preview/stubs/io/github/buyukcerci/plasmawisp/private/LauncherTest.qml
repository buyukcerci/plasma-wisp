// SPDX-License-Identifier: GPL-2.0-or-later
// Lets the preview play an app that reports progress over the Unity Launcher
// API: set() adds or changes the app's row in the stand-in LauncherEntries.
pragma Singleton
import QtQml
QtObject {
    property var model: null
    function set(desktopEntry, progress, progressVisible) {
        for (let i = 0; i < model.count; ++i) {
            if (model.get(i).desktopEntry === desktopEntry) {
                model.set(i, { progress: progress, progressVisible: progressVisible });
                return;
            }
        }
        model.append({ desktopEntry: desktopEntry, progress: progress, progressVisible: progressVisible });
    }
}
