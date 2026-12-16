// SPDX-License-Identifier: GPL-2.0-or-later
// The players the stand-in Mpris2Model reports; set by the preview.
pragma Singleton
import QtQml
QtObject {
    // The automatic choice (Mpris2Model.currentPlayer).
    property QtObject player: null
    // Every player in the list.
    property var players: []
}
