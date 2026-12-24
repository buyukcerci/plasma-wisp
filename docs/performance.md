# Performance

What the wisp costs, and how to measure it on a real Plasma session.

## What costs what

| State | Redraws | Notes |
|---|---|---|
| Idle line | none | The glows are static layers; nothing runs. |
| Tucked under a window | none | The slim line, also while music plays or is paused. |
| Tucked, a job's progress changes | for 0.3 s after each change | The line fills to the new length. |
| Tucked, a meeting comes up | for 0.3 s once a minute | The line gets shorter. |
| Dots for missed notifications, a finished or failed job | for 0.3 s as they come and go | They stay without moving. |
| Music paused or stopped | none | |
| Music playing, capsule | 30 a second | The bar meter steps 30 times a second (`EqBars.qml`), whatever the screen's refresh rate. |
| Music playing, expanded | 30 a second | The same meter, and the track position once a second. |
| Job, no progress change | none | |
| Job, progress changes | for 0.3 s after each change | The trail eases to the new length. |
| Notification | for 2.4 s | The glow and shimmer, then nothing while the summary stays. |
| Changing shape (hover, music starts) | for about 0.5 s | The glows render again while the shape moves. |
| Hidden over a full-screen window | none | KWin keeps an active full-screen window above the wisp's layer, so games and videos are not composited with it. |

Polling: none. The sources listen to Plasma's models (MPRIS, task manager,
notifications) and to D-Bus signals (Unity launcher progress). The task
manager is looked at again only when something changes there: while music
plays, a window's title, app or process, to know the player's window; and
in any case the active window, and windows that open, close, are minimized
or go full screen, to know whether one covers the wisp. With **Over
windows** set to step aside, that includes each step of a window being moved
or resized; the wisp only draws when the answer changes. With calendar events
on, one timer waits for the next change, and the system tells when its clock
was set or it woke from sleep.

Measured in the preview (`tests/preview`, Xvfb, software rendering), the
wisp's QML adds about 20 to 40 MB to the process, and it stays flat over 40
rounds of tracks, hovers, jobs and notifications.

## Measuring on your machine

Each step compares the same moment with and without the cost: music playing
against music paused, or the wisp against no wisp.

**CPU of plasmashell** (the wisp runs inside it):

```sh
top -d 2 -p "$(pidof plasmashell)"
```

Watch `%CPU` for half a minute with music paused, then playing with the
capsule collapsed. The difference is the wisp's meter; expect it to be small,
a few percent of one core at most. With music paused or nothing playing, the
wisp should add nothing at all.

**Memory of plasmashell:**

```sh
grep VmRSS /proc/"$(pidof plasmashell)"/status
```

Note it, remove the widget, restart plasmashell
(`systemctl --user restart plasma-plasmashell.service`), and note it again.

**What gets repainted:** KWin's Show Paint effect tints every area that is
drawn again.

```sh
busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects toggleEffect s showpaint
```

Run it again to turn it off. At rest the wisp should not flash at all;
with music playing only its area flashes, steadily.

**Frames per second of the wisp's window:**

```sh
systemctl --user stop plasma-plasmashell.service
QSG_RENDER_TIMING=1 plasmashell 2>&1 | grep --line-buffered 'frame rendered'
```

Each line is one frame of one plasmashell window; the window's address comes
first. With music playing, the wisp's window shows about 30 lines a second;
at rest, none. Press Ctrl+C, then bring the shell back:

```sh
systemctl --user start plasma-plasmashell.service
```

**GPU load:** with `amdgpu_top` or `radeontop` installed, watch the graphics
(GFX) load with music paused and then playing. The difference should be
within the normal flicker of the numbers.
