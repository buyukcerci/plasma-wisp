/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.taskmanager as TaskManager

import io.github.buyukcerci.plasmawisp.private as Private

/*
 * Brings a media player's window to the front, or any app's (raiseApp()):
 * the owner of a file copy or a download.
 *
 * On Wayland an app's own MPRIS Raise is usually refused by the compositor's
 * focus stealing prevention (browsers don't even try), so the window is
 * found in Plasma's task model and activated from there, as the task manager
 * does. MPRIS Raise is the fallback when no window matches.
 *
 * Finding the window takes two steps:
 *  1. Which windows belong to the player: the same process (or one of its
 *     parents, for plasma-browser-integration), else the same desktop file,
 *     else the same app name.
 *  2. Which of those plays the media, when there are several (two browser
 *     windows, say): the one whose title shows the track, since a browser
 *     titles its window after the active tab. The playing tab may not be the
 *     active one, so the last window seen showing the track comes next, then
 *     one whose title has some of the track's words. The window used most
 *     recently is the last resort.
 *
 * With Plasma Browser Integration (its browser extension and host), the
 * browser's media is a player of its own whose MPRIS Raise switches to the
 * playing tab. Then the tab is raised first, and the window once its title
 * shows the track (or a moment later, whichever comes first). Without the
 * extension, the browser's own player can't raise anything, and only the
 * window comes up, as before.
 */
