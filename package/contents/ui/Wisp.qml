/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

import "events.js" as Events
import "format.js" as Format

/*
 * The wisp itself (see docs/mockup).
 *
 * - Idle: a thin, softly glowing line of light, flat at the screen edge, that
 *   widens a little on hover.
 * - Music: the line grows into a capsule of glass lit by the line itself,
 *   which stays as a bright seam along the capsule's edge by the screen
 *   edge; it shows the title and play/pause. Hovering it expands the
 *   capsule with the cover, artist, progress and previous/next. Clicking the capsule asks to show the
 *   player (activated()).
 * - Jobs (file copies, downloads): the capsule shows the newest one, and a
 *   trail of light runs along its edge as far as the work has got. With
 *   music playing too, the music stays and a chip shows the job. Hovering
 *   shows the job's details, or a list when more than one thing runs.
 *   Clicking a job opens where its files go or raises its app.
 * - Calendar: a few minutes before an event, the capsule shows its title and
 *   how long until it starts, with a Join button when it has a video
 *   meeting link; hovering shows its time, the next event and a button that
 *   hides it. With music playing, the music stays and a chip counts down
 *   instead; hovering lists the event, with its buttons, above the music.
 * - Notifications: a short glow around the wisp and a shimmer across it
 *   (pulse()), then back to what it showed. With showNotice(), the capsule
 *   also shows the notification's icon, title and the start of its text for
 *   a few seconds (noticeDuration), over whatever it showed before: the
 *   music and jobs carry on underneath and come back after it. Hovering
 *   keeps it up; clicking it asks to raise its app (noticeActivated()). A
 *   notification that arrives while the capsule is open under the pointer
 *   only glows, so it does not snatch the controls away.
 *
 * At rest nothing animates. The glows are static effects that only render
 * again while the shape changes; the only things that move for long are the
 * small bar meter while music plays and the trail when a job's progress
 * changes.
 *
 * The wisp's size is the size it is heading for, not the animated one, so the
 * window and its input region follow the target shape right away. The
 * animated shape stays put on the side the wisp is aligned to (its center,
 * or its left or right end) and on the side of the screen edge it hangs
 * from, so it grows away from that edge.
 *
 * The glass, the text and the shades of the light follow the mode (dark, or
 * light; see WispTone.qml).
 *
 * Right-clicking it asks for the settings (configureRequested()).
 *
 * Tucked (a window lies under it, such as a browser's tabs): it stays the
 * line, even with music or jobs, and the line takes no clicks, so they reach
 * the window. A notification's summary still shows for its few seconds.
 *
 * The line itself tells what goes on or was missed (lineMark, LineStates): how
 * far a job has come, how soon a meeting starts, that music is paused, how a
 * job ended, and how many notifications came, the last two until someone
 * looks.
 */
