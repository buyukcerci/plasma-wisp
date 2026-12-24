# Preview without Plasma

`preview.py` runs the plasmoid's QML (`package/contents/ui`) outside Plasma,
to see and check the wisp while developing:

- `stubs/` holds small QML stand-ins for the modules that only exist inside
  a Plasma session: Plasma's MPRIS model, its task and calendar models,
  Kirigami's `ImageColors` and `Icon`, and the plasmoid's own C++ module
  (`InputRegion`, `WindowKeeper`, `ClockWatch`, `LauncherEntries` and so on).
- `notifications_stub.py` stands in for Plasma's notification model
  (`org.kde.notificationmanager`): its jobs, notifications, server and
  settings.
- `i18n_stub.py` stands in for `i18n()` and its relatives: the texts show in
  English, as they are in the code.
- A pretend player (`FakePlayer` in `preview.py`) plays, pauses and stops.
- The layer-shell lines are left out, so the wisp opens as a plain window.

It goes through idle, hover, playing, expanded, paused and stopped, then a
file copy, a download, several at once, finished, failed and cancelled
jobs, notifications with and without Do Not Disturb (the glow, then the
summary alone, over music, hovered and clicked), light and dark mode, and
then every setting changed while it runs (position, size, line, glow,
accent, sources, the pause delay, full-screen windows, right-click), windows
under the wisp, calendar events and mail, and what the line tells under a
window (all of its states side by side in `line-states.png`). It saves a picture of each state,
and checks the input area, the buttons, the click that raises the player or
opens the folder, the cover color, the trail's progress, the glow, and that
nothing repaints while the wisp rests.

Under no display it needs Xvfb (and, for Qt's xcb plugin, libxcb-cursor0).

```sh
pip install PySide6
python3 tests/preview/preview.py /tmp/wisp-preview
# with no display:
xvfb-run -a -s "-screen 0 1920x1080x24" python3 tests/preview/preview.py /tmp/wisp-preview
```

All of it takes several minutes. It has parts that stand on their own
(`media`, `covers`, `browser`, `jobs`, `notices`, `settings`, `looks`,
`windows`, `calendar`, `mail`, `line`); name the ones to run after the folder, and
give each its own display to run them side by side:

```sh
for part in media covers browser jobs notices; do
    xvfb-run -a python3 tests/preview/preview.py /tmp/wisp-preview/$part $part &
    sleep 1 # xvfb-run looks for a free display number
done
wait
```

The size of the screen doesn't matter: it asks the display for it.

The stand-ins only mimic the parts of each module that the wisp uses, so a
passing preview does not replace a try in a real Plasma session.
