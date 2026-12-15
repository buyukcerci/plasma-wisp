// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's Calendar: its daysModel gives CalendarTest's events
// for a day, as the plugin's EventDataDecorator values, and tells when they
// change.
import QtQuick
QtObject {
    property int days: 7
    property int weeks: 6
    property int firstDayOfWeek: 1
    property date today: new Date()

    property QtObject daysModel: QtObject {
        id: model
        property QtObject manager: null
        signal agendaUpdated(date updatedDate)

        function setPluginsManager(m) {
            manager = m;
            agendaUpdated(new Date());
        }

        function eventsForDate(day) {
            if (!manager) {
                return [];
            }
            const from = new Date(day.getFullYear(), day.getMonth(), day.getDate()).getTime();
            const to = from + 24 * 3600 * 1000;
            return CalendarTest.events.filter(e => e.start < to && Math.max(e.end, e.start + 1) > from).map(e => ({
                title: e.title,
                description: e.description || "",
                startDateTime: new Date(e.start),
                endDateTime: new Date(e.end),
                isAllDay: Boolean(e.allDay),
                isMinor: false,
                eventColor: e.color || "",
                eventType: "Event",
            }));
        }
    }

    property Connections changes: Connections {
        target: CalendarTest
        function onEventsChanged() {
            model.agendaUpdated(new Date());
        }
    }
}
