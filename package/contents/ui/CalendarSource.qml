/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.workspace.calendar as PlasmaCalendar

import io.github.buyukcerci.plasmawisp.private as Private

import "events.js" as Events

/*
 * The next calendar event, a few minutes before it starts.
 *
 * The events come from Plasma's own calendar plugins, the ones the Digital
 * Clock's agenda shows: the "PIM Events" plugin (kdepim-addons) reads the
 * calendars of KDE's PIM storage (Akonadi), where Merkuro or KOrganizer keep
 * a Google, Nextcloud or other account. The wisp never signs in anywhere
 * itself and holds no passwords or tokens. Which calendars show is the
 * plugin's own setting, shared with the Digital Clock (Wisp's settings show
 * it as the Calendars page).
 *
 * Off (enabled false), the plugin is not loaded and nothing runs. On, a
 * single timer wakes when something can change: the countdown's minute, an
 * event coming into the lead time or leaving, or midnight; the plugin tells
 * when events change, and ClockWatch when the computer has slept or the time
 * was set.
 */
QtObject {
    id: source

    property bool enabled: false
    // How long before it starts an event shows, and how long after.
    property int leadMinutes: 10
    property int graceMinutes: 5

    // The event to show ({title, description, start, end, color, link,
    // service, key}, times in ms since the epoch), or null; the next one
    // after now, or null; and the time the countdown counts from.
    property var event: null
    property var nextEvent: null
    property real now: Date.now()

    // An event came into its lead time, or started: for a glow.
    signal arrived(var event)
    signal started(var event)

    readonly property int leadMs: Math.max(1, leadMinutes) * 60000
    readonly property int graceMs: Math.max(0, graceMinutes) * 60000

    // Events hidden with the capsule's close button (their keys).
    property var dismissed: []
    // Keys already announced with arrived() and started().
    property var announced: []

    function dismiss(): void {
        if (event) {
            dismissed = dismissed.concat([event.key]).slice(-20);
            refresh();
        }
    }

    // Today, as a local date at midnight.
    function day(offset: int): date {
        const today = new Date();
        return new Date(today.getFullYear(), today.getMonth(), today.getDate() + offset);
    }

    // The plugin passes to-dos on as events. What a thing is, it only tells
    // as the title of its section in the Digital Clock's agenda, translated.
    readonly property string todoType: i18ndc("plasmashellprivateplugin", "Agenda listview section title", "Todo")

    // The events of today and tomorrow, from the plugin.
    function collect(): var {
        const backend = loader.objectAt(0);
        if (!backend) {
            return [];
        }
        const model = backend.calendar.daysModel;
        const events = [];
        for (const offset of [0, 1]) {
            for (const data of model.eventsForDate(day(offset))) {
                if (data.eventType === todoType) {
                    continue;
                }
                events.push({
                    title: String(data.title || ""),
                    description: String(data.description || ""),
                    start: data.startDateTime ? new Date(data.startDateTime).getTime() : 0,
                    end: data.endDateTime ? new Date(data.endDateTime).getTime() : 0,
                    allDay: Boolean(data.isAllDay),
                    color: String(data.eventColor || ""),
                });
            }
        }
        return events;
    }

    function described(event: var): var {
        if (!event) {
            return null;
        }
        const link = Events.meetingLink(event.description + " " + event.title);
        return Object.assign({}, event, {
            key: Events.key(event),
            link: link,
            service: link.length > 0 ? Events.meetingService(link) : "",
        });
    }

    // Whether two events (or null) would show differently.
    function differs(a: var, b: var): bool {
        return ["key", "description", "end", "color"].some(name => a?.[name] !== b?.[name]);
    }

    function announce(signalKey: string): bool {
        if (announced.includes(signalKey)) {
            return false;
        }
        announced = announced.concat([signalKey]).slice(-40);
        return true;
    }

    function refresh(): void {
        if (!enabled) {
            event = null;
            nextEvent = null;
            wakeTimer.stop();
            return;
        }
        const backend = loader.objectAt(0);
        if (backend) {
            // The plugin loads the events of the month grid on display, and
            // that stays where it is when today moves on. Neither does
            // anything while the date is the same.
            const today = new Date();
            backend.calendar.today = today;
            backend.calendar.displayedDate = today;
        }
        now = Date.now();
        const picked = Events.pick(collect(), now, leadMs, graceMs, dismissed);
        const current = described(picked.current);
        if (differs(current, event)) {
            event = current;
        }
        const next = described(picked.next);
        if (differs(next, nextEvent)) {
            nextEvent = next;
        }
        if (current) {
            if (now < current.start && announce("lead " + current.key)) {
                arrived(current);
            } else if (now >= current.start && announce("start " + current.key)) {
                // Also marks the lead as done, for an event that was
                // already on when the wisp started.
                announce("lead " + current.key);
                started(current);
            }
        }

        // Wake at the next change, but at least every 15 minutes (and at
        // midnight).
        const midnight = day(1).getTime() - now + 1000;
        wakeTimer.interval = Math.min(Events.nextChange(picked, now, 15 * 60000), midnight);
        wakeTimer.restart();
    }

    onEnabledChanged: refresh()
    onLeadMinutesChanged: refresh()
    onGraceMinutesChanged: refresh()

    property Timer wakeTimer: Timer {
        repeat: false
        onTriggered: source.refresh()
    }

    // The timer stands still while the computer sleeps.
    property Private.ClockWatch clockWatch: Private.ClockWatch {
        enabled: source.enabled
        onJumped: source.refresh()
    }

    // The plugin, loaded only while this is on.
    property Instantiator loader: Instantiator {
        active: source.enabled
        delegate: QtObject {
            id: backend

            property PlasmaCalendar.EventPluginsManager manager: PlasmaCalendar.EventPluginsManager {
                enabledPlugins: ["pimevents"]
            }

            // A month grid around today, as the Digital Clock's calendar has:
            // the plugin loads the events of the 42 days it shows, which
            // always include tomorrow.
            property PlasmaCalendar.Calendar calendar: PlasmaCalendar.Calendar {
                days: 7
                weeks: 6
                firstDayOfWeek: Qt.locale().firstDayOfWeek
                today: new Date()

                Component.onCompleted: daysModel.setPluginsManager(backend.manager)
            }

            property Connections agenda: Connections {
                target: backend.calendar.daysModel

                // Events were loaded, changed or removed.
                function onAgendaUpdated(): void {
                    source.refresh();
                }
            }
        }
        onObjectAdded: source.refresh()
        onObjectRemoved: source.refresh()
    }
}
