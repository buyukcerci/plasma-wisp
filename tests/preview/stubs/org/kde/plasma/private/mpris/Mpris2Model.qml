// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's Mpris2Model, for the preview only.
import QtQml
QtObject {
    readonly property QtObject currentPlayer: MprisTest.player
}
