/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * Connects the activity sources to the wisp's window: what the wisp shows
 * and what its buttons do.
 */
QtObject {
    id: controller

    property color systemAccent: "#3daee9"

    readonly property color accentColor: systemAccent

    property MediaSource media: MediaSource {
        trackPosition: controller.window.wisp.expanded
    }

    property PlayerWindows playerWindows: PlayerWindows {}

    property WispWindow window: WispWindow {
        wisp.accentColor: controller.accentColor
        wisp.mediaActive: controller.media.active
        wisp.mediaPlaying: controller.media.playing
        wisp.mediaTitle: controller.media.title
        wisp.mediaArtist: controller.media.artist
        wisp.mediaPlayerName: controller.media.playerName
        wisp.mediaArtUrl: controller.media.artUrl
        wisp.mediaLength: controller.media.length
        wisp.mediaPosition: controller.media.position
        wisp.mediaCanPlayPause: controller.media.canPlayPause
        wisp.mediaCanPrevious: controller.media.canPrevious
        wisp.mediaCanNext: controller.media.canNext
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
            controller.playerWindows.raise(controller.media.player);
        }
    }
}
