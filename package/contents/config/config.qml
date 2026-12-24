/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.configuration
import org.kde.plasma.workspace.calendar as PlasmaCalendar

ConfigModel {
    id: configModel

    ConfigCategory {
        name: i18nc("@title settings page", "General")
        icon: "io.github.buyukcerci.plasmawisp"
        source: "ConfigGeneral.qml"
    }

    // The Calendars page: which calendars of KDE's PIM apps the wisp shows
    // events from. It is the "PIM Events" calendar plugin's own page
    // (kdepim-addons), the one the Digital Clock shows, and the choice is
    // shared with it. Only there when the plugin is installed.
    readonly property PlasmaCalendar.EventPluginsManager calendarPlugins: PlasmaCalendar.EventPluginsManager {}

    readonly property Instantiator calendarPages: Instantiator {
        model: configModel.calendarPlugins.model
        delegate: ConfigCategory {
            required property string decoration
            required property string configUi
            required property string configModule
            required property string configComponent
            required property string pluginId

            name: i18nc("@title settings page", "Calendars")
            icon: decoration
            source: configUi
            configUiModule: configModule
            configUiComponent: configComponent
            visible: pluginId === "pimevents"
        }

        onObjectAdded: (index, object) => configModel.appendCategory(object)
        onObjectRemoved: (index, object) => configModel.removeCategory(object)
    }
}
