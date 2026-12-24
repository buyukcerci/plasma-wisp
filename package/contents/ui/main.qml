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
 * - In a panel it is marked hidden, which Plasma honours outside edit mode.
 *
 * Its keyboard shortcut (Configure > Keyboard Shortcuts) brings the wisp out
 * for a few seconds while a window has it tucked away.
 */
PlasmoidItem {
    id: root

    readonly property bool editing: Plasmoid.containment?.corona?.editMode ?? false

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: PlasmaCore.Types.HiddenStatus
    // The shortcut peeks at the wisp; there is no popup to open.
    activationTogglesExpanded: false

    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? fullRepresentation
        : compactRepresentation

    // A panel, where it is hidden outside edit mode.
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

    Connections {
        target: Plasmoid
        function onActivated(): void {
            controller.peek();
        }
        // Removed, the widget lives on until its "Undo" notification closes.
        function onDestroyedChanged(destroyed: bool): void {
            controller.removed = destroyed;
        }
    }

    // The wisp follows the settings as they change (config/main.xml).
    WispController {
        id: controller

        systemAccent: Kirigami.Theme.highlightColor
        // The Plasma color scheme (as the Plasma style shows it) is dark
        // when its background is.
        systemDark: Kirigami.Theme.backgroundColor.hslLightness < 0.5

        position: Plasmoid.configuration.position
        edgeOffset: Plasmoid.configuration.edgeOffset
        sizePercent: Plasmoid.configuration.sizePercent
        lineLength: Plasmoid.configuration.lineLength
        lineThickness: Plasmoid.configuration.lineThickness
        hideIdleLine: Plasmoid.configuration.hideIdleLine
        hideOnFullScreen: Plasmoid.configuration.hideOnFullScreen
        colorMode: Plasmoid.configuration.colorMode
        underWindow: Plasmoid.configuration.underWindow
        corona: Plasmoid.containment?.corona ?? null
        // The desktop knows where the panels are; from a panel it is learned.
        availableScreenRect: Plasmoid.formFactor === PlasmaCore.Types.Planar
            ? (Plasmoid.containment?.availableScreenRect ?? Qt.rect(0, 0, 0, 0)) : Qt.rect(0, 0, 0, 0)
        availableScreen: Plasmoid.containment?.screenGeometry ?? Qt.rect(0, 0, 0, 0)
        glowPercent: Plasmoid.configuration.glowPercent
        accentSource: Plasmoid.configuration.accentSource
        customAccent: Plasmoid.configuration.customAccent
        showMedia: Plasmoid.configuration.showMedia
        showJobs: Plasmoid.configuration.showJobs
        showDownloads: Plasmoid.configuration.showDownloads
        notificationGlow: Plasmoid.configuration.notificationGlow
        notificationSummary: Plasmoid.configuration.notificationSummary
        notificationSeconds: Plasmoid.configuration.notificationSeconds
        pauseHideDelay: Plasmoid.configuration.pauseHideDelay
        calendarEvents: Plasmoid.configuration.calendarEvents
        calendarLeadMinutes: Plasmoid.configuration.calendarLeadMinutes
        mailNotices: Plasmoid.configuration.mailNotices

        // Right-clicking the wisp opens the settings, since the widget
        // itself is out of sight.
        onConfigureRequested: Plasmoid.internalAction("configure")?.trigger()
    }
}
