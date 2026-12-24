// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's Calendar: its daysModel gives CalendarTest's events
// for a day, as the plugin's EventDataDecorator values, and tells when they
// change. Like Plasma's, it holds the events of the six weeks round the month
// on display only, and that stays when today moves on.
import QtQuick
QtObject {
    id: calendar

    property int days: 7
    property int weeks: 6
    property int firstDayOfWeek: 1
    property date today: new Date()
    property date displayedDate: CalendarTest.startedOn ?? new Date()

    // The first day of the six weeks.
    function gridStart() {
        const first = new Date(displayedDate.getFullYear(), displayedDate.getMonth(), 1);
        const before = (first.getDay() - firstDayOfWeek % 7 + 7) % 7;
        return new Date(first.getFullYear(), first.getMonth(), 1 - before);
    }
    onDisplayedDateChanged: Qt.callLater(() => daysModel.agendaUpdated(new Date()))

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
            const start = calendar.gridStart();
            const end = new Date(start.getFullYear(), start.getMonth(), start.getDate() + days * weeks);
            if (from < start.getTime() || from >= end.getTime()) {
                return [];
            }
            return CalendarTest.events.filter(e => e.start < to && Math.max(e.end, e.start + 1) > from).map(e => ({
                title: e.title,
                description: e.description || "",
                startDateTime: new Date(e.start),
                endDateTime: new Date(e.end),
                isAllDay: Boolean(e.allDay),
                isMinor: false,
                eventColor: e.color || "",
                eventType: e.type || "Events",
            }));
        }
    }

    property Connections changes: Connections {
        target: CalendarTest
        function onEventsChanged() {
            if (!CalendarTest.quiet) {
                model.agendaUpdated(new Date());
            }
        }
    }
}
