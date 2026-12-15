/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.kirigami as Kirigami

/*
 * Connects the activity sources to the wisp's window: what the wisp shows,
 * what its buttons do, and its accent color. The sources are the music
 * (MediaSource), KDE jobs such as file copies (JobSource), the progress apps
 * report such as a browser's downloads (AppProgressSource), and new
 * notifications (NotificationPulse).
 *
 * The accent is taken from the playing track's cover art, or is the system
 * accent when there is no music, no cover, or the cover is too grey to give
 * a color.
 */
QtObject {
    id: controller

    property color systemAccent: "#3daee9"

    readonly property color accentColor: controller.media.active && hasArtAccent ? artAccent : systemAccent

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

    property MediaSource media: MediaSource {
        trackPosition: controller.window.wisp.expanded
        // Without art the accent goes back to the system's; with new art the
        // previous color stays until the new one is known.
        onArtUrlChanged: {
            if (artUrl.length === 0) {
                controller.hasArtAccent = false;
            }
        }
    }

    property PlayerWindows playerWindows: PlayerWindows {
        player: controller.media.player
    }

    property JobSource jobs: JobSource {
        raiseApp: (desktopEntry, appName) => controller.playerWindows.raiseApp(desktopEntry, appName)
    }

    property AppProgressSource appProgress: AppProgressSource {
        appName: desktopEntry => controller.playerWindows.appName(desktopEntry)
        raiseApp: (desktopEntry, appName) => controller.playerWindows.raiseApp(desktopEntry, appName)
    }

    // All jobs, newest first.
    readonly property var activities: jobs.items.concat(appProgress.items).sort((a, b) => b.since - a.since)

    property NotificationPulse notificationPulse: NotificationPulse {
        onArrived: controller.window.wisp.pulse()
    }

    property Kirigami.ImageColors artColors: Kirigami.ImageColors {
        source: controller.window.wisp.coverItem
        onPaletteChanged: controller.takeArtAccent()
    }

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
        wisp.activities: controller.activities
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
        function onCoverStatusChanged(): void {
            if (controller.window.wisp.coverStatus === Image.Ready) {
                controller.artColors.update();
            } else if (controller.window.wisp.coverStatus === Image.Error) {
                controller.hasArtAccent = false;
            }
        }
    }
}
