// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's Mpris2Model, for the preview only: its rows hold
// MprisTest.players, each under the role "container", as Plasma's do.
import QtQml
import QtQml.Models
ListModel {
    id: model
    dynamicRoles: true
    readonly property QtObject currentPlayer: MprisTest.player
    readonly property var rows: MprisTest.players
    onRowsChanged: {
        clear();
        for (const player of rows) {
            append({ container: player });
        }
    }
    Component.onCompleted: rowsChanged()
}
