/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

/*
 * The wisp's colors in light or dark mode, for one accent color. Every part
 * of the wisp takes its colors from here, so the two modes stay in step.
 *
 * Dark (the wisp's first look, for dark panels and wallpapers): the capsule
 * is dark glass with light text, and the line is a soft, pale core of the
 * accent with a tempered glow, so it reads on a dark screen without
 * glaring.
 *
 * Light (for light panels and wallpapers): the capsule is frosted, nearly
 * white glass with dark text, and the line and glows use a deeper shade of
 * the accent, so they still stand out where a white core and a pale glow
 * would wash out.
 *
 * In both, the accent the settings pick (cover art, system or custom) stays
 * the color of the light; only its shade changes where it has to be read.
 */
QtObject {
    id: tone

    property bool dark: true
    property color accent: "#3daee9"

    // The accent in a shade that reads on the capsule's glass, for text,
    // icons, bars and the trail: never too dark on dark glass, never too
    // light on light glass.
    readonly property color ink: {
        if (dark) {
            return accent.hslLightness >= 0.55 ? accent
                : Qt.hsla(accent.hslHue, accent.hslSaturation, 0.62, 1);
        }
        return accent.hslLightness <= 0.44 ? accent
            : Qt.hsla(accent.hslHue, Math.max(accent.hslSaturation, 0.55), 0.42, 1);
    }

    // The color of the glows (around the line, the capsule, the trail and
    // the notification ring). On light backgrounds a deeper shade, so the
    // glow does not fade into the wallpaper.
    readonly property color glow: dark ? accent
        : Qt.hsla(accent.hslHue, Math.max(accent.hslSaturation, 0.6), Math.min(accent.hslLightness, 0.5), 1)

    // The line: its ends, and its hot core. In dark mode the core is a pale
    // tint of the accent, not pure white, so it does not glare; in light mode
    // the ends are deeper and the core is a lighter accent.
    readonly property color lineEnd: dark ? accent : glow
    readonly property color lineCore: dark ? Qt.tint(accent, Qt.rgba(1, 1, 1, 0.72))
        : Qt.tint(accent, Qt.rgba(1, 1, 1, 0.35))
    // How bright the idle line is, resting and hovered, and the strength of
    // its own glow and of the soft halo behind it (times the glow setting).
    readonly property real lineOpacity: dark ? 0.78 : 0.95
    readonly property real lineHoverOpacity: dark ? 0.95 : 1
    readonly property real lineGlow: dark ? 0.75 : 0.85
    readonly property real halo: dark ? 0.32 : 0.5
    readonly property real haloHover: dark ? 0.5 : 0.7
    readonly property real capsuleHalo: dark ? 0.36 : 0.45

    // The capsule's glass, how much of the light it holds near the seam, and
    // its rim, from the seam to the far side.
    readonly property color glass: dark ? Qt.rgba(11 / 255, 13 / 255, 19 / 255, 0.96)
        : Qt.rgba(247 / 255, 248 / 255, 251 / 255, 0.95)
    readonly property real glassTint: dark ? 0.2 : 0.14
    readonly property color rimNear: Qt.alpha(dark ? accent : glow, dark ? 0.8 : 0.85)
    readonly property color rimMiddle: Qt.alpha(dark ? accent : glow, dark ? 0.22 : 0.3)
    readonly property color rimFar: Qt.alpha(dark ? accent : glow, dark ? 0.12 : 0.2)
    readonly property real capsuleGlow: dark ? 0.5 : 0.55

    // Text on the glass, from the strongest to the faintest.
    readonly property color text: dark ? "#e9ecf3" : "#1c1f27"
    // Figures (percentages).
    readonly property color textFigures: dark ? "#c9cfdb" : "#353b48"
    // A notification's text.
    readonly property color textBody: dark ? "#b4bccb" : "#434a59"
    readonly property color textSecondary: dark ? "#9aa3b5" : "#566072"
    readonly property color textMuted: dark ? "#8a93a6" : "#687084"

    // Plain fills and lines on the glass: a button at rest, its rim, the
    // empty part of a bar, the track of the trail.
    readonly property color fill: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0.07, 0.09, 0.13, 0.06)
    readonly property color hairline: dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0.07, 0.09, 0.13, 0.09)
    readonly property color track: dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0.07, 0.09, 0.13, 0.1)
    readonly property color trailTrack: dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.07, 0.09, 0.13, 0.08)
    // On the line (LineStates): the way a job or the time to a meeting still
    // has to go, the bright spot at the head of a job, and the dots for
    // notifications.
    readonly property color lineTrack: dark ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(0.07, 0.09, 0.13, 0.2)
    readonly property color lineHead: dark ? spark : ink
    readonly property color dot: dark ? Qt.tint(accent, Qt.rgba(1, 1, 1, 0.45)) : ink
    // A soft wash of the accent under the pointer or behind an icon.
    readonly property real washHover: dark ? 0.1 : 0.08
    readonly property real washIcon: dark ? 0.12 : 0.1
    // The bright spot at the head of a bar or the trail.
    readonly property color spark: dark ? Qt.tint(accent, Qt.rgba(1, 1, 1, 0.8)) : "white"

    // The shimmer that crosses the wisp when a notification arrives: over
    // the line, and over the capsule's glass.
    readonly property color shimmerLine: Qt.rgba(1, 1, 1, dark ? 0.7 : 0.9)
    readonly property color shimmerGlass: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.alpha(glow, 0.14)
}
