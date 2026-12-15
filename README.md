# Plasma Wisp

A floating, light-wisp activity indicator for KDE Plasma 6.

Plasma Wisp sits near the top center of the screen and shows what is going on
in the background while windows are minimized or out of sight. Its look is a
wisp of light:

- **Idle:** a thin, softly glowing line at the top edge. No animation runs
  while idle, so it costs no GPU time.
- **Active:** the line curls into a glowing capsule with soft edges.
- **Progress:** a trail of light travels around the capsule's edge as far as
  the task has progressed.
- **Color:** taken from the playing track's cover art or the system accent
  color.
- **Alerts:** a short shimmer or breathing pulse, then back to rest.

Interaction:

- **Collapsed:** a compact capsule with an icon and a thin progress line when
  something is active (music playing, a file copy, a download).
- **Hover:** the capsule grows to show more detail: titles, percentages, time
  remaining, and a list when several things are running.
- **Click:** raises the window that owns the activity, if there is one;
  otherwise opens a detail view.

## Planned activity sources

| Source | What it shows |
| --- | --- |
| MPRIS | Now playing, play/pause, next/previous |
| KJob (JobViewServer) | File copies and other KDE job progress |
| Unity LauncherEntry | App progress and badge counts (e.g. downloads) |
| Notifications | Timers, alarms, short alerts |
| Task manager | Mapping an activity to its window and raising it |

## Status

Early design. See [docs/feasibility.md](docs/feasibility.md) for the
feasibility study of the floating (non-panel) indicator on Plasma 6 Wayland and
the proposed architecture.

## Target

- KDE Plasma 6 on Wayland (primary)
- Qt 6, KDE Frameworks 6

## License

Plasma Wisp is free software, licensed under the GNU General Public License,
version 2 or (at your option) any later version (`GPL-2.0-or-later`).
See [LICENSE](LICENSE) for the full text.

Source files carry an SPDX header:

```
SPDX-License-Identifier: GPL-2.0-or-later
```
