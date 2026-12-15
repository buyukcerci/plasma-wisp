// SPDX-License-Identifier: GPL-2.0-or-later
// Where the stand-in ImageColors saves its grab, and the color it reports.
pragma Singleton
import QtQuick
QtObject {
    property string grabPath
    property color highlight: "#ff8a5b"
    property int grabs: 0
}
