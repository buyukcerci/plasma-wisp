// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the private module's LauncherEntries, for the preview only:
// the rows are whatever the preview puts in through LauncherTest.
import QtQml
import QtQml.Models
ListModel {
    id: entries
    Component.onCompleted: LauncherTest.model = entries
}
