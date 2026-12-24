// SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
// SPDX-License-Identifier: GPL-2.0-or-later
// Lets the preview wake the computer from a sleep, for the stand-in
// ClockWatch.
pragma Singleton
import QtQml

QtObject {
    signal jump()
}
