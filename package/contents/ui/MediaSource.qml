/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQml.Models

import org.kde.plasma.private.mpris as Mpris

import io.github.buyukcerci.plasmawisp.private as Private

import "format.js" as Format

/*
 * What is playing, read over MPRIS through Plasma's own model, the one the
 * Media Player widget uses.
 *
 * Its current player is Plasma's "choose automatically" entry: the player
 * that is playing, or else the one that played last. So with a paused
 * browser tab and music playing in Elisa, the wisp shows Elisa.
 */
QtObject {
    id: source

    // Keep position ticking along, for a visible progress bar. Off when
    // nobody looks, so nothing runs needlessly.
    property bool trackPosition: false

    // After music has been paused this long (milliseconds), the wisp lets it
    // go and turns back into the line, until it plays again or another track
    // comes. 0 keeps paused music up for good. Browsers keep a paused player
    // around after a video ends, which would otherwise stay up forever.
    property int pausedTimeout: 0

    // The current player (a PlayerContainer), or null when nothing plays.
    //
    // With Plasma Browser Integration a browser shows up twice: as its own
    // player and as the integration's, whose kdePid names the browser.
    // Plasma hides the browser's own player then, and its automatic choice
    // is one or the other (it can stay on the browser's own, seen with Brave
    // in December 2026). The two can disagree:
    // - The integration has the page's real cover; the browser's own may give
    //   the browser's icon instead. So when both show the same track, the
    //   integration's is used.
    // - The integration follows whatever video last started in a tab, even a
    //   muted preview under the mouse on YouTube's home page, and stays on it
    //   afterwards; or it stays on a paused tab while another tab plays a
    //   stream it does not see. The browser's own player follows what is
    //   heard. So when they show different tracks, the one that is heard
    //   wins, and the browser's own when both or neither are. The
    //   integration reports a muted video (a preview under the mouse) with
    //   volume 0, so a muted one is not heard even while it plays.
    // - The page may name the preview to the browser's own player too, so
    //   both players show it while the music still plays. Then the capsule
    //   keeps showing the last track that was heard (see held).
    // - A page whose music the user muted looks much like a preview, but is
    //   what the user listens to, or will: see mutedMain.
    readonly property var chosen: source.mpris2Model.currentPlayer ?? null
    readonly property var integration: {
        if (!source.chosen) {
            return null;
        }
        if (source.chosen.kdePid > 0) {
            return source.chosen;
        }
        const pid = source.chosen.instancePid ?? 0;
        for (let i = 0; pid > 0 && i < source.players.count; ++i) {
            const other = source.players.objectAt(i)?.container ?? null;
            if (other && other !== source.chosen && other.kdePid === pid) {
                return other;
            }
        }
        return null;
    }
    readonly property var browserOwn: {
        if (!source.integration) {
            return null;
        }
        if (source.chosen !== source.integration) {
            return source.chosen;
        }
        return source.browserPlayer.player;
    }
    readonly property var player: {
        const integration = source.integration;
        const own = source.browserOwn;
        if (!integration || !own) {
            return source.chosen;
        }
        if (source.held) {
            return own;
        }
        const ownPlays = own.playbackStatus === Mpris.PlaybackStatus.Playing;
        const counts = integration.playbackStatus === Mpris.PlaybackStatus.Playing
            && (!muted(integration) || source.mutedMain);
        if (sameTrack(source.ownTitle, integration.track)) {
            return ownPlays && !counts ? own : integration;
        }
        return counts && !ownPlays ? integration : own;
    }

    // Whether a player plays with its sound off. Plasma Browser Integration
    // reports a muted video's volume as 0.
    function muted(player: var): bool {
        return (player?.volume ?? 1) <= 0;
    }

    // The integration plays with its sound on.
    readonly property bool aloud: integration?.playbackStatus === Mpris.PlaybackStatus.Playing && !muted(integration)

    // The browser's own player's track. While music is heard, a new one that
    // the integration doesn't name (yet) waits a moment: a page names a
    // preview to the browser's own player a little before the integration
    // tells of it, and that it is muted.
    property string ownTitle: ""
    readonly property string ownTrack: browserOwn?.track ?? ""
    readonly property string integrationTrack: integration?.track ?? ""
    function takeOwnTitle(): void {
        source.ownTitleTimer.stop();
        ownTitle = ownTrack;
    }
    onOwnTrackChanged: {
        const both = aloud && sameTrack(ownTrack, integrationTrack);
        if ((aloud || held) && !both && ownTitle.length > 0) {
            source.ownTitleTimer.restart();
        } else {
            takeOwnTitle();
        }
    }
    onBrowserOwnChanged: takeOwnTitle()
    onAloudChanged: {
        if (aloud) {
            mutedMain = false;
        } else {
            takeOwnTitle();
        }
    }
    // Both have moved on. Not at once: that the new one is muted may be in
    // the same message, and is read after its title.
    onIntegrationTrackChanged: Qt.callLater(takeOwnTitle)
    property Timer ownTitleTimer: Timer {
        interval: 500
        onTriggered: source.takeOwnTitle()
    }

    // The last track the integration played aloud: its title, artist and
    // the page's cover, which the browser's own player lacks (it may give
    // the browser's icon instead); and the browser (its process).
    // Noted once it has played aloud for a moment, since the integration
    // tells that a preview is muted after its title.
    property var noted: null
    readonly property var heard: noted && integration && integration.kdePid === noted.browser ? noted : null
    readonly property string heardKey: aloud && integration.track
        ? `${integration.kdePid}\n${integration.track}\n${integration.artist}\n${integration.artUrl}` : ""
    onHeardKeyChanged: {
        if (heardKey.length > 0) {
            source.noteTimer.restart();
        } else {
            source.noteTimer.stop();
        }
    }
    property Timer noteTimer: Timer {
        interval: 300
        onTriggered: {
            const integration = source.integration;
            if (!sameTrack(integration.track, source.heard?.title ?? " ")) {
                source.previews = [];
            }
            source.noted = {
                title: integration.track,
                artist: integration.artist ?? "",
                artUrl: integration.artUrl ?? "",
                browser: integration.kdePid,
            };
        }
    }
    // Forgotten once the browser plays it no more: a title from a closed tab
    // must not come back.
    property Timer forgetTimer: Timer {
        interval: 1500
        running: source.noted !== null && !source.aloud && (!source.heard
            || (source.browserOwn?.playbackStatus !== Mpris.PlaybackStatus.Playing
                && source.browserOwn?.playbackStatus !== Mpris.PlaybackStatus.Paused))
        onTriggered: {
            source.noted = null;
            source.previews = [];
            source.mutedMain = false;
        }
    }

    // The user muted the page that plays the music: the integration went
    // silent on the very track that was heard. What it plays from then on is
    // no preview, until it plays aloud again.
    property bool mutedMain: false
    property Timer mutedTimer: Timer {
        interval: 300
        running: source.heard !== null && !source.mutedMain && source.muted(source.integration)
            && source.integrationTrack.length > 0 && source.sameTrack(source.integrationTrack, source.heard.title)
        onTriggered: source.mutedMain = true
    }

    // The muted video the integration is on that is not the music, if any,
    // and all of those since the music was last heard.
    readonly property string preview: heard && muted(integration) && !mutedMain && integrationTrack.length > 0
        && !sameTrack(integrationTrack, heard.title) ? integrationTrack : ""
    property var previews: []
    onPreviewChanged: {
        if (preview.length > 0 && !previews.includes(preview)) {
            previews = previews.concat([preview]).slice(-20);
        }
    }

    // The browser's own player names a muted preview (or nothing, while the
    // integration is on one), playing or over, and yet still plays, so the
    // music is still heard: the capsule keeps the last heard track, and its
    // buttons work the browser's own player. Pausing the music there leaves
    // it held, so that Play resumes the music and not the preview.
    property bool heldPlaying: false
    readonly property bool held: {
        const own = source.browserOwn;
        if (!source.heard || !own || source.aloud || source.mutedMain) {
            return false;
        }
        const names = source.ownTitle.length === 0 ? source.preview.length > 0
            : !sameTrack(source.ownTitle, source.heard.title)
                && source.previews.concat([source.preview]).some(title => title.length > 0 && sameTrack(source.ownTitle, title));
        if (!names) {
            return false;
        }
        return own.playbackStatus === Mpris.PlaybackStatus.Playing
            || (own.playbackStatus === Mpris.PlaybackStatus.Paused && source.heldPlaying);
    }
    onHeldChanged: {
        heldPlaying = held;
        console.info(held ? `plasma-wisp: a muted preview plays, keeping "${heard.title}"` : "plasma-wisp: the preview is over");
    }

    // What the capsule shows comes from heard while held, and also while it
    // shows the browser's own player on the track heard last, for the
    // page's cover in place of the browser's icon.
    readonly property bool showsHeard: {
        if (source.held) {
            return true;
        }
        const own = source.browserOwn;
        return !!source.heard && !!own && source.player === own && own !== source.integration
            && source.ownTitle.length > 0 && sameTrack(source.ownTitle, source.heard.title);
    }

    // How the browser's two players stand, logged when it changes, to see
    // in the journal why the capsule shows what it shows.
    readonly property string browserState: {
        const integration = source.integration;
        const own = source.browserOwn;
        if (!integration) {
            return "";
        }
        const describe = p => p ? `"${p.track ?? ""}" status ${p.playbackStatus} volume ${p.volume ?? "?"}` : "not found";
        const shown = source.held ? "held" : source.showsHeard ? "own, with the integration's cover" : source.player === integration ? "integration" : source.player === own ? "own" : "other";
        return `integration ${describe(integration)}, own ${describe(own)} -> ${shown}`;
    }
    onBrowserStateChanged: {
        if (browserState.length > 0) {
            console.info(`plasma-wisp: browser players: ${browserState}`);
        }
    }

    // Whether two players' titles name the same track. The browser's own
    // player may add the site's name ("Duvet - YouTube"), and spacing can
    // differ, so one title within the other counts. An empty title of the
    // browser's own says nothing against it.
    function sameTrack(own: string, integration: string): bool {
        const normal = text => (text ?? "").toLowerCase().replace(/\s+/g, " ").trim();
        const a = normal(own);
        const b = normal(integration);
        return a.length === 0 || (b.length > 0 && (a.includes(b) || b.includes(a)));
    }

    readonly property int playbackStatus: player?.playbackStatus ?? 0
    readonly property bool playing: playbackStatus === Mpris.PlaybackStatus.Playing
    // Playing or paused: something to show.
    readonly property bool live: playing || playbackStatus === Mpris.PlaybackStatus.Paused

    // Whether the wisp shows the music capsule. It follows live, but turns
    // off only after a short delay: some players briefly report "stopped"
    // between tracks, and the capsule should not flicker back to the line.
    property bool active: false

    // Paused for longer than pausedTimeout. Ends when something plays, or
    // when another track is picked in the paused player. Not in a browser: a
    // paused video's title there is often the page's, which changes by
    // itself ("(2) Home"), and a browser's two players take turns.
    property bool pausedLong: false
    property var pausedPlayer: null
    property string pausedTitle: ""
    onPausedLongChanged: {
        pausedPlayer = pausedLong ? player : null;
        pausedTitle = pausedLong ? title : "";
        updateActive();
    }
    function resumeIfNewTrack(): void {
        const browser = integration !== null || Format.isBrowser(`${player?.desktopEntry ?? ""} ${player?.identity ?? ""}`);
        if (pausedLong && !browser && player && player === pausedPlayer && title !== pausedTitle) {
            pausedLong = false;
        }
    }

    // The track. It changes once a player's message has been taken in whole:
    // a browser tells the title of a preview first, and that it is muted
    // after it, and in between the capsule would have the preview's title,
    // which looks like a new track.
    property string title: ""
    property string artist: ""
    property string artUrl: ""
    readonly property string newTitle: showsHeard ? heard.title : (player?.track || player?.identity || "")
    readonly property string newArtist: showsHeard ? heard.artist : (player?.artist ?? "")
    readonly property string newArtUrl: showsHeard && heard.artUrl.length > 0 ? heard.artUrl : (player?.artUrl ?? "")
    onNewTitleChanged: Qt.callLater(source.takeTrack)
    onNewArtistChanged: Qt.callLater(source.takeTrack)
    onNewArtUrlChanged: Qt.callLater(source.takeTrack)
    function takeTrack(): void {
        artist = newArtist;
        artUrl = newArtUrl;
        title = newTitle;
    }
    readonly property string playerName: player?.identity ?? ""
    // Microseconds; 0 when unknown. Browsers give a live stream the largest
    // 64-bit length, hundreds of thousands of years, so anything past a few
    // years is taken as unknown too, and the capsule shows no progress.
    readonly property real length: {
        // The player's position is the preview's while held.
        const length = held ? 0 : (player?.length ?? 0);
        return length > 0 && length < 1e14 ? length : 0;
    }
    readonly property real rate: player?.rate ?? 1
    property real position: 0

    readonly property bool canControl: player?.canControl ?? false
    readonly property bool canPlayPause: canControl && (playing ? (player?.canPause ?? false) : (player?.canPlay ?? false))
    readonly property bool canPrevious: canControl && (player?.canGoPrevious ?? false)
    readonly property bool canNext: canControl && (player?.canGoNext ?? false)

    function playPause(): void {
        if (!player) {
            return;
        }
        if (playing) {
            player.Pause();
        } else {
            player.Play();
        }
    }

    function previous(): void {
        player?.Previous();
    }

    function next(): void {
        player?.Next();
    }

    // Asks the player for its position; the answer arrives as a change of
    // the player's position property.
    function syncPosition(): void {
        if (player) {
            position = player.position;
            player.updatePosition();
        }
    }

    function updateActive(): void {
        if (!player) {
            // It quit, and its title with it.
            source.inactiveTimer.stop();
            active = false;
        } else if (live && title.length > 0 && !pausedLong) {
            source.inactiveTimer.stop();
            active = true;
        } else if (active) {
            source.inactiveTimer.restart();
        }
    }

    onLiveChanged: updateActive()
    onPlayingChanged: {
        if (playing && pausedLong) {
            pausedLong = false;
            updateActive();
        }
    }
    onTitleChanged: {
        resumeIfNewTrack();
        updateActive();
        if (trackPosition) {
            syncPosition();
        }
    }
    onPlayerChanged: {
        if (player) {
            console.info(`plasma-wisp: player ${player.identity} (pid ${player.instancePid}${player.kdePid > 0 ? `, for browser pid ${player.kdePid}` : ""})`);
        }
        updateActive();
        syncPosition();
    }
    onTrackPositionChanged: {
        if (trackPosition) {
            syncPosition();
        }
    }
    Component.onCompleted: {
        takeTrack();
        updateActive();
    }

    property Mpris.Mpris2Model mpris2Model: Mpris.Mpris2Model {}

    // The browser's own player, read from D-Bus, when Plasma hides it behind
    // the integration's.
    property Private.BrowserPlayer browserPlayer: Private.BrowserPlayer {
        browserPid: source.chosen && source.chosen === source.integration ? source.integration.kdePid : 0
    }

    // Every player in the list, to find a browser's integration player.
    property Instantiator players: Instantiator {
        model: source.mpris2Model
        delegate: QtObject {
            required property var model
            readonly property var container: model.container ?? null
        }
    }

    property Connections playerConnections: Connections {
        target: source.player
        ignoreUnknownSignals: true

        function onPositionChanged(): void {
            source.position = source.player.position;
        }
    }

    // Not every player reports its position as it goes, so count along
    // while the progress is visible.
    property Timer positionTimer: Timer {
        interval: 1000
        repeat: true
        running: source.trackPosition && source.playing && source.length > 0
        onTriggered: source.position = Math.min(source.length, source.position + 1000000 * source.rate)
    }

    property Timer inactiveTimer: Timer {
        interval: 1500
        onTriggered: source.active = source.live && source.title.length > 0 && !source.pausedLong
    }

    property Timer pausedTimer: Timer {
        interval: Math.max(1, source.pausedTimeout)
        running: source.pausedTimeout > 0 && source.live && !source.playing && !source.pausedLong
        onTriggered: source.pausedLong = true
    }
}
