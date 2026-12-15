/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.notificationmanager as NotificationManager

/*
 * Tells the wisp when a notification arrives, for a short glow. Plasma shows
 * the notification itself; the wisp only glows.
 *
 * It glows for exactly the notifications that get a popup: it uses the same
 * filter as the Notifications widget's popups, so Do Not Disturb, blocked
 * apps and low-priority settings are respected.
 *
 * Like JobSource, it waits until the Notifications widget has started
 * Plasma's notification server.
 */
QtObject {
    id: pulse

    // Off: notifications are not watched.
    property bool enabled: true

    // A notification popped up.
    signal arrived()

    // Notifications older than this when they show up in the model are not
    // new: they were already there when the model was made.
    readonly property int freshness: 10000

    readonly property bool inhibited: NotificationManager.Server.inhibited

    property NotificationManager.Settings settings: NotificationManager.Settings {}

    property Instantiator model: Instantiator {
        active: pulse.enabled && NotificationManager.Server.valid
        delegate: NotificationManager.Notifications {
            id: popups

            showJobs: false
            showExpired: false
            showDismissed: false
            showAddedDuringInhibition: false
            blacklistedDesktopEntries: pulse.settings.popupBlacklistedApplications
            blacklistedNotifyRcNames: pulse.settings.popupBlacklistedServices
            whitelistedDesktopEntries: pulse.inhibited ? pulse.settings.doNotDisturbPopupWhitelistedApplications : []
            whitelistedNotifyRcNames: pulse.inhibited ? pulse.settings.doNotDisturbPopupWhitelistedServices : []
            groupMode: NotificationManager.Notifications.GroupDisabled
            urgencies: {
                let urgencies = 0;
                if (!pulse.inhibited || pulse.settings.criticalPopupsInDoNotDisturbMode) {
                    urgencies |= NotificationManager.Notifications.CriticalUrgency;
                }
                if (!pulse.inhibited) {
                    urgencies |= NotificationManager.Notifications.NormalUrgency;
                    if (pulse.settings.lowPriorityPopups) {
                        urgencies |= NotificationManager.Notifications.LowUrgency;
                    }
                }
                return urgencies;
            }

            onRowsInserted: (parent, first, last) => {
                for (let row = first; row <= last; ++row) {
                    const created = popups.data(popups.index(row, 0), NotificationManager.Notifications.CreatedRole);
                    const time = created ? new Date(created).getTime() : 0;
                    if (Date.now() - time < pulse.freshness) {
                        pulse.arrived();
                        return;
                    }
                }
            }
        }
    }
}
