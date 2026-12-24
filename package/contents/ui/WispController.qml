/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.kirigami as Kirigami

import io.github.buyukcerci.plasmawisp.private as Private

import "events.js" as Events
import "format.js" as Format

/*
 * Connects the activity sources to the wisp's window: what the wisp shows,
 * what its buttons do, and its accent color. The sources are the music
 * (MediaSource), KDE jobs such as file copies (JobSource), the progress apps
 * report such as a browser's downloads (AppProgressSource), and new
 * notifications (NotificationPulse), which glow and show a short summary,
 * and the next calendar event (CalendarSource). New mail is a notification
 * too, shown with its sender and subject and counted.
 *
 * The accent is taken from the playing track's cover art, or is the system
 * accent when there is no music, no cover, or the cover is too grey to give
 * a color. The settings can pin it to the system accent or a color of
 * their own.
 *
 * The wisp is light or dark as the settings say: by default it follows the
 * Plasma color scheme (systemDark), so it matches the panel next to it.
 *
 * When a window lies under the wisp, such as a maximized browser with its
 * tabs along the top, the wisp by default steps aside: it tucks itself away
 * as a slim line at the screen edge that takes no clicks, and comes out for a
 * few seconds when something happens (a new track, play or pause, a job that
 * starts or ends, a notification, a calendar event that is due) or when its
 * keyboard shortcut is pressed (peek()). Hovering it then keeps it out. It
 * can instead make room, as a panel does, or stay over the windows as it did
 * before (underWindow).
 *
 * What came and went without anyone looking stays on the line until someone
 * does: a dot for each notification, and how the last job ended. Looking is
 * hovering it while it shows, or asking for it later, with the shortcut or by
 * hovering the line (look()). A notification that was read in Plasma itself
 * is not missed either.
 *
 * The settings (package/contents/config/main.xml) come in as the properties
 * below; the defaults are the same as the settings' own. Each change takes
 * effect right away.
 */
