# Plasma Wisp

[Installation](docs/install.md) · [Usage](docs/usage.md) · [Settings](docs/settings.md) · [Browser tabs](docs/browser-tabs.md) · [Calendar and mail](docs/calendar-and-mail.md) · [Development](docs/development.md)

A floating, light-wisp activity indicator for KDE Plasma 6.

Plasma Wisp is a thin line of light at the top center of the screen. When
something goes on in the background, the line grows into a small glass
capsule that shows it, also while its window is minimized or out of sight.
When it is over, the capsule turns back into the line.

## What it shows

- **Music and videos:** the cover, the title and play/pause.
- **File copies and other KDE jobs:** a trail of light runs around the
  capsule as far as the job has come.
- **Downloads:** the progress that browsers and other apps show on their task
  manager button.
- **Notifications and new mail:** a short glow and a short summary.
- **Calendar events:** the next one, a few minutes before it starts (off by
  default).

**Hover** the capsule for details and buttons, **click** it to go to the
window, folder, mail or meeting behind it, and **right-click** it for the
settings.

When a window reaches under it, such as a maximized browser, the wisp steps
aside: it stays a slim line that clicks go through, and
[the line itself tells](docs/usage.md#what-the-line-tells) how things stand.
At rest nothing animates, so it costs no GPU time.

## Install

Plasma Wisp needs Plasma 6.6 or newer on Wayland. Install the
[packages it is built with](docs/install.md#requirements), then:

```sh
git clone https://github.com/buyukcerci/plasma-wisp.git
cd plasma-wisp
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build build
sudo cmake --install build
systemctl --user restart plasma-plasmashell.service
```

Right-click the desktop, choose **Add Widgets…**, search for **Plasma Wisp**
and drag it onto the desktop. The line of light appears at the top of the
screen.

## Documentation

| Page | What it covers |
| --- | --- |
| [Installation](docs/install.md) | Required packages, first try, update, uninstall |
| [Usage](docs/usage.md) | What each activity shows, how the wisp behaves over windows, what the line tells |
| [Settings](docs/settings.md) | Every setting and its default |
| [Browser tabs](docs/browser-tabs.md) | Making a click switch to the tab that plays |
| [Calendar and mail](docs/calendar-and-mail.md) | Setting up calendar events and mail notices |
| [Development](docs/development.md) | Tests, translations, debugging, design notes |

## License

Plasma Wisp is free software, licensed under the GNU General Public License,
version 2 or (at your option) any later version (`GPL-2.0-or-later`).
See [LICENSE](LICENSE) for the full text.
