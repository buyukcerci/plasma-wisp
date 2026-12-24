// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the C++ ClockWatch, for the preview only: the clock jumps when
// the preview says so, through ClockTest.
import QtQuick

QtObject {
    id: watch

    property bool enabled: false
    signal jumped()

    property Connections test: Connections {
        target: ClockTest
        function onJump() {
            if (watch.enabled) {
                watch.jumped();
            }
        }
    }
}
