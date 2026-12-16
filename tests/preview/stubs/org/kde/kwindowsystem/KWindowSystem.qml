// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for KWindowSystem's QML singleton, for the preview only: whether
// the desktop is shown is set by the preview.
pragma Singleton
import QtQml
QtObject {
    property bool showingDesktop: false
}
