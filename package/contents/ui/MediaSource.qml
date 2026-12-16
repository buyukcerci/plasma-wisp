/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQml.Models

import org.kde.plasma.private.mpris as Mpris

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
    // Plasma hides the browser's own player then, but its automatic choice
    // can stay on it (seen with Brave, December 2026), and the browser's
    // own player gives the browser's icon as the cover. So when the choice
    // is a browser's own player, the integration's player for that browser
    // is taken instead: it has the page's real cover and title. Not when the
    // browser's own player plays and the integration's does not, though: the
    // integration can stay on a paused tab while another tab plays (a stream
    // whose player it does not see), and then the browser's own is right.
    readonly property var player: {
        const chosen = source.mpris2Model.currentPlayer ?? null;
        const pid = chosen?.instancePid ?? 0;
        if (pid > 0 && (chosen?.kdePid ?? 0) === 0) {
            for (let i = 0; i < source.players.count; ++i) {
                const other = source.players.objectAt(i)?.container ?? null;
                if (other && other !== chosen && other.kdePid === pid
                        && (other.playbackStatus === Mpris.PlaybackStatus.Playing
                            || chosen.playbackStatus !== Mpris.PlaybackStatus.Playing)) {
                    return other;
                }
            }
        }
        return chosen;
    }

    readonly property int playbackStatus: player?.playbackStatus ?? 0
    readonly property bool playing: playbackStatus === Mpris.PlaybackStatus.Playing
    // Playing or paused: something to show.
    readonly property bool live: playing || playbackStatus === Mpris.PlaybackStatus.Paused

    // Whether the wisp shows the music capsule. It follows live, but turns
    // off only after a short delay: some players briefly report "stopped"
    // between tracks, and the capsule should not flicker back to the line.
    property bool active: false

    // Paused for longer than pausedTimeout.
    property bool pausedLong: false

    readonly property string title: player?.track || player?.identity || ""
    readonly property string artist: player?.artist ?? ""
    readonly property string playerName: player?.identity ?? ""
    readonly property string artUrl: player?.artUrl ?? ""
    // Microseconds; 0 when unknown. Browsers give a live stream the largest
    // 64-bit length, hundreds of thousands of years, so anything past a few
    // years is taken as unknown too, and the capsule shows no progress.
    readonly property real length: {
        const length = player?.length ?? 0;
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
        if (live && title.length > 0 && !pausedLong) {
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
    onPausedLongChanged: updateActive()
    onTitleChanged: {
        pausedLong = false;
        updateActive();
        if (trackPosition) {
            syncPosition();
        }
    }
    onPlayerChanged: {
        if (player) {
            console.info(`plasma-wisp: player ${player.identity} (pid ${player.instancePid}${player.kdePid > 0 ? `, for browser pid ${player.kdePid}` : ""})`);
        }
        pausedLong = false;
        syncPosition();
    }
    onTrackPositionChanged: {
        if (trackPosition) {
            syncPosition();
        }
    }
    Component.onCompleted: updateActive()

    property Mpris.Mpris2Model mpris2Model: Mpris.Mpris2Model {}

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
