// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the C++ InputRegion, for the preview only: it records the
// rectangle instead of setting the window's mask.
import QtQuick
QtObject {
    property Window window
    property rect rect
}
