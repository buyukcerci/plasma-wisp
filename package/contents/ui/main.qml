/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasmoid

/*
 * The plasmoid only hosts the wisp. It has to live somewhere (the desktop or
 * a panel), but what people see is the floating WispWindow at the top center
 * of the screen, not this item.
 */
PlasmoidItem {
    id: root

    preferredRepresentation: compactRepresentation

    compactRepresentation: Kirigami.Icon {
        source: Plasmoid.icon
        active: compactMouse.containsMouse

        MouseArea {
            id: compactMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 16

        PlasmaComponents.Label {
            Layout.fillWidth: true
            text: i18n("Plasma Wisp is running at the top of the screen.")
            wrapMode: Text.WordWrap
        }
    }

    WispWindow {
        accentColor: Kirigami.Theme.highlightColor
    }
}
