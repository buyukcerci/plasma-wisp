// SPDX-License-Identifier: GPL-2.0-or-later
// Where the stand-in ImageColors saves its grab, how many grabs it made, and
// what works out the colors of a grab: preview.py sets analyzer to an
// object with analyze(image) -> { palette, dominant, highlight }.
pragma Singleton
import QtQuick
QtObject {
    property string grabPath
    property int grabs: 0
    property QtObject analyzer: null
    function analyze(image) {
        return analyzer ? analyzer.analyze(image) : {};
    }
}
