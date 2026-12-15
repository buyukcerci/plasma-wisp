/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick

import io.github.buyukcerci.plasmawisp.private as Private

/*
 * Progress that apps report over the Unity Launcher API, the progress Plasma's
 * task manager draws on an app's button. Browsers report their downloads
 * this way (Chromium-based ones such as Brave and Chrome).
 *
 * An app reports one progress for all it does, not one per download.
 */
QtObject {
    id: source

    // The name the task manager shows for an app (desktop entry), and a way
    // to raise its window (desktop entry, app name). Set by WispController.
    property var appName: desktopEntry => ""
    property var raiseApp: (desktopEntry, appName) => false

    // The apps with progress to show (ActivityItems), newest first.
    property var items: []

    // Browsers: their progress is their downloads.
    readonly property var browsers: ["brave", "chrom", "vivaldi", "opera", "edge", "yandex", "thorium",
        "firefox", "librewolf", "zen", "floorp", "waterfox", "epiphany", "falkon", "browser"]

    function update(): void {
        const shown = [];
        for (let i = 0; i < source.rows.count; ++i) {
            const app = source.rows.objectAt(i) as ActivityItem;
            if (app && app.shown) {
                shown.push(app);
            }
        }
        shown.sort((a, b) => b.since - a.since);
        items = shown;
    }

    // "brave-browser" becomes "Brave Browser", "org.kde.foo" becomes "Foo".
    function prettyName(desktopEntry: string): string {
        const last = desktopEntry.split(".").pop() || desktopEntry;
        return last.split(/[-_]+/).filter(w => w.length > 0)
            .map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" ");
    }

    property Private.LauncherEntries entries: Private.LauncherEntries {}

    property Instantiator rows: Instantiator {
        model: source.entries

        onObjectAdded: Qt.callLater(source.update)
        onObjectRemoved: Qt.callLater(source.update)

        delegate: ActivityItem {
            id: app

            required property string desktopEntry
            required property int progress
            required property bool progressVisible

            readonly property bool browser: source.browsers.some(word => app.desktopEntry.toLowerCase().includes(word))
            // The highest progress seen while visible: apps may reset it as
            // they hide it.
            property int lastProgress: progress
            onProgressChanged: {
                if (progressVisible && progress > lastProgress) {
                    lastProgress = progress;
                }
            }
            onProgressVisibleChanged: {
                if (progressVisible) {
                    lastProgress = progress;
                }
            }

            key: "app:" + desktopEntry
            iconName: "download"
            owner: source.appName(desktopEntry) || source.prettyName(desktopEntry)
            // Hidden at (nearly) full progress: done. Hidden earlier: given up
            // or cancelled, which the app shows itself.
            status: progressVisible ? "running" : (lastProgress >= 95 ? "done" : "gone")
            title: status === "done"
                ? (browser ? qsTr("Download finished") : qsTr("Finished"))
                : (browser ? qsTr("Downloading") : qsTr("In progress"))
            // The app's name shows as the owner; no second line.
            detail: ""
            percent: status === "done" ? 100 : progress

            onShownChanged: Qt.callLater(source.update)
            onActivateRequested: source.raiseApp(desktopEntry, owner)
        }
    }
}
