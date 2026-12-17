// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the plasmoid's BrowserPlayer, for the preview only: the
// browser's own player is BrowserPlayerTest.player when it belongs to
// browserPid.
import QtQml
QtObject {
    property int browserPid: 0
    readonly property QtObject player: browserPid > 0 && BrowserPlayerTest.player
        && BrowserPlayerTest.player.instancePid === browserPid ? BrowserPlayerTest.player : null
}