QtObject {
    id: controller

    property color systemAccent: "#3daee9"
    // Whether the Plasma color scheme is dark.
    property bool systemDark: true

    // Placement and size.
    property int position: WispWindow.TopCenter
    property int edgeOffset: 10 // pixels, the capsule's; the line lies at the edge
    property int sizePercent: 100
    property int lineLength: 160 // pixels on screen
    property int lineThickness: 2 // pixels on screen, at most 2 while tucked
    property bool hideIdleLine: false
    property bool hideOnFullScreen: true
    // When a window lies under the wisp: 0 step aside, 1 make room (only at
    // the top or bottom center; elsewhere it steps aside), 2 stay over it.
    property int underWindow: 0
    // The part of a screen free of panels, relative to the screen, and that
    // screen, when known (the desktop the widget is on); else, or when the
    // wisp is on another screen, it is learned from maximized windows.
    property rect availableScreenRect
    property rect availableScreen

    // Plasma's Corona, which knows the primary screen; may be null.
    property QtObject corona: null
    // The widget was removed (it can still be undone): no wisp.
    property bool removed: false

    // Look.
    // 0: follow the color scheme (systemDark), 1: light, 2: dark.
    property int colorMode: 0
    property int glowPercent: 100 // 0 (off) to 150
    // 0: from the cover art, 1: the system accent, 2: customAccent.
    property int accentSource: 0
    property color customAccent: "#3daee9"

    // What it shows.
    property bool showMedia: true
    property bool showJobs: true
    property bool showDownloads: true
    property bool notificationGlow: true
    // A notification's icon, title and the start of its text in the capsule,
    // for this many seconds.
    property bool notificationSummary: true
    property int notificationSeconds: 5
    // Seconds before paused music goes back to the line; 0: never.
    property int pauseHideDelay: 120

    // Calendar and mail: the next event from the calendars of KDE's PIM
    // apps, this many minutes before it starts; new mail notifications
    // shown as mail (sender, subject, how many).
    property bool calendarEvents: false
    property int calendarLeadMinutes: 10
    property bool mailNotices: true

    // The wisp was right-clicked: open the settings.
    signal configureRequested()

    // Brings the tucked wisp out for a few seconds, with what was missed; again
    // puts it back.
    function peek(): void {
        if (peekTimer.running) {
            peekTimer.stop();
            if (window.wisp.notice?.missed) {
                window.wisp.hideNotice();
            }
        } else if (look()) {
            // First the notifications, then what else there is.
            const more = looking || activities.length > 0 || mediaShown || calendar.event !== null;
            peekTimer.interval = window.wisp.noticeShown ? window.wisp.noticeDuration + (more ? 4000 : 0) : 4000;
            peekTimer.restart();
        } else {
            showBriefly();
        }
    }

    // The notifications nobody has looked at yet, oldest first.
    property var missed: []
    // The last job that ended without anyone looking (what noteEnds() keeps of
    // it), or null. A failed one is not replaced by one that went well.
    property var endedJob: null
    // Someone asked for what was missed, and the ended job shows again; and it
    // did come to show.
    property bool looking: false
    property bool endedJobSeen: false

    // Shows what was missed, if anything: the newest notification with how
    // many there are, and the ended job after it. Whether there was any.
    function look(): bool {
        const count = missed.length;
        const noticed = count > 0 && window.wisp.showNotice(Object.assign({}, missed[count - 1], { missed: count }));
        if (noticed) {
            missed = [];
        }
        if (endedJob && !looking) {
            endedJobSeen = false;
            looking = true;
        }
        return noticed || looking;
    }

    function forgetNotice(id: var): void {
        if (missed.some(notice => notice.id === id)) {
            missed = missed.filter(notice => notice.id !== id);
        }
    }

    // The pointer is on it: what shows has been seen.
    function noteSeen(): void {
        const wisp = window.wisp;
        if (!wisp.hovered) {
            return;
        }
        if (wisp.noticeShown) {
            forgetNotice(wisp.notice.id);
        } else if (!wisp.capsuleShown) {
            look();
        } else if (!looking && endedJob && currentJobs.some(item => item.key === endedJob.key)) {
            endedJob = null;
        }
    }

    // Out for a few seconds, if tucked away: something happened. Only while
    // a window is under the wisp, since a running Timer also wakes the
    // window's render loop.
    function showBriefly(): void {
        if (window.wisp.hovered || !stepsAside || !fullScreenWatch.covered) {
            return;
        }
        peekTimer.interval = 4000;
        peekTimer.restart();
    }

    readonly property bool makesRoom: underWindow === 1 && window.canMakeRoom
    readonly property bool stepsAside: underWindow === 0 || (underWindow === 1 && !window.canMakeRoom)
    // Out for a while though a window lies under it, or held out by the
    // pointer.
    readonly property bool peeking: peekTimer.running || window.wisp.hovered
    onPeekingChanged: {
        if (!peeking && looking) {
            looking = false;
            if (endedJobSeen) {
                endedJob = null;
            }
        }
    }
    readonly property bool endedJobShows: looking && !tucked && !window.wisp.noticeShown
    onEndedJobShowsChanged: {
        if (endedJobShows) {
            endedJobSeen = true;
        }
    }
    readonly property bool tucked: stepsAside && fullScreenWatch.covered && !peeking

    property Timer peekTimer: Timer {}

    // Once the pointer leaves the wisp it has brought out, it goes back soon:
    // the ended job after the notifications, whose summary stays for two
    // seconds more.
    property Connections hoverConnections: Connections {
        target: controller.window.wisp
        function onHoveredChanged(): void {
            if (controller.window.wisp.hovered) {
                controller.noteSeen();
            } else if (controller.looking || (controller.stepsAside && controller.fullScreenWatch.covered)) {
                controller.peekTimer.interval = controller.looking && controller.window.wisp.noticeShown ? 4500 : 1500;
                controller.peekTimer.restart();
            }
        }
        function onNoticeChanged(): void {
            if (controller.window.wisp.notice) {
                Qt.callLater(controller.noteSeen);
            }
        }
    }

    // What counts as news for the tucked wisp.
    readonly property string mediaNews: mediaShown ? `${media.title}\n${media.artist}\n${media.playing}` : ""
    // Once a player's message has been taken in whole: a browser tells that a
    // muted video plays a moment before that it is muted, which is no news.
    onMediaNewsChanged: Qt.callLater(tellMediaNews)
    property string toldMediaNews: ""
    function tellMediaNews(): void {
        if (mediaNews !== toldMediaNews) {
            toldMediaNews = mediaNews;
            if (mediaNews.length > 0) {
                showBriefly();
            }
        }
    }
    // The jobs, and which of them have ended: that is news too, and leaves
    // the list itself as it was.
    readonly property string jobNews: currentJobs.map(item =>
        `${item.key} ${item.status === "done" || item.status === "failed" ? "ended" : "started"}`).join("\n")
    property var knownJobNews: []
    onJobNewsChanged: {
        const news = jobNews.length > 0 ? jobNews.split("\n") : [];
        if (news.some(entry => !knownJobNews.includes(entry))) {
            showBriefly();
        }
        const ends = news.filter(entry => entry.endsWith(" ended") && !knownJobNews.includes(entry));
        if (ends.length > 0) {
            newEnds = newEnds.concat(ends.map(entry => entry.slice(0, -" ended".length)));
            Qt.callLater(noteEnds);
        }
        knownJobNews = news;
    }
    // The keys of jobs that have just ended. Taken down once all of the job
    // tells that it has.
    property var newEnds: []
    function noteEnds(): void {
        for (const job of currentJobs.filter(item => item.ended && newEnds.includes(item.key))) {
            if (job.status === "failed" || endedJob?.status !== "failed") {
                endedJob = {
                    key: job.key, status: job.status, iconName: job.iconName, title: job.title, detail: job.detail,
                    percent: job.percent, owner: job.owner, desktopEntry: job.desktopEntry, place: job.place,
                };
            }
        }
        newEnds = [];
        noteSeen();
    }
    onShowJobsChanged: forgetEndedJob("job:", showJobs)
    onShowDownloadsChanged: forgetEndedJob("app:", showDownloads)
    function forgetEndedJob(kind: string, shown: bool): void {
        if (!shown && endedJob?.key.startsWith(kind)) {
            endedJob = null;
        }
    }
    // It, for the capsule to show again.
    property ActivityItem endedItem: ActivityItem {
        key: controller.endedJob?.key ?? ""
        status: controller.endedJob?.status ?? "gone"
        iconName: controller.endedJob?.iconName ?? "folder"
        title: controller.endedJob?.title ?? ""
        detail: controller.endedJob?.detail ?? ""
        percent: controller.endedJob?.percent ?? -1
        owner: controller.endedJob?.owner ?? ""
        desktopEntry: controller.endedJob?.desktopEntry ?? ""
        place: controller.endedJob?.place ?? ""
        onActivateRequested: controller.jobs.open(place, desktopEntry, owner)
    }

    readonly property real sizeScale: Math.max(0.5, Math.min(2, sizePercent / 100))
    readonly property bool mediaShown: showMedia && controller.media.active

    readonly property bool dark: colorMode === 2 || (colorMode !== 1 && systemDark)

    readonly property color accentColor: {
        if (accentSource === 2) {
            return customAccent;
        }
        return accentSource === 0 && mediaShown && hasArtAccent ? artAccent : systemAccent;
    }

    property color artAccent: systemAccent
    property bool hasArtAccent: false

    // A color from the cover, made bright enough to glow on the dark capsule.
    // Returns undefined for a grey, black or white cover.
    function glowColor(color: color): var {
        if (!color.valid || color.hslSaturation < 0.15) {
            return undefined;
        }
        return Qt.hsla(color.hslHue,
                       Math.max(color.hslSaturation, 0.55),
                       Math.min(Math.max(color.hslLightness, 0.55), 0.72),
                       1);
    }

    function takeArtAccent(): void {
        if (controller.artColors.palette.length === 0) {
            hasArtAccent = false;
            return;
        }
        const color = glowColor(controller.artColors.highlight) ?? glowColor(controller.artColors.dominant);
        if (color === undefined) {
            hasArtAccent = false;
        } else {
            artAccent = color;
            hasArtAccent = true;
        }
    }

    // Asks for the colors of the cover, once it is loaded.
    function readCover(): void {
        if (window.wisp.coverStatus === Image.Ready) {
            artColors.update();
        }
    }

    property MediaSource media: MediaSource {
        trackPosition: controller.mediaShown && controller.window.wisp.expanded
        pausedTimeout: Math.max(0, controller.pauseHideDelay) * 1000
        // Without art the accent goes back to the system's; with new art the
        // previous color stays until the new one is known.
        onArtUrlChanged: {
            if (artUrl.length === 0) {
                controller.hasArtAccent = false;
            }
            console.info(`plasma-wisp: cover from ${player?.identity ?? "no player"}: ${artUrl.length > 0 ? artUrl : "none"}`);
        }
    }

    property PlayerWindows playerWindows: PlayerWindows {
        player: controller.media.player
    }

    property JobSource jobs: JobSource {
        enabled: controller.showJobs
        raiseApp: (desktopEntry, appName) => controller.playerWindows.raiseApp(desktopEntry, appName)
    }

    property AppProgressSource appProgress: AppProgressSource {
        appName: desktopEntry => controller.playerWindows.appName(desktopEntry)
        hasJob: desktopEntry => controller.showJobs && controller.jobs.items.some(item => item.desktopEntry === desktopEntry)
        raiseApp: (desktopEntry, appName) => controller.playerWindows.raiseApp(desktopEntry, appName)
    }

    // All jobs, newest first. An app that has its own row for a job
    // (a browser with Plasma's extension, for a download) often puts the same
    // progress on its task manager button; one row is enough.
    readonly property var currentJobs: {
        const own = showJobs ? jobs.items : [];
        const apps = own.map(item => item.desktopEntry).filter(entry => entry.length > 0);
        return own.concat(showDownloads ? appProgress.items.filter(item => !apps.includes(item.desktopEntry)) : [])
            .sort((a, b) => b.since - a.since);
    }
    // What the wisp shows: those, and last the ended job someone asked for.
    readonly property var activities: looking && endedJob && !currentJobs.some(item => item.key === endedJob.key)
        ? currentJobs.concat([endedItem]) : currentJobs

    property NotificationPulse notificationPulse: NotificationPulse {
        enabled: controller.notificationGlow || controller.notificationSummary
        onArrived: notice => {
            if (notice.kind === "mail") {
                if (controller.mailNotices) {
                    controller.newMail += Math.max(1, notice.count);
                    controller.newMailUnclear = controller.newMailUnclear || notice.count === 0;
                    notice.newCount = controller.newMailUnclear ? 0 : controller.newMail;
                    controller.newMailTimer.restart();
                } else {
                    notice.kind = "";
                }
            }
            if (controller.notificationGlow) {
                controller.window.wisp.pulse();
            }
            if (controller.notificationSummary) {
                // Missed, unless someone looks (noteSeen()).
                controller.missed = controller.missed.concat([notice]).slice(-99);
                controller.window.wisp.showNotice(notice);
            }
        }
        onClosed: id => controller.forgetNotice(id)
        onHistoryRead: time => {
            if (controller.missed.length > 0) {
                controller.missed = controller.missed.filter(notice => notice.time > time);
            }
        }
    }

    // New mails since the wisp's mail summary was last clicked. Mail older
    // than this stops counting as new.
    property int newMail: 0
    // One of their notices didn't tell how many it was for: no number shows
    // until they start from none again.
    property bool newMailUnclear: false
    onNewMailChanged: {
        if (newMail === 0) {
            newMailUnclear = false;
        }
    }
    property Timer newMailTimer: Timer {
        interval: 30 * 60 * 1000
        onTriggered: controller.newMail = 0
    }

    onMailNoticesChanged: newMail = 0

    property CalendarSource calendar: CalendarSource {
        enabled: controller.calendarEvents
        leadMinutes: Math.max(1, Math.min(60, controller.calendarLeadMinutes))
        onArrived: controller.announceEvent()
        onStarted: controller.announceEvent()
    }

    function announceEvent(): void {
        if (notificationGlow) {
            window.wisp.pulse();
        }
        showBriefly();
    }

    // Raises a notification's app.
    // A mail or calendar notification also does what clicking its popup
    // does (opens the mail, the event or the browser tab), raised over the
    // app's window. KDE's mail notifier stands for KMail, which starts if it
    // is not running.
    function raiseNotifier(notice: var): void {
        const mailNotifier = notice.kind === "mail" && Format.isKdeMailNotifier(notice);
        const raised = mailNotifier ? controller.playerWindows.raiseApp("org.kde.kmail2", "KMail")
            : controller.playerWindows.raiseApp(notice.desktopEntry, notice.appName);
        const opened = notice.kind !== "" && controller.notificationPulse.activate(notice);
        if (mailNotifier && !raised && !opened) {
            Private.AppLauncher.start("org.kde.kmail2");
        }
    }

    onNotificationSummaryChanged: {
        if (!notificationSummary) {
            missed = [];
            window.wisp.hideNotice();
        }
    }

    property FullScreenWatch fullScreenWatch: FullScreenWatch {
        enabled: controller.hideOnFullScreen
        watchCovered: controller.stepsAside
        screenGeometry: controller.window.screenGeometry
        zone: controller.window.zone
    }

    // How far panels keep windows from the screen's top and bottom edges.
    readonly property bool knowsAvailableArea: availableScreenRect.width > 0 && availableScreenRect.height > 0
        && availableScreen === window.screenGeometry
    readonly property int topInset: knowsAvailableArea ? Math.max(0, availableScreenRect.y)
        : Math.max(0, fullScreenWatch.maximizedTop)
    readonly property int bottomInset: knowsAvailableArea
        ? Math.max(0, window.screenGeometry.height - availableScreenRect.y - availableScreenRect.height)
        : Math.max(0, fullScreenWatch.maximizedBottom)

    property Kirigami.ImageColors artColors: Kirigami.ImageColors {
        source: controller.window.wisp.coverItem
        onPaletteChanged: controller.takeArtAccent()
    }

    property WispWindow window: WispWindow {
        position: controller.position
        edgeOffset: Math.max(0, controller.edgeOffset)
        sizeScale: controller.sizeScale
        corona: controller.corona
        up: !controller.removed
        hidden: controller.fullScreenWatch.fullScreen
        makeRoom: controller.makesRoom
        tucked: controller.tucked
        topInset: controller.topInset
        bottomInset: controller.bottomInset

        // The line's sizes are on-screen pixels, whatever the wisp's size.
        wisp.lineLength: Math.max(8, controller.lineLength) / controller.sizeScale
        // Tucked, the line is slim, whatever the setting.
        wisp.lineThickness: (controller.tucked ? Math.min(2, Math.max(1, controller.lineThickness))
                                               : Math.max(1, controller.lineThickness)) / controller.sizeScale
        wisp.idleLineHidden: controller.hideIdleLine
        wisp.glow: Math.max(0, Math.min(150, controller.glowPercent)) / 100
        wisp.accentColor: controller.accentColor
        wisp.dark: controller.dark
        wisp.mediaActive: controller.mediaShown
        wisp.mediaPlaying: controller.media.playing
        wisp.mediaPaused: controller.media.live && !controller.media.playing
        wisp.mediaTitle: controller.media.title
        wisp.mediaArtist: controller.media.artist
        wisp.mediaPlayerName: controller.media.playerName
        wisp.mediaArtUrl: controller.media.artUrl
        wisp.mediaLength: controller.media.length
        wisp.mediaPosition: controller.media.position
        wisp.mediaCanPlayPause: controller.media.canPlayPause
        wisp.mediaCanPrevious: controller.media.canPrevious
        wisp.mediaCanNext: controller.media.canNext
        wisp.activities: controller.activities
        wisp.calendarEvent: controller.calendar.event
        wisp.calendarNext: controller.calendar.nextEvent
        wisp.calendarNow: controller.calendar.now
        wisp.calendarLead: controller.calendar.leadMinutes
        wisp.missed: controller.missed.length
        wisp.endedJob: controller.endedJob?.status ?? ""
        wisp.endedJobPercent: controller.endedJob?.percent ?? -1
        wisp.noticeDuration: Math.max(1, Math.min(30, controller.notificationSeconds)) * 1000
    }

    property Connections wispConnections: Connections {
        target: controller.window.wisp

        function onPlayPauseRequested(): void {
            controller.media.playPause();
        }
        function onPreviousRequested(): void {
            controller.media.previous();
        }
        function onNextRequested(): void {
            controller.media.next();
        }
        function onActivated(): void {
            controller.playerWindows.raise();
        }
        function onConfigureRequested(): void {
            controller.configureRequested();
        }
        function onNoticeActivated(notice: var): void {
            if (notice.kind === "mail") {
                controller.newMail = 0;
            }
            controller.raiseNotifier(notice);
        }
        function onJoinRequested(link: string): void {
            // Only a meeting link of the kinds the calendar offers.
            if (Events.isMeetingLink(link)) {
                Qt.openUrlExternally(link);
            }
        }
        function onEventDismissed(): void {
            controller.calendar.dismiss();
        }
        function onCoverStatusChanged(): void {
            const status = controller.window.wisp.coverStatus;
            const names = ["none", "ready", "loading", "failed to load"];
            if (status !== Image.Loading) {
                console.info(`plasma-wisp: cover ${names[status] ?? status}: ${controller.media.artUrl}`);
            }
            if (status === Image.Ready) {
                Qt.callLater(controller.readCover);
            } else if (status === Image.Error) {
                controller.hasArtAccent = false;
            }
        }
        // A cover that was shown before may come from the image cache: the
        // image then goes from one to the other without leaving "ready".
        function onMediaArtUrlChanged(): void {
            Qt.callLater(controller.readCover);
        }
    }
}
