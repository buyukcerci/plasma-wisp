// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's ActivityInfo, for the preview only: the current
// activity is TaskTest.currentActivity.
import QtQml
QtObject {
    readonly property string currentActivity: TaskTest.currentActivity
}
