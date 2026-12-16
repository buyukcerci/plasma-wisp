/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.notificationmanager as NotificationManager

import "format.js" as Format

/*
 * Tells the wisp when a notification arrives, for a short glow and a short
 * summary in the capsule. Plasma still shows the notification itself.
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

    // A notification popped up. notice holds what the wisp shows of it:
    // appName, iconName (the notification's own icon, else its app's),
    // desktopEntry, summary and body, the last two as plain text on one
    // line; and kind: "mail" for new mail (with sender, subject and count,
    // see Format.classified()), "event" for a calendar reminder, else "".
    signal arrived(var notice)

    // Notifications older than this when they show up in the model are not
    // new: they were already there when the model was made.
    readonly property int freshness: 10000

    readonly property bool inhibited: NotificationManager.Server.inhibited

    // The last notifications announced, so that one that leaves the popups'
    // filter and comes back (Do Not Disturb turned on and off again) is not
    // announced twice.
    property var announced: []

    function firstTime(id: var): bool {
        if (id === undefined || id === null) {
            return true;
        }
        if (announced.includes(id)) {
            return false;
        }
        announced = announced.concat([id]).slice(-50);
        return true;
    }

    // What the wisp shows of the notification at index in model.
    function notice(model: var, index: var): var {
        const value = role => model.data(index, role);
        const rawBody = String(value(NotificationManager.Notifications.BodyRole) || "");
        return Format.classified({
            id: value(NotificationManager.Notifications.IdRole),
            hasDefaultAction: Boolean(value(NotificationManager.Notifications.HasDefaultActionRole)),
            actions: Array.from(value(NotificationManager.Notifications.ActionNamesRole) || []).map(String),
            appName: String(value(NotificationManager.Notifications.ApplicationNameRole) || ""),
            iconName: String(value(NotificationManager.Notifications.IconNameRole)
                             || value(NotificationManager.Notifications.ApplicationIconNameRole) || ""),
            desktopEntry: String(value(NotificationManager.Notifications.DesktopEntryRole) || ""),
            notifyRcName: String(value(NotificationManager.Notifications.NotifyRcNameRole) || ""),
            category: String(value(NotificationManager.Notifications.CategoryRole) || ""),
            summary: Format.plain(value(NotificationManager.Notifications.SummaryRole)),
            body: Format.plain(rawBody),
            lines: Format.lines(rawBody),
        });
    }

    // Does what clicking the notification's popup does, for a notification
    // that is still up: KDE's mail notifier's "Show mail" button (its first
    // one, there when "Show Action Buttons" is on in KMail), else the
    // notification's default action, which opens the mail, event or browser
    // tab it is about. False if there is none, or it is gone.
    function activate(notice: var): bool {
        const popups = model.objectAt(0);
        if (!popups || notice?.id === undefined || notice?.id === null) {
            return false;
        }
        for (let row = 0; row < popups.rowCount(); ++row) {
            const index = popups.index(row, 0);
            if (popups.data(index, NotificationManager.Notifications.IdRole) !== notice.id) {
                continue;
            }
            const mailNotifier = /newmailnotifier/i.test(notice.notifyRcName + " " + notice.desktopEntry);
            if (mailNotifier && notice.actions.length > 0) {
                popups.invokeAction(index, notice.actions[0], NotificationManager.Notifications.Close);
                return true;
            }
            if (notice.hasDefaultAction) {
                popups.invokeDefaultAction(index, NotificationManager.Notifications.Close);
                return true;
            }
            return false;
        }
        return false;
    }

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

            // Several at once: the newest one.
            onRowsInserted: (parent, first, last) => {
                let newest = null;
                let newestTime = 0;
                for (let row = first; row <= last; ++row) {
                    const index = popups.index(row, 0);
                    const created = popups.data(index, NotificationManager.Notifications.CreatedRole);
                    const time = created ? new Date(created).getTime() : 0;
                    if (Date.now() - time < pulse.freshness && (newest === null || time >= newestTime)) {
                        newest = index;
                        newestTime = time;
                    }
                }
                if (newest !== null && pulse.firstTime(popups.data(newest, NotificationManager.Notifications.IdRole))) {
                    pulse.arrived(pulse.notice(popups, newest));
                }
            }
        }
    }
}
