# Plasma Island

A floating, island-style activity indicator for KDE Plasma 6.

Plasma Island is a small pill that sits near the top center of the screen and
shows what is going on in the background while windows are minimized or out of
sight:

- **Collapsed:** a compact pill with an icon and a thin progress line when
  something is active (music playing, a file copy, a download).
- **Hover:** the pill grows to show more detail: titles, percentages, time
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
feasibility study of the floating (non-panel) island on Plasma 6 Wayland and
the proposed architecture.

## Target

- KDE Plasma 6 on Wayland (primary)
- Qt 6, KDE Frameworks 6

## License

Plasma Island is free software, licensed under the GNU General Public License,
version 2 or (at your option) any later version (`GPL-2.0-or-later`).
See [LICENSE](LICENSE) for the full text.

Source files carry an SPDX header:

```
SPDX-License-Identifier: GPL-2.0-or-later
```
