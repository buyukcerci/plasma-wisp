/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQml

/*
 * One thing in progress that the wisp shows: a file copy, a download.
 * JobSource and AppProgressSource fill these in; the wisp only reads them
 * and sends the requests below.
 *
 * When an item ends it stays shown for a few seconds, so the end can be
 * seen (a full trail, "Done"), then goes. Items that had already ended when
 * they were first seen are never shown.
 */
QtObject {
    id: item

    // Stays the same for the item's whole life.
    property string key
    // A WispIcon name.
    property string iconName: "folder"
    property string title
    // A second line: what and where ("3 of 5 files to Backup").
    property string detail
    // A third line: amounts, speed, time left. May be empty.
    property string progressText
    // The app behind it ("Dolphin"), and its desktop entry, if known.
    property string owner
    property string desktopEntry
    // The local folder or file it works on, which a click shows; may be empty.
    property string place
    // 0 to 100, or -1 when unknown.
    property real percent: -1
    // "running", "paused", "done", "failed", or "gone" (ended without
    // anything worth showing, such as a cancelled download).
    property string status: "running"
    property bool canPause: false
    property bool canCancel: false

    signal activateRequested()
    signal pauseToggleRequested()
    signal cancelRequested()

    readonly property bool paused: status === "paused"
    readonly property bool ended: status === "done" || status === "failed" || status === "gone"
    property bool lingering: false
    // Seen running or paused: only then is its end worth showing.
    property bool seenLive: false
    readonly property bool shown: !ended || lingering
    // When it was last shown (ms since the epoch); newer items come first.
    property real since: 0

    // How long an item stays after it ends.
    property int lingerTime: 4000

    onStatusChanged: {
        if (status === "running" || status === "paused") {
            seenLive = true;
        } else if ((status === "done" || status === "failed") && seenLive) {
            lingering = true;
            item.lingerTimer.restart();
        } else {
            lingering = false;
        }
    }
    onShownChanged: {
        if (shown) {
            since = Date.now();
        }
    }
    Component.onCompleted: {
        if (!ended) {
            seenLive = true;
        }
        if (shown) {
            since = Date.now();
        }
    }

    property Timer lingerTimer: Timer {
        interval: item.lingerTime
        onTriggered: item.lingering = false
    }
}