Item {
    id: wisp

    property color accentColor: "#3daee9"
    // Light or dark mode: dark glass and a tempered line for dark panels and
    // wallpapers, frosted light glass and a deeper line for light ones.
    property bool dark: true

    // The colors of the current mode (see WispTone.qml).
    readonly property WispTone tone: WispTone {
        dark: wisp.dark
        accent: wisp.accentColor
    }

    // Where the wisp is placed: horizontally, Qt.AlignHCenter, Qt.AlignLeft
    // or Qt.AlignRight; growUp when it hangs from the bottom of the screen.
    property int alignment: Qt.AlignHCenter
    property bool growUp: false
    // The distance from the wisp to the screen edge it hangs from, and
    // whether the input area reaches to the edge, so the wisp is easy to hit
    // with the pointer pushed against the edge.
    property real edgeGap: y
    property bool reachesEdge: true
    // Out of the way of a window under it: the line only, taking no clicks.
    property bool tucked: false

    // One pixel on screen, in the wisp's own units.
    property real linePixel: 1
    // The idle line's length and thickness. Hovering widens it a little.
    property real lineLength: 160
    readonly property real hoveredLineLength: Math.round(lineLength * 1.375)
    property real lineThickness: 2
    // Show nothing while idle: no line, until something happens.
    property bool idleLineHidden: false
    // How strong the glows are: 0 (off) to 1.5; 1 is the usual.
    property real glow: 1

    // What is playing, filled in from MPRIS by WispController.
    property bool mediaActive: false
    property bool mediaPlaying: false
    property bool mediaPaused: false
    property string mediaTitle
    property string mediaArtist
    property string mediaPlayerName
    property url mediaArtUrl
    property real mediaLength: 0 // microseconds
    property real mediaPosition: 0 // microseconds
    property bool mediaCanPlayPause: false
    property bool mediaCanPrevious: false
    property bool mediaCanNext: false

    // Jobs in progress (ActivityItems), newest first.
    property var activities: []

    // The calendar event coming up (CalendarSource.event), or null; the one
    // after it, or null; and the time its countdown counts from.
    property var calendarEvent: null
    property var calendarNext: null
    property real calendarNow: Date.now()
    // How long before it starts an event comes up, in minutes.
    property int calendarLead: 10

    // What nobody has looked at yet: how many notifications, and how the last
    // job ended ("done", "failed" or "") and how far it got, in percent, or
    // -1 when unknown.
    property int missed: 0
    property string endedJob: ""
    property real endedJobPercent: -1

    // The notification summary showing, from NotificationPulse, or null; and
    // for how long one shows, in milliseconds.
    property var notice: null
    property int noticeDuration: 5000

    signal playPauseRequested()
    signal previousRequested()
    signal nextRequested()
    // The capsule body was clicked.
    signal activated()
    // The wisp was right-clicked.
    signal configureRequested()
    // The notification summary was clicked.
    signal noticeActivated(var notice)
    // The event's Join button (or the capsule showing it) was clicked; its
    // close button was clicked.
    signal joinRequested(string link)
    signal eventDismissed()

    readonly property bool jobsActive: activities.length > 0
    readonly property bool eventActive: calendarEvent !== null
    readonly property string eventLink: calendarEvent?.link ?? ""
    readonly property bool active: mediaActive || jobsActive || eventActive
    readonly property bool noticeShown: notice !== null
    // Whether the capsule shows (and not the line).
    readonly property bool capsuleShown: (active && !tucked) || noticeShown
    // The newest job.
    readonly property var job: jobsActive ? activities[0] : null

    // Whether the idle line shows, and whether the wisp takes the pointer at
    // all: a hidden line takes no clicks, so they go to the windows below.
    // A notification still shows the line for the length of its glow, music
    // or jobs while tucked, and whatever waits to be looked at until it has
    // been. Tucked, the line takes no clicks.
    readonly property bool waiting: missed > 0 || endedJob.length > 0
    readonly property bool lineShown: !idleLineHidden || pulseAnimation.running || (tucked && active) || waiting
    readonly property bool takesInput: capsuleShown || (!tucked && (!idleLineHidden || waiting))

    // What the line tells besides that the wisp is there (see LineStates), or
    // "". Of several, the one that is still going on or went wrong comes
    // first; the dots for notifications can sit beside any of them.
    readonly property string lineMark: {
        if (activities.some(item => !item.ended)) {
            return "progress";
        }
        if (endedJob === "failed") {
            return "failed";
        }
        if (eventActive) {
            return "meeting";
        }
        if (endedJob === "done") {
            return "done";
        }
        return mediaActive && mediaPaused ? "paused" : "";
    }
    // How much of the line that takes, 0 to 1, or below 0 when unknown. The
    // time to a meeting goes by whole minutes, and never quite to nothing.
    readonly property real lineShare: {
        switch (lineMark) {
        case "progress":
            return progress;
        case "failed":
            return endedJobPercent < 0 ? -1 : endedJobPercent / 100;
        case "meeting":
            return Math.max(0.1, Math.min(1, Events.minutesUntil(calendarEvent, calendarNow) / Math.max(1, calendarLead)));
        }
        return -1;
    }

    readonly property bool hovered: hoverHandler.hovered
    readonly property bool expanded: hovered && active && !noticeShown && !tucked

    // What the capsule shows: "line", "media", "event", "job" or "both"
    // (music with a chip: the coming event's countdown, else the job);
    // expanded: "media", "event", "job", or "list" for more than one thing.
    // The event comes before jobs, whose trail still runs along the edge.
    readonly property string collapsedMode: {
        if (!active || tucked) {
            return "line";
        }
        if (mediaActive) {
            return jobsActive || eventActive ? "both" : "media";
        }
        return eventActive ? "event" : "job";
    }
    readonly property string expandedMode: {
        if ((mediaActive ? 1 : 0) + (eventActive ? 1 : 0) + activities.length > 1) {
            return "list";
        }
        return eventActive ? "event" : jobsActive ? "job" : "media";
    }

    // How far all running jobs are together, 0 to 1 (an average, as in
    // Plasma's notifications), or -1 when none tells.
    readonly property real progress: {
        const running = activities.filter(item => !item.ended && item.percent >= 0);
        if (running.length > 0) {
            return running.reduce((sum, item) => sum + item.percent, 0) / running.length / 100;
        }
        if (activities.length > 0 && activities.every(item => item.ended)) {
            return activities.some(item => item.status === "done") ? 1 : -1;
        }
        return -1;
    }
    readonly property bool allPaused: jobsActive && activities.every(item => item.paused || item.ended)

    // Glows once (a notification arrived).
    function pulse(): void {
        pulseAnimation.restart();
    }

    // Shows a notification's summary for noticeDuration, in place of the
    // one showing, if any. Not while the open capsule is under the pointer.
    // Whether it does.
    function showNotice(newNotice: var): bool {
        if (expanded) {
            return false;
        }
        notice = newNotice;
        if (!hovered) {
            noticeTimer.interval = noticeDuration;
            noticeTimer.restart();
        } else {
            noticeTimer.stop();
        }
        return true;
    }

    function hideNotice(): void {
        noticeTimer.stop();
        notice = null;
    }

    // Hovering the summary keeps it up; it goes a little after the pointer
    // leaves.
    onHoveredChanged: {
        if (!noticeShown) {
            return;
        }
        if (hovered) {
            noticeTimer.stop();
        } else {
            noticeTimer.interval = Math.min(noticeDuration, 2000);
            noticeTimer.restart();
        }
    }

    Timer {
        id: noticeTimer
        onTriggered: wisp.hideNotice()
    }

    // The loaded cover art, for picking an accent color from it, and its
    // Image.status.
    readonly property Item coverItem: coverProbe
    readonly property int coverStatus: coverProbe.status

    // The area that takes pointer input, in the parent's coordinates: from
    // the screen edge (see reachesEdge) to a little past the shape, so the
    // thin line is easy to hit.
    readonly property rect hitRect: {
        if (!takesInput) {
            return Qt.rect(x, y, 0, 0);
        }
        const toEdge = reachesEdge ? edgeGap : Math.min(edgeGap, 10);
        if (growUp) {
            return Qt.rect(x - 8, y - 10, width + 16, height + 10 + toEdge);
        }
        return Qt.rect(x - 8, y - toEdge, width + 16, toEdge + height + 10);
    }

    width: {
        if (noticeShown) {
            return 380;
        }
        if (!active || tucked) {
            return hovered ? hoveredLineLength : lineLength;
        }
        if (!expanded) {
            return collapsedMode === "both" ? 340 : 300;
        }
        return expandedMode === "list" ? 420 : 400;
    }
    height: {
        if (noticeShown) {
            return 52;
        }
        if (!active || tucked) {
            return lineThickness;
        }
        if (!expanded) {
            return 40;
        }
        switch (expandedMode) {
        case "media":
            return 124;
        case "job":
            return 112;
        case "event":
            return 108;
        }
        return activityList.rowsHeight(activityList.rowCount, activityList.more);
    }

    // The animated outline everything else follows: the line, the capsule
    // and the expanded capsule are all this one shape.
    Item {
        id: shape

        readonly property real radius: Math.min(height / 2, 26)

        anchors.top: wisp.growUp ? undefined : parent.top
        anchors.bottom: wisp.growUp ? parent.bottom : undefined
        anchors.left: wisp.alignment === Qt.AlignLeft ? parent.left : undefined
        anchors.right: wisp.alignment === Qt.AlignRight ? parent.right : undefined
        anchors.horizontalCenter: wisp.alignment === Qt.AlignLeft || wisp.alignment === Qt.AlignRight
            ? undefined : parent.horizontalCenter
        width: wisp.width
        height: wisp.height

        Behavior on width {
            NumberAnimation {
                duration: 550
                // A slight overshoot, as in the mockup.
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 1.25, 0.36, 1, 1, 1]
            }
        }
        Behavior on height {
            SequentialAnimation {
                PauseAnimation { duration: 60 }
                NumberAnimation {
                    duration: 420
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.22, 1.15, 0.36, 1, 1, 1]
                }
            }
        }
    }

    // 0 while the wisp is the line, 1 while it is a capsule, eased in
    // between: the line does not fade away, it narrows into the capsule's
    // seam (see below). Internal; it moves only while the wisp changes.
    property real morph: capsuleShown ? 1 : 0
    Behavior on morph {
        NumberAnimation {
            duration: 480
            easing.type: Easing.OutCubic
        }
    }

    // Where the light comes from: the side of the shape that faces the screen
    // edge the wisp hangs from (0 = top, 1 = bottom), for the vertical
    // gradients of the capsule.
    readonly property real lightSide: growUp ? 1 : 0

    // A wide, soft halo of the accent color behind the wisp. Behind the line
    // it fades out at both ends; behind the capsule it stays brightest in the
    // middle, under the seam, and glows faintly all round, so the capsule
    // floats in the same light as the line. Behind a bar (LineStates) it is
    // faint, so the bar stays crisp.
    Rectangle {
        id: backlight

        readonly property bool behindMark: !wisp.capsuleShown && wisp.lineMark.length > 0
        readonly property color light: behindMark ? lineStates.barTone.glow : wisp.tone.glow

        anchors.centerIn: shape
        width: shape.width + 10 * wisp.morph
        height: shape.height + 8 + 4 * wisp.morph
        radius: height / 2
        opacity: {
            if (wisp.capsuleShown) {
                return Math.min(1, wisp.tone.capsuleHalo * wisp.glow);
            }
            if (behindMark) {
                return Math.min(1, (wisp.lineMark === "paused" ? 0.12 : 0.14) * wisp.glow);
            }
            return wisp.lineShown ? Math.min(1, (wisp.hovered ? wisp.tone.haloHover : wisp.tone.halo) * wisp.glow) : 0;
        }
        visible: opacity > 0

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(backlight.light, 0.3 * wisp.morph) }
            GradientStop { position: 0.3; color: backlight.light }
            GradientStop { position: 0.7; color: backlight.light }
            GradientStop { position: 1.0; color: Qt.alpha(backlight.light, 0.3 * wisp.morph) }
        }

        layer.enabled: true
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            blurEnabled: true
            blur: 1.0
            blurMax: 32
        }

        Behavior on opacity {
            NumberAnimation { duration: 300 }
        }
    }

    // The capsule: glass lit from the seam (dark or frosted light glass, by
    // the mode). Its rim is brightest by the
    // seam and fades toward the far side, the body holds a tint of the light
    // near the seam, and its glow spreads evenly round it, with no drop
    // shadow, so it floats like the line instead of sitting like a card.
    Rectangle {
        id: rim

        anchors.fill: shape
        radius: shape.radius
        opacity: wisp.capsuleShown ? 1 : 0
        visible: opacity > 0

        gradient: Gradient {
            GradientStop { position: wisp.lightSide; color: wisp.tone.rimNear }
            GradientStop { position: 0.5; color: wisp.tone.rimMiddle }
            GradientStop { position: 1 - wisp.lightSide; color: wisp.tone.rimFar }
        }

        Rectangle {
            id: glassBody

            readonly property color glass: wisp.tone.glass

            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, rim.radius - 1)

            gradient: Gradient {
                GradientStop { position: wisp.lightSide; color: Qt.tint(glassBody.glass, Qt.alpha(wisp.accentColor, wisp.tone.glassTint)) }
                GradientStop { position: 0.6; color: glassBody.glass }
                GradientStop { position: 1 - wisp.lightSide; color: glassBody.glass }
            }
        }

        layer.enabled: wisp.glow > 0
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: wisp.tone.glow
            shadowBlur: 1.0
            shadowOpacity: Math.min(1, wisp.tone.capsuleGlow * wisp.glow)
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            blurMax: 32
        }

        Behavior on opacity {
            NumberAnimation { duration: 350 }
        }
    }

    // The line of light: accent at the sides, a hot pale core in the middle,
    // with a tight glow of its own (its shades and brightness by the mode). Idle, it is the whole wisp. When the wisp turns
    // into a capsule it stays, narrowing and thinning into the bright seam on
    // the capsule's edge by the screen edge, so the capsule reads as the line
    // grown, and widens back into the line when the capsule goes. While the
    // line tells something else (LineStates), that shows in its place.
    Rectangle {
        id: line

        readonly property real seamThickness: 2

        // Placed by x and y, not anchors: switching between top and bottom
        // anchors sets both for a moment, which would pin the height.
        x: shape.x + (shape.width - width) / 2
        y: wisp.growUp ? shape.y + shape.height - height : shape.y
        width: shape.width * (1 - 0.4 * wisp.morph)
        height: Math.min(shape.height, wisp.lineThickness * (1 - wisp.morph) + seamThickness * wisp.morph)
        radius: height / 2
        opacity: {
            if (wisp.capsuleShown) {
                // Dimmer while a job's trail runs along the same edge.
                return wisp.jobsActive && !wisp.noticeShown ? 0.5 : 1;
            }
            return wisp.lineShown && wisp.lineMark.length === 0 ? (wisp.hovered ? wisp.tone.lineHoverOpacity : wisp.tone.lineOpacity) : 0;
        }
        visible: opacity > 0

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(wisp.tone.lineEnd, 0) }
            GradientStop { position: 0.28; color: wisp.tone.lineEnd }
            GradientStop { position: 0.5; color: wisp.tone.lineCore }
            GradientStop { position: 0.72; color: wisp.tone.lineEnd }
            GradientStop { position: 1.0; color: Qt.alpha(wisp.tone.lineEnd, 0) }
        }

        layer.enabled: wisp.glow > 0
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: wisp.tone.glow
            shadowBlur: 0.6
            shadowOpacity: Math.min(1, wisp.tone.lineGlow * wisp.glow)
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            blurMax: 16
        }

        Behavior on opacity {
            NumberAnimation { duration: 300 }
        }
    }

    // What the line tells, where the line is.
    LineStates {
        id: lineStates

        x: shape.x
        y: line.y
        width: shape.width
        height: line.height
        tone: wisp.tone
        mark: wisp.lineMark
        share: wisp.lineShare
        halted: wisp.allPaused
        unread: wisp.missed
        glow: wisp.glow
        pixel: wisp.linePixel
        growUp: wisp.growUp
        dotsLeft: wisp.alignment === Qt.AlignRight
        opacity: wisp.capsuleShown || !wisp.lineShown ? 0 : 1
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: 300 }
        }
    }

    // The glow when a notification arrives: a ring that breathes twice
    // around the shape (docs/mockup).
    Rectangle {
        id: halo

        anchors.centerIn: shape
        width: shape.width + 10
        height: shape.height + 10
        radius: shape.radius + 5
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(wisp.tone.glow, 0.6)
        opacity: 0
        visible: opacity > 0

        layer.enabled: visible && wisp.glow > 0
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: wisp.tone.glow
            shadowBlur: 1.0
            shadowOpacity: Math.min(1, 0.9 * wisp.glow)
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            blurMax: 26
        }
    }

    // The trail of light along the edge, for jobs.
    ProgressTrail {
        anchors.fill: shape
        radius: shape.radius
        tone: wisp.tone
        progress: wisp.progress
        paused: wisp.allPaused
        glow: wisp.glow
        opacity: wisp.jobsActive && !wisp.noticeShown && !wisp.tucked ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: 350 }
        }
    }

    // A click on the capsule body (outside its buttons): the notification
    // when its summary shows; the event (joins its meeting, if it has a
    // link) when the capsule shows it; else the music, unless the capsule
    // shows a job alone.
    MouseArea {
        anchors.fill: shape
        enabled: wisp.capsuleShown
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (wisp.noticeShown) {
                const clicked = wisp.notice;
                wisp.hideNotice();
                wisp.noticeActivated(clicked);
                return;
            }
            // The list takes a moment to show (ContentLayer). Until then the
            // click is on what the collapsed capsule showed.
            const opened = wisp.expanded && (wisp.expandedMode !== "list" || activityList.visible);
            const mode = opened ? wisp.expandedMode : wisp.collapsedMode;
            if (mode === "event") {
                if (wisp.eventLink.length > 0) {
                    wisp.joinRequested(wisp.eventLink);
                }
                return;
            }
            if (mode === "job" && wisp.job) {
                wisp.job.activateRequested();
            } else if (wisp.mediaActive) {
                wisp.activated();
            }
        }
    }

    Item {
        anchors.fill: shape
        clip: true

        MediaCompact {
            anchors.fill: parent
            shown: !wisp.noticeShown && !wisp.expanded && (wisp.collapsedMode === "media" || wisp.collapsedMode === "both")
            tone: wisp.tone
            artUrl: wisp.mediaArtUrl
            title: wisp.mediaTitle
            playing: wisp.mediaPlaying
            canPlayPause: wisp.mediaCanPlayPause
            jobIcon: wisp.eventActive ? "calendar" : wisp.job?.status === "done" ? "check" : (wisp.job?.iconName ?? "folder")
            jobText: {
                if (wisp.eventActive) {
                    return Events.countdown(wisp.calendarEvent, wisp.calendarNow, true);
                }
                return (wisp.job?.percent ?? -1) >= 0 ? Format.percent(wisp.job.percent) : "";
            }
            onPlayPauseRequested: wisp.playPauseRequested()
        }

        EventCompact {
            anchors.fill: parent
            shown: !wisp.noticeShown && !wisp.expanded && wisp.collapsedMode === "event"
            tone: wisp.tone
            event: wisp.calendarEvent
            now: wisp.calendarNow
            onJoinRequested: wisp.joinRequested(wisp.eventLink)
        }

        EventExpanded {
            anchors.fill: parent
            shown: wisp.expanded && wisp.expandedMode === "event"
            tone: wisp.tone
            event: wisp.calendarEvent
            nextEvent: wisp.calendarNext
            now: wisp.calendarNow
            onJoinRequested: wisp.joinRequested(wisp.eventLink)
            onDismissRequested: wisp.eventDismissed()
        }

        JobCompact {
            anchors.fill: parent
            shown: !wisp.noticeShown && !wisp.expanded && wisp.collapsedMode === "job"
            tone: wisp.tone
            item: wisp.job
            others: wisp.activities.length - 1
        }

        JobExpanded {
            anchors.fill: parent
            shown: wisp.expanded && wisp.expandedMode === "job"
            tone: wisp.tone
            item: wisp.job
        }

        ActivityList {
            id: activityList

            anchors.fill: parent
            shown: wisp.expanded && wisp.expandedMode === "list"
            tone: wisp.tone
            event: wisp.calendarEvent
            now: wisp.calendarNow
            onJoinRequested: wisp.joinRequested(wisp.eventLink)
            onDismissRequested: wisp.eventDismissed()
            items: wisp.activities
            mediaShown: wisp.mediaActive
            mediaArtUrl: wisp.mediaArtUrl
            mediaTitle: wisp.mediaTitle
            mediaArtist: wisp.mediaArtist
            mediaPlayerName: wisp.mediaPlayerName
            mediaPlaying: wisp.mediaPlaying
            mediaCanPlayPause: wisp.mediaCanPlayPause
            onMediaActivated: wisp.activated()
            onPlayPauseRequested: wisp.playPauseRequested()
        }

        MediaExpanded {
            anchors.fill: parent
            shown: wisp.expanded && wisp.expandedMode === "media"
            tone: wisp.tone
            artUrl: wisp.mediaArtUrl
            title: wisp.mediaTitle
            artist: wisp.mediaArtist
            playerName: wisp.mediaPlayerName
            playing: wisp.mediaPlaying
            length: wisp.mediaLength
            position: wisp.mediaPosition
            canPlayPause: wisp.mediaCanPlayPause
            canPrevious: wisp.mediaCanPrevious
            canNext: wisp.mediaCanNext
            onPlayPauseRequested: wisp.playPauseRequested()
            onPreviousRequested: wisp.previousRequested()
            onNextRequested: wisp.nextRequested()
        }

        NotificationCompact {
            anchors.fill: parent
            shown: wisp.noticeShown
            tone: wisp.tone
            notice: wisp.notice
        }
    }

    // The shimmer that crosses the shape when a notification arrives.
    Item {
        anchors.fill: shape
        clip: true
        visible: pulseAnimation.running

        Rectangle {
            id: shimmer

            width: Math.max(24, parent.width * 0.4)
            height: parent.height
            readonly property color light: wisp.capsuleShown ? wisp.tone.shimmerGlass : wisp.tone.shimmerLine

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.alpha(shimmer.light, 0) }
                GradientStop { position: 0.5; color: shimmer.light }
                GradientStop { position: 1.0; color: Qt.alpha(shimmer.light, 0) }
            }
        }
    }

    ParallelAnimation {
        id: pulseAnimation

        SequentialAnimation {
            loops: 2
            ParallelAnimation {
                NumberAnimation { target: halo; property: "opacity"; from: 0; to: 1; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { target: halo; property: "scale"; from: 1; to: 1.05; duration: 600; easing.type: Easing.InOutSine }
            }
            ParallelAnimation {
                NumberAnimation { target: halo; property: "opacity"; to: 0; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { target: halo; property: "scale"; to: 1; duration: 600; easing.type: Easing.InOutSine }
            }
        }
        SequentialAnimation {
            NumberAnimation {
                target: shimmer
                property: "x"
                from: -shimmer.width * 1.2
                to: shape.width + shimmer.width * 0.2
                duration: 1100
                easing.type: Easing.OutCubic
            }
        }
    }

    // The cover, loaded once more off screen, for picking the accent color.
    Image {
        id: coverProbe
        width: 64
        height: 64
        source: wisp.mediaArtUrl
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    // Hover is tracked on the whole input area, not just the shape. It sits
    // on top but takes no clicks, so they reach the capsule and its buttons.
    Item {
        x: wisp.hitRect.x - wisp.x
        y: wisp.hitRect.y - wisp.y
        width: wisp.hitRect.width
        height: wisp.hitRect.height

        HoverHandler {
            id: hoverHandler
        }

        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: wisp.configureRequested()
        }
    }
}
