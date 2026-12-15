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

The wisp floats at the top center of the screen, never takes keyboard
focus, and only its own shape takes clicks: anywhere else they go to the
windows below.

- **Idle:** a thin, glowing line in the system accent color that widens a
  little on hover. Nothing animates.
- **Music (MPRIS):** when a player plays or is paused, the line curls into a
  capsule with the cover, the title, a small bar meter and play/pause.
  Hovering expands it with the artist, the player, the track's progress and
  previous/next. Clicking the capsule brings the player's window to the
  front; when the player has several windows, as a browser can, it is the
  one whose title shows the track, or else the last one seen showing it.
  The accent color comes from the cover art. When the music stops, the
  capsule turns back into the line.

The player shown is the one Plasma's Media Player widget picks when set to
choose automatically: the one playing, or else the one that played last.
File copies, downloads and notifications are not connected yet.

- [docs/feasibility.md](docs/feasibility.md): feasibility study of the
  floating (non-panel) indicator on Plasma 6 Wayland and the proposed
  architecture.
- [docs/mockup/](docs/mockup/): the interactive look-and-feel mockup. Open
  `docs/mockup/index.html` in a browser.

## Building and trying it

### Requirements

- Plasma 6 on Wayland
- CMake 3.22 or newer, a C++ compiler
- Extra CMake Modules (ECM) and libplasma 6 development files
- Qt 6.6 or newer: Qt Declarative (Quick, QML) development files
- At runtime: layer-shell-qt (QML module `org.kde.layershell`), Kirigami,
  and Plasma's own MPRIS and task models (part of plasma-workspace, which
  every Plasma desktop has)

Package names differ between distributions. For example:

```sh
# Arch Linux
sudo pacman -S --needed base-devel cmake extra-cmake-modules qt6-declarative libplasma layer-shell-qt kirigami

# Fedora
sudo dnf install cmake gcc-c++ extra-cmake-modules qt6-qtdeclarative-devel libplasma-devel layer-shell-qt kf6-kirigami
```

CMake lists anything missing in its summary at the end of the configure step.

### Build and install

The plasmoid comes with a small C++ QML module, so it is installed system-wide
where `plasmashell` can find it:

```sh
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build build
sudo cmake --install build
```

Restart Plasma's shell so it picks up the new QML module:

```sh
systemctl --user restart plasma-plasmashell.service
```

### Try it

1. Right-click the desktop or a panel and choose **Add Widgets…**
2. Search for **Plasma Wisp** and drag it onto the desktop or a panel.
3. A thin line of light appears at the top center of the screen. Hover it to
   see it widen; clicks next to it go to the window underneath.
4. Play something (in Elisa, Spotify, or a video in the browser). The line
   turns into the music capsule; hover it for the controls, click it to
   bring the player forward.

The widget itself only hosts the wisp, so it stays out of sight: on the
desktop it draws nothing, and in a panel or the system tray it is hidden. To
move or remove it, enter edit mode (right-click the desktop, **Enter Edit
Mode**), where its icon shows again.

For now the wisp appears on the primary screen only, and each added widget
opens its own wisp, so add it once.

### Update

After pulling new changes, rebuild, reinstall and restart the shell:

```sh
git pull
cmake --build build
sudo cmake --install build
systemctl --user restart plasma-plasmashell.service
```

To try it without adding it to your desktop, run it in its own window with
`plasmoidviewer` (from the `plasma-sdk` package):

```sh
plasmoidviewer -a io.github.buyukcerci.plasmawisp
```

### Uninstall

```sh
sudo cmake --build build --target uninstall
```

### Preview without Plasma

`tests/preview/` runs the wisp's QML against small stand-ins for Plasma's
modules and a pretend player, saves a picture of each state and checks the
behavior. See [tests/preview/README.md](tests/preview/README.md).

### Debugging

Errors from the widget show up in the shell's log:

```sh
journalctl --user -f -u plasma-plasmashell.service
```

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
