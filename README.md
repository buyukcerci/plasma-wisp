# Plasma Wisp

A floating, light-wisp activity indicator for KDE Plasma 6.

Plasma Wisp sits near the top center of the screen and shows what is going on
in the background while windows are minimized or out of sight. Its look is a
wisp of light:

- **Idle:** a thin, softly glowing line at the top edge. No animation runs
  while idle, so it costs no GPU time.
- **Active:** the line grows into a capsule of glass. The line itself
  stays on as a bright seam along the capsule's edge by the screen edge,
  tints the glass near it, and the glow spreads evenly round the capsule,
  so the capsule floats in the same light as the line.
- **Progress:** a trail of light travels around the capsule's edge as far as
  the task has progressed.
- **Color:** taken from the playing track's cover art or the system accent
  color.
- **Light and dark:** by default it follows the Plasma color scheme. Dark
  is dark glass with light text and a softened line that does not glare on
  a dark screen; light is frosted white glass with dark text, and a deeper
  shade of the accent for the line and glow, so they still show on a light
  wallpaper.
- **Alerts:** a short shimmer or breathing pulse, then back to rest.

Interaction:

- **Collapsed:** a compact capsule with an icon and a thin progress line when
  something is active (music playing, a file copy, a download).
- **Hover:** the capsule grows to show more detail: titles, percentages, time
  remaining, and a list when several things are running.
- **Click:** raises the window that owns the activity, or opens what it is
  about: the folder a copy goes to, a meeting, a mail.

## Activity sources

