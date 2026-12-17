/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick

import org.kde.notificationmanager as NotificationManager

import io.github.buyukcerci.plasmawisp.private as Private

import "format.js" as Format

/*
 * File copies and other KDE jobs (KJob progress), read from Plasma's own
 * notification model, the one the Notifications widget shows jobs from.
 *
 * Plasma's notification server lives in plasmashell, next to this widget,
 * and the model shares it. Creating the model before the server is up
 * would make the widget start a server of its own, so the model waits until
 * the Notifications widget has started it (Server.valid).
 */
QtObject {
    id: source

    // Off: no jobs are read.
    property bool enabled: true

    // Opens a folder's URL, or raises an app's window (desktop entry, app
    // name). Set by WispController.
    property var openUrl: url => Qt.openUrlExternally(url)
    property var raiseApp: (desktopEntry, appName) => false

    // The jobs to show (ActivityItems), newest first.
    property var items: []

    function update(): void {
        const shown = [];
        for (let i = 0; i < source.rows.count; ++i) {
            const job = source.rows.objectAt(i) as ActivityItem;
            if (job && job.shown) {
                shown.push(job);
            }
        }
        shown.sort((a, b) => b.since - a.since);
        items = shown;
    }

    // The folder that holds a file URL.
    function folderOf(url: string): string {
        return url.replace(/\/+$/, "").replace(/\/[^\/]*$/, "") || url;
    }

    property Instantiator model: Instantiator {
        active: source.enabled && NotificationManager.Server.valid
        delegate: NotificationManager.Notifications {
            showNotifications: false
            showJobs: true
            showExpired: true
            showDismissed: true
            groupMode: NotificationManager.Notifications.GroupDisabled
        }
    }

    property Instantiator rows: Instantiator {
        model: source.model.object

        onObjectAdded: Qt.callLater(source.update)
        onObjectRemoved: Qt.callLater(source.update)

        delegate: ActivityItem {
            id: job

            required property var notificationId
            required property string summary
            required property string applicationName
            required property string desktopEntry
            required property int jobState
            required property int percentage
            required property int jobError
            required property bool suspendable
            required property bool killable
            // A NotificationManager.Job, with the details.
            required property var jobDetails

            readonly property real processedBytes: jobDetails?.processedBytes ?? 0
            readonly property real totalBytes: jobDetails?.totalBytes ?? 0
            readonly property real speed: jobDetails?.speed ?? 0

            // The folder a click opens: where the copy goes. Only local
            // folders: a remote destination (sftp:, smb:, http:) would open
            // in whatever app takes that scheme, and a file, maybe still
            // half written, would open in its app. A file shows its folder.
            function targetFolder(): string {
                const done = String(jobDetails?.effectiveDestUrl ?? "");
                const url = done.length > 0 ? done : String(jobDetails?.destUrl ?? "");
                if (!url.startsWith("file:")) {
                    return "";
                }
                return Private.LocalFiles.isFolder(url) ? url : source.folderOf(url);
            }

            key: "job:" + notificationId
            iconName: "folder"
            owner: applicationName
            status: {
                switch (jobState) {
                case NotificationManager.Notifications.JobStateRunning:
                    return "running";
                case NotificationManager.Notifications.JobStateSuspended:
                    return "paused";
                }
                return jobError === 0 ? "done" : "failed";
            }
            title: status === "done" ? qsTr("Done")
                 : status === "failed" ? qsTr("Failed")
                 : (summary || applicationName || qsTr("Working"))
            detail: Format.plain(jobDetails?.text) || applicationName
            percent: status === "done" ? 100 : percentage
            progressText: {
                if (ended) {
                    return "";
                }
                const amount = totalBytes > 0
                    ? qsTr("%1 of %2").arg(Format.bytes(processedBytes)).arg(Format.bytes(totalBytes))
                    : "";
                const rate = speed > 0 && !paused ? qsTr("%1/s").arg(Format.bytes(speed)) : "";
                const left = speed > 0 && !paused && totalBytes > processedBytes
                    ? Format.remaining((totalBytes - processedBytes) / speed) : "";
                return Format.joined([amount, rate, left]);
            }
            canPause: suspendable && !ended
            canCancel: killable && !ended

            onShownChanged: Qt.callLater(source.update)

            onActivateRequested: {
                const folder = targetFolder();
                if (folder.length > 0) {
                    source.openUrl(folder);
                } else {
                    source.raiseApp(desktopEntry, applicationName);
                }
            }
            onPauseToggleRequested: {
                if (paused) {
                    jobDetails?.resume();
                } else {
                    jobDetails?.suspend();
                }
            }
            onCancelRequested: jobDetails?.kill()
        }
    }
}
