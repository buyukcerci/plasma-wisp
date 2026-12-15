// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Kirigami.Icon, for the preview only: a rounded square for any
// icon name, nothing for an empty one.
import QtQuick
Rectangle {
    property var source: ""
    readonly property bool valid: String(source).length > 0
    radius: 5
    color: "#7f8ea8"
}
