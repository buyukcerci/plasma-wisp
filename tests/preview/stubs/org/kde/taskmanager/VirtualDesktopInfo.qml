// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's VirtualDesktopInfo, for the preview only: the
// current desktop is TaskTest.currentDesktop.
import QtQml
QtObject {
    readonly property var currentDesktop: TaskTest.currentDesktop
}
