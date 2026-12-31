[Plasma Wisp](../README.md) · [Installation](install.md) · **Usage** · [Settings](settings.md) · [Browser tabs](browser-tabs.md) · [Calendar and mail](calendar-and-mail.md) · [Development](development.md)

# Usage

The wisp floats at the top center of the screen. It never takes keyboard
focus, and only its own shape takes clicks: anywhere else they go to the
windows below.

## How it looks

- **Idle:** a thin, softly glowing line, flat at the screen edge. It widens a
  little when you hover it.
- **Active:** the line grows into a capsule of glass with an icon or a cover.
  The line stays on as a bright seam along the capsule's edge by the screen
  edge and tints the glass near it. The glow spreads evenly round the
  capsule, so it floats in the same light as the line.
- **Progress:** a trail of light runs around the capsule's edge as far as the
  task has come.
- **Alerts:** a short shimmer and a glow that breathes twice, then back to
  rest.

The color comes from the playing track's cover art, or else is the system
accent color.

By default the wisp is light or dark as the Plasma color scheme is. Dark is
dark glass with light text, and a softened line that does not glare on a dark
screen. Light is frosted white glass with dark text, and a deeper shade of the
accent for the line and glow, so they still show on a light wallpaper.

The trail, the bar meter and the glow only animate while something changes. A
resting line, a paused job or a steady download draws nothing new; see
[Performance](performance.md) for what each state costs.

All of this can be changed in the [settings](settings.md).

## Hover, click, right-click

- **Hover:** the capsule grows to show more: titles, percentages, the time
  left, and a list when several things are running.
- **Click:** raises the window that owns the activity, or opens what it is
  about: the folder a copy goes to, a meeting, a mail.
- **Right-click:** opens the settings.

## What it shows

### Music and videos

When a player plays or is paused, the capsule shows the cover, the title, a
small bar meter and play/pause. Hovering adds the artist, the player, the
track's progress and previous/next. When the music stops, the capsule turns
back into the line; paused, it does so after
[two minutes](settings.md#activity).

The player shown is the one Plasma's Media Player widget picks when set to
choose automatically: the one playing, or else the one that played last.

Clicking the capsule brings the player's window to the front. When the player
has several windows, as a browser can, it is the one whose title shows the
track, or else the last one seen showing it. A browser can also switch to the
tab that plays: see [Browser tabs](browser-tabs.md).

### File copies and other KDE jobs

A copy or move in Dolphin, or any other job that Plasma's Notifications widget
shows, appears with its percent and the trail of light. Hovering shows the
amounts, the speed, the time left, and pause and cancel where the job allows
them.

Clicking opens the folder the files go to. When that folder is not on this
computer, or the job has none, clicking raises the app's window instead.

A finished job shows "Done" with a full trail for a few seconds, a failed one
"Failed". A cancelled one just goes.

### Downloads

Apps that show their progress on their task manager button (over the Unity
Launcher API) appear too. Chromium-based browsers do this for downloads, which
show as "Downloading". Clicking raises the app's window.

### Notifications

A notification that pops up makes the wisp glow, and the capsule shows a short
summary for 5 seconds: the notification's icon (else its app's), its title,
the app's name and the start of its text on one line, cut to fit. Music and
jobs carry on underneath and come back after it.

- Hovering the summary keeps it up.
- Clicking it brings the app's window forward.
- While you hover the open capsule, to use the music controls for example, a
  notification only glows, so the controls stay put.

The wisp follows the popup rules of Plasma's Notifications widget, so Do Not
Disturb (critical ones still show), blocked apps and low-priority settings are
respected. Plasma's own popup still shows the whole notification.

### New mail

A mail notification shows its sender and subject with an envelope, and how
many mails came since you last clicked one ("3 new"). Clicking does what
clicking the notification's popup does, which opens the mail, and brings the
mail app or the browser forward. See [Mail](calendar-and-mail.md#mail) for the
apps this works with.

### Calendar events

Off by default; [Calendar](calendar-and-mail.md#calendar) tells how to set it
up.

A few minutes before an event, the capsule shows a calendar mark, the event's
title, how long until it starts, and a camera button when it has a video
meeting link (Google Meet, Zoom, Teams, Webex, Jitsi, Whereby). Hovering shows
its time, the meeting service, the event after it, a **Join** button and a
button that hides it. The event goes 5 minutes after it started, or when it
ends if that is sooner.

To-dos and all-day events don't show.

### Several at once

- **Music and a job:** the music capsule carries a small chip with the newest
  job's percent, and the trail shows the jobs' progress.
- **Music and an event:** the chip is the event's countdown.
- **A job and an event, no music:** the capsule shows the event, and the job's
  trail runs round it.

Hovering lists everything, three rows at most, each with its own buttons and
click. An event comes first, with the same two buttons.

## Over windows

When a window reaches under the wisp, such as a maximized browser or terminal
with its tabs along the top, the wisp steps aside. It stays the slim line at
the screen edge, also with music and jobs, and every click goes through it, so
the tabs under it can be clicked.

It comes out as the capsule for a few seconds when something happens: a new
track, play or pause, a job that starts or ends, a calendar event that comes
up or starts, a notification's summary. Hovering it then keeps it out.

A keyboard shortcut brings it out at any time and puts it back. Set one under
**Configure Plasma Wisp… > Keyboard Shortcuts**.

Windows on other screens, desktops or activities, minimized ones and ones
lower down don't count. The wisp can instead make room for itself as a panel
does, or stay over the windows: see
[Over windows](settings.md#over-windows) in the settings.

## What the line tells

While the wisp is the line, the line itself shows what goes on and what you
missed. None of it moves for longer than 0.3 seconds at a time.

| The line | Means |
| --- | --- |
| Fills from the left, with a bright head | A copy, a download or another job, as far as it has come (several: their average). Dimmer while paused. Without a known percentage only the head and a faint track show. |
| An orange bar that shortens from both sides | A calendar event is coming up. It is full when the event first shows (10 minutes before, by default) and shorter each minute. |
| Two short parts with a gap | Music is paused. It goes back to the usual line after the time set for paused media. |
| A full green bar | A job is done. |
| A red bar that breaks off | A job failed, about where it breaks off. |
| Dots at its end | Notifications you missed: one each up to three, with more the last dot is longer. Never whose they are. |

The first three show under a window; on the free desktop the capsule is out
then. When several apply, a running job shows first, then a failed one, a
meeting, a finished job and paused music.

### What you missed

The green or red bar and the dots stay, on the desktop too, until you look.
Any of these counts:

- Hover the capsule while it shows them.
- Hover the line later, on the free desktop. Under a window the line doesn't
  notice the pointer.
- Press the wisp's keyboard shortcut.

The last two bring out the newest notification with how many there were, then
the job.

Dots also go when you close a notification or its popup in Plasma, or have
looked through Plasma's notification history. They need the notification
summary to be on.

## Where it comes from

| Source | What it gives |
| --- | --- |
| MPRIS | What plays, play/pause, previous/next |
| KDE jobs (Plasma's notification model) | File copies and other KDE jobs, with pause and cancel |
| Unity LauncherEntry | App progress, such as a browser's downloads |
| Notifications | The glow and the summary when a notification pops up |
| Task manager | The window an activity belongs to, and raising it |
| Plasma's calendar plugins (PIM Events) | The next calendar event, from the calendars of KDE's PIM apps |

Jobs and notifications are read from Plasma's notification server, which runs
in the shell with the Notifications widget (in the system tray). With that
widget removed, the wisp shows neither.

## More than one screen

For now the wisp appears on the primary screen only, and follows when another
one becomes the primary.