QtObject {
    id: windows

    // The player whose window to raise (a PlayerContainer, or null).
    property var player: null

    property TaskManager.TasksModel tasks: TaskManager.TasksModel {
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
    }

    // The window last seen showing the player's track, by its window ids, and
    // the track it showed all of, if it did: with another track, that says no
    // more than that the player may be there.
    property string rememberedWindow: ""
    property string rememberedTrack: ""

    // How well a window shows the track, best first.
    readonly property int showsFull: 4 // its title holds the track's
    readonly property int showedFull: 3 // it did when last seen
    readonly property int showsPart: 2 // its title has some of its words
    readonly property int showedPart: 1

    // Words too common to tell two apps apart.
    readonly property var commonWords: ["org", "com", "net", "github", "kde", "gnome", "desktop",
        "browser", "player", "media", "app", "stable", "beta", "dev", "nightly", "bin"]
    // Words that don't tell two titles apart.
    readonly property var commonTitleWords: ["the", "and", "for", "with", "you", "feat", "official", "video", "audio",
        "music", "lyric", "lyrics", "visualizer", "live", "full", "album", "youtube"]

    function normalized(text: var): string {
        return String(text || "").toLowerCase().replace(/^applications:/, "")
            .replace(/\.desktop$/, "").replace(/\s+/g, " ").trim();
    }

    function words(text: var): var {
        return normalized(text).split(/[\s\-_.,:;|·•—–()\[\]{}!?'"\/\\#@&+*=<>~]+/)
            .filter(word => word.length >= 3 && !windows.commonWords.includes(word));
    }

    function roleData(index: var, role: int): var {
        return windows.tasks.data(index, role);
    }

    function windowKey(index: var): string {
        return JSON.stringify(roleData(index, TaskManager.AbstractTasksModel.WinIdList) || []);
    }

    /*
     * How surely the window at index belongs to player:
     * 5 same process, 4 a parent process of the player's,
     * 3 same desktop file, 2 same app name, 0 not at all.
     */
    function ownership(player: var, index: var, ancestors: var): int {
        const pid = roleData(index, TaskManager.AbstractTasksModel.AppPid) || 0;
        const playerPids = [player.instancePid, player.kdePid].filter(p => p > 0);
        if (pid > 0 && playerPids.includes(pid)) {
            return 5;
        }
        if (pid > 1 && (ancestors ?? parentPids(player)).includes(pid)) {
            return 4;
        }

        const appId = normalized(roleData(index, TaskManager.AbstractTasksModel.AppId));
        const entry = normalized(player.desktopEntry);
        if (appId.length > 0 && entry.length > 0
                && (appId === entry || appId.endsWith("." + entry) || entry.endsWith("." + appId))) {
            return 3;
        }

        const appWords = words(appId).concat(words(roleData(index, TaskManager.AbstractTasksModel.AppName)));
        const playerWords = words(player.identity).concat(words(entry));
        if (playerWords.some(word => appWords.includes(word))) {
            return 2;
        }
        return 0;
    }

    // The parent processes of the player's (up to four levels each), read
    // from /proc once for all windows.
    function parentPids(player: var): var {
        const parents = [];
        for (const start of [player.instancePid, player.kdePid]) {
            let p = start;
            for (let depth = 0; depth < 4 && p > 1; ++depth) {
                p = Private.ProcessInfo.parentPid(p);
                if (p > 1) {
                    parents.push(p);
                }
            }
        }
        return parents;
    }

    // The track's title, without the site's name, which a browser's own player
    // may add.
    function trackName(player: var): string {
        return normalized(player.track).replace(/ [-–—|] youtube( music)?$/, "");
    }

    /*
     * How well the window's title shows the player's track: showsFull when
     * it holds the track's title, or all of its words when they are several;
     * showsPart when it has at least half of them, or a third and the
     * artist; else 0. Words that don't tell titles apart only count when the
     * track's title has no others.
     */
    function titleMatch(player: var, index: var): int {
        const title = normalized(roleData(index, Qt.DisplayRole));
        const track = trackName(player);
        if (title.length === 0 || track.length < 3) {
            return 0;
        }
        if (title.includes(track)) {
            return showsFull;
        }
        const telling = text => words(text).filter(word => !windows.commonTitleWords.includes(word));
        const trackWords = telling(track);
        if (trackWords.length === 0) {
            const all = words(track);
            const shown = words(title);
            return all.length >= 2 && all.every(word => shown.includes(word)) ? showsFull : 0;
        }
        const titleWords = telling(title);
        const share = trackWords.filter(word => titleWords.includes(word)).length / trackWords.length;
        if (share === 1 && trackWords.length >= 2) {
            return showsFull;
        }
        const artist = normalized(player.artist);
        return share >= 0.5 || (share >= 0.3 && artist.length >= 3 && title.includes(artist)) ? showsPart : 0;
    }

    // The player's best window as { index, owner, shows, time }, or null.
    // Each is compared by those fields in that order. Without remember, the
    // window remembered for the track counts for nothing.
    function bestWindow(player: var, remember: bool): var {
        const keys = ["owner", "shows", "time"];
        const remembered = !remember || windows.rememberedWindow.length === 0 ? 0
            : windows.rememberedTrack.length > 0 && windows.rememberedTrack === trackName(player) ? showedFull : showedPart;
        const ancestors = parentPids(player);
        let best = null;
        for (let row = 0; row < windows.tasks.rowCount(); ++row) {
            const index = windows.tasks.index(row, 0);
            if (!roleData(index, TaskManager.AbstractTasksModel.IsWindow)) {
                continue;
            }
            const owner = ownership(player, index, ancestors);
            if (owner === 0) {
                continue;
            }
            const lastActivated = roleData(index, TaskManager.AbstractTasksModel.LastActivated);
            const candidate = {
                index: index,
                owner: owner,
                shows: Math.max(titleMatch(player, index),
                                remembered > 0 && windowKey(index) === windows.rememberedWindow ? remembered : 0),
                time: lastActivated ? new Date(lastActivated).getTime() : 0,
            };
            const key = best ? keys.find(k => candidate[k] !== best[k]) : undefined;
            if (!best || (key !== undefined && candidate[key] > best[key])) {
                best = candidate;
            }
        }
        return best;
    }

    // Remembers the window that shows the track now, if one does. One that
    // shows a part of it doesn't take the place of one that showed it all.
    function noteTrackWindow(): void {
        if (!windows.player || normalized(windows.player.track).length < 3) {
            return;
        }
        const best = bestWindow(windows.player, true);
        if (best && (best.shows === showsFull || best.shows === showsPart)) {
            windows.rememberedWindow = windowKey(best.index);
            windows.rememberedTrack = best.shows === showsFull ? trackName(windows.player) : "";
        }
    }

    // Whether the player stands for a browser tab and can bring that tab to
    // the front: Plasma Browser Integration's player, which names the
    // browser's process (kde:pid) and can raise.
    function raisesTab(player: var): bool {
        return (player?.kdePid ?? 0) > 0 && (player?.canRaise ?? false);
    }

    function activate(player: var, best: var): void {
        console.info(`plasma-wisp: raising a window of ${player.identity}`
                     + ` (desktop entry "${player.desktopEntry}", pids ${player.instancePid}/${player.kdePid}):`,
                     `app ${roleData(best.index, TaskManager.AbstractTasksModel.AppId)},`,
                     `pid ${roleData(best.index, TaskManager.AbstractTasksModel.AppPid)},`,
                     `owner ${best.owner}, shows the track ${best.shows}`);
        windows.tasks.requestActivate(best.index);
    }

    function raise(): void {
        const player = windows.player;
        if (!player) {
            return;
        }
        windows.tabTimer.stop();
        const tab = raisesTab(player);
        if (tab) {
            // Switches to the playing tab. The browser may also be refused
            // focus, so the window is activated here too.
            console.info(`plasma-wisp: asking ${player.identity} to bring the playing tab to the front`);
            player.Raise();
        }
        const best = bestWindow(player, true);
        if (!best) {
            const about = `${player.identity} (desktop entry "${player.desktopEntry}", pids ${player.instancePid}/${player.kdePid})`;
            if (tab) {
                console.warn(`plasma-wisp: no window found for ${about} among ${windows.tasks.rowCount()} tasks`);
            } else {
                console.warn(`plasma-wisp: no window found for ${about} among ${windows.tasks.rowCount()} tasks;`,
                             player.canRaise ? "asking the player to raise itself" : "it can't raise itself either");
                if (player.canRaise) {
                    player.Raise();
                }
            }
        } else if (tab && best.shows !== showsFull) {
            // No window shows the track yet: wait for the switched tab to
            // retitle its window, so two browser windows aren't mixed up.
            windows.tabTimer.start();
        } else {
            activate(player, best);
        }
    }

    // Activates the window that shows the track once a tab switch has
    // retitled it, or the best guess when the wait runs out.
    function finishTabRaise(timedOut: bool): void {
        const player = windows.player;
        if (!player) {
            windows.tabTimer.stop();
            return;
        }
        const best = bestWindow(player, true);
        if (best && (best.shows === showsFull || timedOut)) {
            windows.tabTimer.stop();
            activate(player, best);
        }
    }

    property Timer tabTimer: Timer {
        interval: 500
        onTriggered: windows.finishTabRaise(true)
    }

    // An app known only by its desktop entry and name (whoever runs a file
    // copy or a download), in the shape ownership() and bestWindow() take.
    function appAsPlayer(desktopEntry: string, appName: string): var {
        return { instancePid: 0, kdePid: 0, desktopEntry: desktopEntry, identity: appName, track: "", artist: "" };
    }

    // The name the task manager shows for an app, or "" if none of its
    // windows is open.
    function appName(desktopEntry: string): string {
        const best = bestWindow(appAsPlayer(desktopEntry, ""), false);
        return best && best.owner >= 3 ? String(roleData(best.index, TaskManager.AbstractTasksModel.AppName) || "") : "";
    }

    // Brings the most recently used window of an app to the front. Returns
    // whether there was one.
    function raiseApp(desktopEntry: string, appName: string): bool {
        const best = bestWindow(appAsPlayer(desktopEntry, appName), false);
        if (!best) {
            console.warn(`plasma-wisp: no window found for ${appName} (desktop entry "${desktopEntry}")`);
            return false;
        }
        windows.tasks.requestActivate(best.index);
        return true;
    }

    // The window roles noteTrackWindow() reads. Other changes, such as a
    // window being moved or resized, don't make it look again.
    readonly property var watchedRoles: [Qt.DisplayRole,
        TaskManager.AbstractTasksModel.AppId, TaskManager.AbstractTasksModel.AppName,
        TaskManager.AbstractTasksModel.AppPid, TaskManager.AbstractTasksModel.IsWindow,
        TaskManager.AbstractTasksModel.WinIdList]

    // Look for the track's window when the track or a window title changes.
    // Titles change often, so the look waits for a quiet moment, and only
    // while there is a track to look for.
    property Timer noteTimer: Timer {
        interval: 300
        onTriggered: windows.noteTrackWindow()
    }
    function noteSoon(): void {
        if (windows.player) {
            windows.noteTimer.restart();
        }
    }
    property Connections taskConnections: Connections {
        target: windows.tasks
        function onDataChanged(topLeft: var, bottomRight: var, roles: var): void {
            if (!roles || roles.length === 0 || roles.some(role => windows.watchedRoles.includes(role))) {
                if (windows.tabTimer.running) {
                    windows.finishTabRaise(false);
                }
                windows.noteSoon();
            }
        }
        function onRowsInserted(): void { windows.noteSoon(); }
    }
    property Connections playerConnections: Connections {
        target: windows.player
        ignoreUnknownSignals: true
        function onTrackChanged(): void { windows.noteTimer.restart(); }
    }
    onPlayerChanged: noteTimer.restart()
}
