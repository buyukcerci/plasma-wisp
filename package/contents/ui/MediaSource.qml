/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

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
    readonly property var player: source.mpris2Model.currentPlayer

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
