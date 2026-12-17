// SPDX-License-Identifier: GPL-2.0-or-later
// The browser's own player the stand-in BrowserPlayer finds; set by the preview.
pragma Singleton
import QtQml
QtObject {
    property QtObject player: null
}
