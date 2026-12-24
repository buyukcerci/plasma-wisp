// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the private LocalFiles: a local URL whose last part has no
// dot is taken for a folder ("Backup" is, "big.iso" is not). Like the real
// one, it answers later, not from inside the call.
pragma Singleton
import QtQuick

QtObject {
    function findFolder(url, callback) {
        const text = String(url).replace(/\/+$/, "");
        if (text.startsWith("file:")) {
            Qt.callLater(callback, /\.[^\/]*$/.test(text) ? text.replace(/\/[^\/]*$/, "") : text);
        }
    }
}
