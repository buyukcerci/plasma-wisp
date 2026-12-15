/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

/*
 * A trail of light along the capsule's edge, as long as the work is done
 * (docs/mockup): it starts at the top center and runs clockwise, all the
 * way round at 100 %. A faint track shows the rest of the way.
 *
 * It moves only when the progress or the capsule's shape changes; a steady
 * or paused job draws nothing new.
 */
Item {
    id: trail

    // The wisp's colors (light or dark mode, and the accent).
    property WispTone tone: WispTone {}
    // 0 to 1, or below 0 when unknown (only the track is drawn).
    property real progress: 0
    // The capsule's corner radius.
    property real radius: height / 2
    // Dimmer while paused.
    property bool paused: false
    // How strong its glow is: 0 (off) to 1.5.
    property real glow: 1

    readonly property real inset: 1.5
    readonly property real lineWidth: 2

    // Eases to new values, so the trail grows smoothly between updates.
    property real shownProgress: Math.max(0, progress)
    Behavior on shownProgress {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    // The points along the edge from the top center, clockwise, for the given
    // share (0..1) of the way round, as [points, end point].
    function outline(fraction: real): var {
        const x0 = inset;
        const y0 = inset;
        const w = Math.max(0, width - 2 * inset);
        const h = Math.max(0, height - 2 * inset);
        const r = Math.max(0, Math.min(radius - inset, w / 2, h / 2));
        const arcLength = Math.PI * r / 2;
        // Straight parts and quarter circles (with their centers and start
        // angles), in drawing order.
        const parts = [
            { line: [x0 + w / 2, y0, x0 + w - r, y0] },
            { arc: [x0 + w - r, y0 + r, -Math.PI / 2] },
            { line: [x0 + w, y0 + r, x0 + w, y0 + h - r] },
            { arc: [x0 + w - r, y0 + h - r, 0] },
            { line: [x0 + w - r, y0 + h, x0 + r, y0 + h] },
            { arc: [x0 + r, y0 + h - r, Math.PI / 2] },
            { line: [x0, y0 + h - r, x0, y0 + r] },
            { arc: [x0 + r, y0 + r, Math.PI] },
            { line: [x0 + r, y0, x0 + w / 2, y0] },
        ];
        const lengthOf = part => part.line
            ? Math.hypot(part.line[2] - part.line[0], part.line[3] - part.line[1])
            : arcLength;
        const total = parts.reduce((sum, part) => sum + lengthOf(part), 0);
        let left = Math.max(0, Math.min(1, fraction)) * total;
        const points = [Qt.point(x0 + w / 2, y0)];
        for (const part of parts) {
            if (left <= 0) {
                break;
            }
            const length = lengthOf(part);
            const share = length > 0 ? Math.min(1, left / length) : 1;
            left -= length;
            if (part.line) {
                const [ax, ay, bx, by] = part.line;
                points.push(Qt.point(ax + (bx - ax) * share, ay + (by - ay) * share));
            } else {
                const [cx, cy, start] = part.arc;
                const steps = Math.max(1, Math.ceil(12 * share));
                for (let step = 1; step <= steps; ++step) {
                    const angle = start + (Math.PI / 2) * share * step / steps;
                    points.push(Qt.point(cx + r * Math.cos(angle), cy + r * Math.sin(angle)));
                }
            }
        }
        return points;
    }

    // Worked out only while the trail shows: hidden, it would still follow
    // every frame of the capsule's changes of shape, and the shapes below
    // would lay out their paths again each time.
    readonly property var trackPoints: visible ? outline(1) : []
    readonly property var trailPoints: visible ? outline(shownProgress) : [Qt.point(0, 0)]
    readonly property point head: trailPoints[trailPoints.length - 1]

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: trail.tone.trailTrack
            strokeWidth: trail.lineWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: trail.trackPoints
            }
        }
    }

    // The trail and its head, with a glow.
    Item {
        anchors.fill: parent
        visible: trail.progress >= 0 && trail.shownProgress > 0.002
        opacity: trail.paused ? 0.55 : 1

        layer.enabled: visible && trail.glow > 0
        layer.effect: MultiEffect {
            autoPaddingEnabled: true
            shadowEnabled: true
            shadowColor: trail.tone.glow
            shadowBlur: 0.5
            shadowOpacity: Math.min(1, 0.9 * trail.glow)
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            blurMax: 12
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: trail.tone.ink
                strokeWidth: trail.lineWidth
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin

                PathPolyline {
                    path: trail.trailPoints
                }
            }
        }

        // A bright spot where the trail ends, while it is not yet round.
        Rectangle {
            visible: trail.shownProgress < 0.999
            x: trail.head.x - width / 2
            y: trail.head.y - height / 2
            width: 5
            height: 5
            radius: 2.5
            color: trail.tone.spark
        }
    }
}
