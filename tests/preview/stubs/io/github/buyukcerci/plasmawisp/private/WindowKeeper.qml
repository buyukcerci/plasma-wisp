// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the C++ WindowKeeper, for the preview only: it shows the
// window, on whatever screen it is.
import QtQuick

QtObject {
    property Window window
    property QtObject corona
    property bool shown: false
    onShownChanged: window.visible = shown
}
