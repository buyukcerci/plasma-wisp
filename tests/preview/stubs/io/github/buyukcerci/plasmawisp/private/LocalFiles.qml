// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for the private LocalFiles: a local URL whose last part has no
// dot is taken for a folder ("Backup" is, "big.iso" is not).
pragma Singleton
import QtQuick
QtObject {
    function isFolder(url) {
        const text = String(url);
        return text.startsWith("file:") && !/\.[^\/]*$/.test(text.replace(/\/+$/, ""));
    }
}
