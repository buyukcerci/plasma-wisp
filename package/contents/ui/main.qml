/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

/*
 * The plasmoid only hosts the wisp. It has to live somewhere (the desktop or
 * a panel), but what people see is the floating WispWindow at the top center
 * of the screen, so the plasmoid itself stays out of sight:
 *
 * - On the desktop it has no background and draws nothing. In edit mode it
 *   shows its icon, so it can still be found, moved and removed.
 * - In a panel or the system tray it is marked hidden, which Plasma honours
 *   outside edit mode (the tray lists it under its hidden items).
 */
PlasmoidItem {
    id: root

    readonly property bool editing: Plasmoid.containment?.corona?.editMode ?? false

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: PlasmaCore.Types.HiddenStatus

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? fullRepresentation
        : compactRepresentation

    // Panels and the system tray, where it is hidden outside edit mode.
    compactRepresentation: Kirigami.Icon {
        source: Plasmoid.icon
    }

    // The desktop: an empty, transparent spot, with the icon in edit mode.
    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.iconSizes.medium
        Layout.minimumHeight: Kirigami.Units.iconSizes.medium
        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
        Layout.preferredHeight: Kirigami.Units.iconSizes.medium

        Kirigami.Icon {
            anchors.fill: parent
            source: Plasmoid.icon
            visible: root.editing
        }
    }

    WispController {
        systemAccent: Kirigami.Theme.highlightColor
    }
}
