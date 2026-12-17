/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls
import org.kde.plasma.workspace.calendar as PlasmaCalendar

import io.github.buyukcerci.plasmawisp.private as Private

/*
 * The settings page (right-click the widget in edit mode > Configure, or
 * right-click the wisp). Each cfg_ property is a setting from
 * config/main.xml; Plasma saves them on Apply, and the wisp follows at once.
 */
KCM.SimpleKCM {
    id: page

    property int cfg_position
    property alias cfg_edgeOffset: edgeOffsetBox.value
    property alias cfg_sizePercent: sizeBox.value
    property alias cfg_lineLength: lineLengthBox.value
    property alias cfg_lineThickness: lineThicknessBox.value
    property alias cfg_hideIdleLine: hideIdleLineBox.checked
    property alias cfg_hideOnFullScreen: hideOnFullScreenBox.checked
    property int cfg_colorMode
    property int cfg_underWindow
    property int cfg_glowPercent
    property int cfg_accentSource
    property color cfg_customAccent
    property alias cfg_showMedia: showMediaBox.checked
    property alias cfg_showJobs: showJobsBox.checked
    property alias cfg_showDownloads: showDownloadsBox.checked
    property alias cfg_notificationGlow: notificationGlowBox.checked
    property alias cfg_notificationSummary: notificationSummaryBox.checked
    property alias cfg_notificationSeconds: notificationSecondsBox.value
    property int cfg_pauseHideDelay
    property alias cfg_calendarEvents: calendarEventsBox.checked
    property alias cfg_calendarLeadMinutes: calendarLeadBox.value
    property alias cfg_mailNotices: mailNoticesBox.checked

    // Whether Plasma's calendar plugin for KDE's PIM apps (kdepim-addons)
    // is installed: the wisp reads events through it. Listing the plugins
    // loads none of them.
    readonly property bool pimEventsInstalled: {
        const plugins = calendarPlugins.model;
        for (let row = 0; row < (plugins?.rowCount() ?? 0); ++row) {
            if (plugins.get(row, "pluginId") === "pimevents") {
                return true;
            }
        }
        return false;
    }

    // KMail's new-mail notifier settings that a click needs to open the
    // mail itself; read when the page opens and with Check Again.
    property var mailNotifier: Private.MailNotifierSettings.read()
    readonly property bool kmailClickLimited: mailNoticesBox.checked && mailNotifier.kmail
        && !(mailNotifier.showButtons && mailNotifier.keepNotification)

    PlasmaCalendar.EventPluginsManager {
        id: calendarPlugins
    }

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: qsTr("Placement")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: qsTr("Position:")
            model: [qsTr("Top center"), qsTr("Top left"), qsTr("Top right"), qsTr("Bottom center")]
            currentIndex: page.cfg_position
            onActivated: index => page.cfg_position = index
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Distance from the edge:")
            QQC2.SpinBox {
                id: edgeOffsetBox
                from: 0
                to: 300
                editable: true
            }
            QQC2.Label {
                text: qsTr("px")
            }
        }

        QQC2.ComboBox {
            id: underWindowBox
            Kirigami.FormData.label: qsTr("Over windows:")
            model: [qsTr("Step aside, come out when something happens"), qsTr("Make room, as a panel does"),
                    qsTr("Stay on top of them")]
            currentIndex: page.cfg_underWindow
            onActivated: index => page.cfg_underWindow = index
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            text: underWindowBox.currentIndex === 0
                ? qsTr("When a window's tabs or title bar lie under the wisp, it tucks away as a slim line that clicks pass through. A keyboard shortcut (Keyboard Shortcuts page) brings it out.")
                : underWindowBox.currentIndex === 1
                ? qsTr("Maximized windows start below the wisp. Only at the top or bottom center; in a corner it steps aside instead.")
                : qsTr("The wisp stays over windows and may cover their tabs.")
        }

        QQC2.CheckBox {
            id: hideOnFullScreenBox
            Kirigami.FormData.label: qsTr("Full screen:")
            text: qsTr("Hide while a full-screen window is active")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: qsTr("Size")
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Capsule size:")
            QQC2.SpinBox {
                id: sizeBox
                from: 50
                to: 200
                stepSize: 10
                editable: true
            }
            QQC2.Label {
                text: qsTr("%")
            }
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Line length:")
            QQC2.SpinBox {
                id: lineLengthBox
                from: 40
                to: 600
                stepSize: 10
                editable: true
            }
            QQC2.Label {
                text: qsTr("px")
            }
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Line thickness:")
            QQC2.SpinBox {
                id: lineThicknessBox
                from: 1
                to: 16
                editable: true
            }
            QQC2.Label {
                text: qsTr("px")
            }
        }

        QQC2.CheckBox {
            id: hideIdleLineBox
            Kirigami.FormData.label: qsTr("When idle:")
            text: qsTr("Hide the line, show only when something happens")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: qsTr("Look")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: qsTr("Theme:")
            model: [qsTr("Automatic (follow the color scheme)"), qsTr("Light"), qsTr("Dark")]
            currentIndex: page.cfg_colorMode
            onActivated: index => page.cfg_colorMode = index
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Glow:")
            QQC2.Slider {
                id: glowSlider
                Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                from: 0
                to: 150
                stepSize: 10
                snapMode: QQC2.Slider.SnapAlways
                value: page.cfg_glowPercent
                onMoved: page.cfg_glowPercent = Math.round(value)
            }
            QQC2.Label {
                text: glowSlider.value === 0 ? qsTr("Off") : qsTr("%1%").arg(Math.round(glowSlider.value))
            }
        }

        QQC2.ButtonGroup {
            id: accentGroup
        }

        QQC2.RadioButton {
            Kirigami.FormData.label: qsTr("Accent color:")
            QQC2.ButtonGroup.group: accentGroup
            text: qsTr("From the cover art, else the system's")
            checked: page.cfg_accentSource === 0
            onToggled: if (checked) page.cfg_accentSource = 0
        }

        QQC2.RadioButton {
            QQC2.ButtonGroup.group: accentGroup
            text: qsTr("System accent color")
            checked: page.cfg_accentSource === 1
            onToggled: if (checked) page.cfg_accentSource = 1
        }

        RowLayout {
            QQC2.RadioButton {
                QQC2.ButtonGroup.group: accentGroup
                text: qsTr("Custom:")
                checked: page.cfg_accentSource === 2
                onToggled: if (checked) page.cfg_accentSource = 2
            }
            KQuickControls.ColorButton {
                enabled: page.cfg_accentSource === 2
                color: page.cfg_customAccent
                onColorChanged: page.cfg_customAccent = color
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: qsTr("Activity")
        }

        QQC2.CheckBox {
            id: showMediaBox
            Kirigami.FormData.label: qsTr("Show:")
            text: qsTr("Music and videos")
        }

        QQC2.CheckBox {
            id: showJobsBox
            text: qsTr("File copies and other jobs")
        }

        QQC2.CheckBox {
            id: showDownloadsBox
            text: qsTr("Downloads and other app progress")
        }

        QQC2.CheckBox {
            id: notificationGlowBox
            text: qsTr("A glow when a notification pops up")
        }

        QQC2.CheckBox {
            id: notificationSummaryBox
            text: qsTr("A short summary of the notification")
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Summary stays for:")
            enabled: notificationSummaryBox.checked
            QQC2.SpinBox {
                id: notificationSecondsBox
                from: 1
                to: 30
                editable: true
            }
            QQC2.Label {
                text: qsTr("seconds")
            }
        }

        QQC2.ComboBox {
            id: pauseBox

            // Seconds; 0 keeps paused media up. A delay set in the config
            // file that is not one of these is offered too, so the box
            // doesn't show another choice in its place.
            readonly property var presets: [0, 30, 60, 120, 300, 600]
            property int otherDelay: 0
            readonly property var delays: otherDelay > 0
                ? presets.concat([otherDelay]).sort((a, b) => a - b) : presets

            function noteDelay(): void {
                const value = page.cfg_pauseHideDelay;
                if (value > 0 && presets.indexOf(value) < 0) {
                    otherDelay = value;
                }
            }

            function label(seconds: int): string {
                if (seconds === 0) {
                    return qsTr("Stays until it stops");
                }
                if (seconds % 60 !== 0) {
                    return qsTr("Goes after %1 seconds").arg(seconds);
                }
                return seconds === 60 ? qsTr("Goes after 1 minute") : qsTr("Goes after %1 minutes").arg(seconds / 60);
            }

            Kirigami.FormData.label: qsTr("Paused media:")
            enabled: showMediaBox.checked
            model: delays.map(seconds => label(seconds))
            currentIndex: Math.max(0, delays.indexOf(page.cfg_pauseHideDelay))
            onActivated: index => page.cfg_pauseHideDelay = delays[index]

            Component.onCompleted: noteDelay()

            Connections {
                target: page
                function onCfg_pauseHideDelayChanged(): void {
                    pauseBox.noteDelay();
                }
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: qsTr("Calendar and mail")
        }

        QQC2.CheckBox {
            id: calendarEventsBox
            Kirigami.FormData.label: qsTr("Calendar:")
            text: qsTr("Show the next event before it starts")
        }

        RowLayout {
            Kirigami.FormData.label: qsTr("Show it:")
            enabled: calendarEventsBox.checked
            QQC2.SpinBox {
                id: calendarLeadBox
                from: 1
                to: 60
                editable: true
            }
            QQC2.Label {
                text: qsTr("minutes before")
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            color: page.pimEventsInstalled ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.neutralTextColor
            text: page.pimEventsInstalled
                ? qsTr("Events come from the calendars of KDE's PIM apps: add your Google or other account in Merkuro Calendar or KOrganizer, then tick the calendars on the Calendars page here. The wisp never signs in to Google itself.")
                : qsTr("Needs Plasma's calendar add-on for KDE's PIM apps (the kdepim-addons package) and an account in Merkuro Calendar or KOrganizer.")
        }

        QQC2.CheckBox {
            id: mailNoticesBox
            Kirigami.FormData.label: qsTr("Mail:")
            enabled: notificationSummaryBox.checked
            text: qsTr("Show new mail with its sender and subject")
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            text: qsTr("Works with the new-mail notifications of KMail, Thunderbird and other mail apps, and of Gmail open in a browser tab with its notifications on.")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            visible: page.kmailClickLimited
            type: Kirigami.MessageType.Warning
            text: qsTr("For a click on a KMail notice to open that mail, turn on both \"Show Action Buttons\" and \"Keep Persistent Notification\" in KMail: Settings → Configure KMail → Accounts → Receiving → Other Actions…. Until then a click only brings KMail forward.")
            actions: [
                Kirigami.Action {
                    text: qsTr("Check Again")
                    icon.name: "view-refresh"
                    onTriggered: page.mailNotifier = Private.MailNotifierSettings.read()
                }
            ]
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.largeSpacing
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.disabledTextColor
            text: qsTr("Changes show on the wisp as soon as you press Apply. Right-click the wisp to open these settings again.")
        }
    }
}