| Source | What it shows |
| --- | --- |
| MPRIS | Now playing, play/pause, next/previous |
| KDE jobs (Plasma's notification model) | File copies and other KDE job progress, with pause and cancel |
| Unity LauncherEntry | App progress, such as a browser's downloads |
| Notifications | A short glow and a short summary when a notification pops up |
| Task manager | Mapping an activity to its window and raising it |
| Plasma's calendar plugins (PIM Events) | The next calendar event, from the calendars of KDE's PIM apps (off by default) |

## Status

The wisp floats at the top center of the screen, never takes keyboard
focus, and only its own shape takes clicks: anywhere else they go to the
windows below.

- **Idle:** a thin, glowing line in the system accent color, flat at the
  screen edge, that widens a little on hover. Nothing animates.
- **Music (MPRIS):** when a player plays or is paused, the line grows into a
  capsule with the cover, the title, a small bar meter and play/pause.
  Hovering expands it with the artist, the player, the track's progress and
  previous/next. Clicking the capsule brings the player's window to the
  front; when the player has several windows, as a browser can, it is the
  one whose title shows the track, or else the last one seen showing it.
  With [Plasma Browser Integration](#switching-to-the-playing-browser-tab),
  a browser also switches to the tab that plays.
  The accent color comes from the cover art. When the music stops, the
  capsule turns back into the line.
- **File copies and other KDE jobs:** a copy or move in Dolphin (any job
  that Plasma's Notifications widget shows) turns the line into a capsule
  with the job and its percent, and a trail of light runs around the edge
  as far as the job has come. Hovering shows the amounts, the speed, the
  time left, and pause and cancel where the job allows them. Clicking opens
  the folder the files go to. A finished job shows "Done" with a full trail
  for a few seconds; a cancelled one just goes.
- **Downloads:** apps that report progress the way Plasma's task manager
  shows it on their button (the Unity Launcher API), such as Chromium-based
  browsers, show as "Downloading" with their progress. Clicking raises the
  app's window.
- **Several at once:** with music and a job, the music capsule carries a
  small chip with the newest job's percent, and the trail shows the jobs'
  progress. Hovering lists everything, three rows at most, each with its
  own buttons and click.
- **Notifications:** a notification that pops up makes the wisp glow and
  breathe twice, and the capsule shows a short summary for 5 seconds: the
  notification's icon (else its app's), its title, the app's name and the
  start of its text on one line, cut to fit. Music and jobs carry on
  underneath and come back after it. Hovering the summary keeps it up;
  clicking it brings the app's window forward. While you hover the open
  capsule (the music controls), a notification only glows, so the controls
  stay put. It follows the Notifications widget's own popup rules, so Do
  Not Disturb (critical ones still show), blocked apps and low-priority
  settings are respected. Plasma's own popup still shows the whole
  notification.
- **Calendar (off by default):** a few minutes before an event, the line
  turns into a capsule with a calendar mark, its title, how long until it
  starts and a camera button when it has a video meeting link (Google
  Meet, Zoom, Teams, Webex, Jitsi, Whereby). Hovering shows its time, the
  meeting service, the event after it, a **Join** button and a button that
  hides it. With music, the countdown is the capsule's chip; with a job and
  no music, the capsule shows the event and the job's trail runs round it.
  Hovering then lists the event first, with the same two buttons. To-dos
  don't show. See [Calendar and mail](#calendar-and-mail).
- **New mail:** a mail notification shows its sender and subject with an
  envelope, and how many mails came since you last clicked one ("3 new").
  Clicking does what clicking the notification's popup does, which opens
  the mail, and brings KMail or the browser forward.

- **Over windows:** when a window reaches under the wisp, such as a
  maximized browser or terminal with its tabs along the top, the wisp steps
  aside: it stays the slim line at the screen edge, which every click goes
  through, so the tabs under it can be clicked. With music and jobs it stays
  the line too, which then [tells how they stand](#what-the-line-tells). It
  comes out as the capsule for a few seconds when something happens (a new
  track, play or pause, a job that starts or ends, a calendar event that
  comes up or starts, a notification's summary), and hovering it then keeps
  it out. A keyboard shortcut brings it out at any time and puts it back
  (**Configure Plasma Wisp… > Keyboard Shortcuts**). It can instead make room for itself as a panel does, or stay
  over the windows. Windows on other screens, desktops or activities,
  minimized ones and ones lower down don't count.

- **Settings:** where the wisp sits, its size, the idle line, light or
  dark, the glow, the accent color and what it shows can all be changed, and the wisp
  follows right away. See [Settings](#settings).

The player shown is the one Plasma's Media Player widget picks when set to
choose automatically: the one playing, or else the one that played last.
The trail, the bar meter and the glow only animate while something changes:
a paused job, a steady download or a resting line draw nothing new.

Jobs and notifications are read from Plasma's notification server, which
runs in the shell with the Notifications widget (in the system tray). With
that widget removed, the wisp shows neither.

- [docs/feasibility.md](docs/feasibility.md): feasibility study of the
  floating (non-panel) indicator on Plasma 6 Wayland and the proposed
  architecture.
- [docs/mockup/](docs/mockup/): the interactive look-and-feel mockup. Open
  `docs/mockup/index.html` in a browser.
- [docs/performance.md](docs/performance.md): what the wisp costs in each
  state, and how to measure it in your own session.

### What the line tells

While the wisp is the line, the line itself shows what goes on and what you
missed. None of it moves for longer than 0.3 seconds at a time.

| The line | Means |
| --- | --- |
| Fills from the left, with a bright head | A copy, a download or another job, as far as it has come (several: their average). Dimmer while paused. Without a known percentage only the head and a faint track show. |
| An orange bar that shortens from both sides | A calendar event is coming up; it is full when the event first shows (10 minutes before, by default) and shorter each minute. |
| Two short parts with a gap | Music is paused. It goes back to the usual line after the time set for paused media. |
| A full green bar | A job is done. |
| A red bar that breaks off | A job failed, about where it breaks off. |
| Dots at its end | Notifications you missed: one each up to three, with more the last dot is longer. Never whose they are. |

The first three show under a window; on the free desktop the capsule is out
then. The green or red bar and the dots stay, on the desktop too, until you
look: hover the capsule while it shows them, hover the line later, or press
the wisp's keyboard shortcut. That brings out the newest notification with
how many there were, then the job. Dots also go when you close a notification
or its popup in Plasma, or have looked through Plasma's notification history.
They need the notification summary to be on. When several apply, a running
job shows first, then a failed one, a meeting, a finished job and paused
music.

## Building and trying it

### Requirements

- Plasma 6.6 or newer on Wayland
- CMake 3.22 or newer, a C++ compiler, gettext
- Extra CMake Modules (ECM), libplasma 6, KDE Frameworks 6.8 or newer: KI18n,
  KIO and KService development files
- Qt 6.6 or newer: Qt Declarative (Quick, QML) development files
- At runtime: layer-shell-qt (QML module `org.kde.layershell`), Kirigami,
  KWindowSystem, KCMUtils and KDeclarative (for the settings page), and
  Plasma's own MPRIS, task, notification and calendar models (part of
  plasma-workspace, which every Plasma desktop has)

Package names differ between distributions. For example:

```sh
# Arch Linux
sudo pacman -S --needed base-devel cmake extra-cmake-modules qt6-declarative libplasma ki18n kio kservice layer-shell-qt kirigami kwindowsystem kcmutils kdeclarative

# Fedora
sudo dnf install cmake gcc-c++ gettext extra-cmake-modules qt6-qtdeclarative-devel libplasma-devel kf6-ki18n-devel kf6-kio-devel kf6-kservice-devel layer-shell-qt kf6-kirigami kf6-kwindowsystem kf6-kcmutils kf6-kdeclarative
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
5. Copy a large file or folder in Dolphin. A trail of light runs around the
   capsule; hover it for the speed, the time left, pause and cancel.
6. Download something in the browser. It shows as "Downloading".
7. Send a test notification; the wisp glows and shows a short summary:

   ```sh
   notify-send "Test" "Hello"
   ```

The widget itself only hosts the wisp, so it stays out of sight: on the
desktop it draws nothing, and in a panel it is hidden. To
move or remove it, enter edit mode (right-click the desktop, **Enter Edit
Mode**), where its icon shows again.

For now the wisp appears on the primary screen only (it follows when another
one becomes the primary), and each added widget opens its own wisp, so add it
once.

### Settings

There are two ways to open the settings:

- Right-click the wisp itself (the line or the capsule).
- Or enter edit mode (right-click the desktop, **Enter Edit Mode**),
  right-click the widget's icon and choose **Configure Plasma Wisp…**

Changes take effect as soon as you press **Apply** or **OK**; there is no
need to restart the shell.

| Setting | Default | What it does |
| --- | --- | --- |
| Position | Top center | Top center, top left, top right or bottom center. At the bottom the capsule grows upward. |
| Capsule's distance from the edge | 10 px | How far the capsule sits from the screen edge. The line always lies flat at the edge. |
| Over windows | Step aside | When a window's tabs or title bar lie under the wisp: **Step aside** (a slim line that clicks go through, coming out briefly when something happens or on its keyboard shortcut), **Make room** (maximized windows start below the capsule, as with a panel; at the top or bottom center only, in a corner it steps aside), or **Stay on top** (covers them, as before). |
| Full screen | On | Fades the wisp out, and lets every click through, while a full-screen window (a video, a game) is active on its screen. |
| Capsule size | 100 % | Scales the capsule and everything in it, 50 % to 200 %. |
| Line length, thickness | 160 px, 2 px | The line's size on screen, whatever the capsule size. With a window under it, it is 2 px thick at most. |
| When idle | Line shown | Hide the line: nothing shows until something happens, and the top of the screen takes no clicks. A notification shows the line for the length of its glow, or its summary while that shows. [What you missed](#what-the-line-tells) brings the line back until you look. |
| Theme | Automatic | Light or dark. Automatic follows the Plasma color scheme (as the Plasma style shows it, so the wisp matches the panel) and switches when the scheme does. |
| Glow | 100 % | How strong the glows are, from off to 150 %. |
| Accent color | From the cover art | The cover art's color (else the system accent), always the system accent, or a color of your own. |
| Show | All | Music and videos, file copies and other jobs, downloads and app progress, the notification glow, the notification summary; each can be turned off. |
| Summary stays for | 5 seconds | How long a notification's summary stays in the capsule, 1 to 30 seconds. Hovering it keeps it longer. |
| Calendar | Off | Shows the next event from the calendars ticked on the **Calendars** page, this many minutes before it starts (1 to 60, 10 by default). Needs kdepim-addons. |
| Mail | On | Shows mail notifications as mail: sender, subject and how many came. Off, they show as any other notification does. Needs the notification summary. |
| Paused media | Goes after 2 minutes | How long paused music or video keeps the capsule up before the wisp goes back to the line. Browsers keep a paused player around after a video ends; this lets it go. Playing again brings it back. |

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

### Tests

- `tests/unit/` checks the text and calendar helpers (`format.js`,
  `events.js`), the C++ module, that every setting is declared, used and
  offered, that every text is translated, that the C++ module links to none
  of Plasma's libraries (it would need a rebuild after some Plasma updates),
  and that the version is the same in every file. Run them with
  `ctest --test-dir build` after building.
- `tests/preview/` runs the wisp's QML against small stand-ins for Plasma's
  modules and a pretend player, saves a picture of each state and checks
  the behavior. See [tests/preview/README.md](tests/preview/README.md).
- `tests/integration/` runs it with Plasma's real modules in a nested KWin:
  real windows, real players over D-Bus, real covers. See
  [tests/integration/README.md](tests/integration/README.md).

GitHub runs all three on every push and pull request.

### Translations

The wisp speaks English and Turkish, and follows Plasma's language. Each
language is one file, `po/<language>/*.po`; the texts in the code are the
English ones. To add a language, say German:

```sh
name=plasma_applet_io.github.buyukcerci.plasmawisp
mkdir po/de
msginit -l de -i po/$name.pot -o po/de/$name.po
```

Translate that file (with Lokalize or Poedit, for example), add
`Description[de]` to `package/metadata.json`, then build and install. After
changing texts in the code, run `po/update.sh`, which brings all the files up
to date, and fill in what is new; a unit test tells what is missing.

### Debugging

Errors from the widget show up in the shell's log:

```sh
journalctl --user -f -u plasma-plasmashell.service
```

## Target

- KDE Plasma 6.6 or newer on Wayland (primary)
- Qt 6, KDE Frameworks 6

## License

Plasma Wisp is free software, licensed under the GNU General Public License,
version 2 or (at your option) any later version (`GPL-2.0-or-later`).
See [LICENSE](LICENSE) for the full text.

Source files carry an SPDX header:

```
SPDX-License-Identifier: GPL-2.0-or-later
```

## Switching to the playing browser tab

Clicking the music capsule always brings the right browser window forward.
To have the browser also switch to the tab that plays, Plasma Browser
Integration has to be set up; without it, the wisp works as before.

1. Install the host: `sudo pacman -S plasma-browser-integration` (on Arch
   and CachyOS; many Plasma installs have it already).
2. Add the **Plasma Integration** extension by KDE from the Chrome Web Store
   (Chrome, Chromium, Brave, Edge, Vivaldi) or from Firefox's add-ons site.
3. Restart the browser once. The extension's icon should not show an error.

The extension then gives the browser's media its own player in Plasma,
which can bring its tab to the front. The wisp asks it to, then raises the
window as soon as its title shows the track (half a second at most). It
listens for changes and does nothing while the capsule is not clicked.

If the extension says that it can't connect to the native host, the
browser reads its native messaging folder elsewhere. Copy the host's
manifest into the browser's own folder, for Brave:

```sh
mkdir -p ~/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts
cp /etc/opt/chrome/native-messaging-hosts/org.kde.plasma.browser_integration.json \
   ~/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts/
```

## Calendar and mail

The wisp never signs in to Google or anywhere else and keeps no passwords
or tokens. It reads the calendars KDE's PIM apps already sync, the same way
the Digital Clock's agenda does, and it shows mail from the notifications
your mail app or browser already sends.

Why not connect to Google directly: Gmail's read scopes are "restricted",
so an app that reads mail itself needs Google's verification and a yearly
paid security assessment, and a desktop widget would have to ship its own
OAuth client. KDE's PIM storage (Akonadi) already holds the account, and
works for Nextcloud and other calendars too.

### Calendar

1. Install the PIM parts: `sudo pacman -S --needed kdepim-addons kdepim-runtime merkuro`
   (KOrganizer instead of Merkuro works too).
2. Open **Merkuro Calendar**, then **Settings → Accounts → Add Account**,
   choose **Google Groupware** and sign in to Google in the window that
   opens. Wait until the calendars show in Merkuro.
3. In Wisp's settings, open the **Calendars** page and tick the calendars
   to show. The Digital Clock shares this list.
4. On the **General** page, under **Calendar and mail**, tick **Show the
   next event before it starts** and pick how many minutes before.

While it is off, the calendar plugin is not loaded. While it is on, one
timer wakes when the countdown's minute changes or an event comes or goes,
and the plugin tells the wisp when events change; nothing polls.

A Google Meet link that Google Calendar adds by itself is not in the
event's text that the plugin passes on, so the camera button only shows
when the link is in the event's description or title, as Zoom, Teams and
most invitations put it. Merkuro and KOrganizer reminders still pop up as
notifications and show in the summary with a calendar mark.

### Mail

Either of these works; **Show new mail with its sender and subject** is on
by default:

- **KMail:** add the Gmail account in KMail. KDE's new mail notifier then
  sends a notification with the sender, subject and folder. Clicking the
  wisp opens KMail, and starts it if it isn't running. To have the click
  open that mail itself, turn on **Show Action Buttons** in KMail under
  Settings → Configure KMail → Accounts → Receiving → Other Actions… The
  click then does what the notification's "Show mail" button does, also
  after Plasma's popup is gone. When several mails arrive at once, KMail
  sends one notification for all of them, and the click opens KMail. The
  settings page warns while that KMail setting is off.
- **Gmail in the browser:** allow notifications for mail.google.com in the
  browser, and turn on desktop notifications in Gmail's settings. The tab
  must be open. Clicking the wisp opens the mail in that tab. Firefox
  doesn't tell Plasma which site a notification comes from, so there it
  shows as any other notification does; Chrome, Chromium, Brave, Edge and
  Vivaldi do.

The count is the number of new mails since you last clicked one (it resets
after 30 minutes), not the unread count of the inbox, which would need the
wisp to read the mailbox. When a notification doesn't make clear how many
mails it is about, no number shows until the count starts again.
