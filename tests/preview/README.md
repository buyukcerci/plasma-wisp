# Preview without Plasma

`preview.py` runs the plasmoid's QML (`package/contents/ui`) outside Plasma,
to see and check the wisp while developing:

- `stubs/` holds small QML stand-ins for the modules that only exist inside
  a Plasma session: Plasma's MPRIS model, its task model, Kirigami's
  `ImageColors` and `Icon`, and the plasmoid's own C++ `InputRegion`,
  `ProcessInfo`, `LauncherEntries` and `BrowserPlayer`.
- `notifications_stub.py` stands in for Plasma's notification model
  (`org.kde.notificationmanager`): its jobs, notifications, server and
  settings.
- A pretend player (`FakePlayer` in `preview.py`) plays, pauses and stops.
- The layer-shell lines are left out, so the wisp opens as a plain window.

It goes through idle, hover, playing, expanded, paused and stopped, then a
file copy, a download, several at once, finished, failed and cancelled
jobs, notifications with and without Do Not Disturb (the glow, then the
summary alone, over music, hovered and clicked), light and dark mode, and then every
setting changed while it runs (position, size, line, glow, accent, sources,
the pause delay, full-screen windows, right-click). It saves a picture
of each state, and checks the input area, the buttons, the click that
raises the player or opens the folder, the cover color, the trail's
progress, the glow, and that nothing repaints while the wisp rests.

Under no display it needs Xvfb (and, for Qt's xcb plugin, libxcb-cursor0).

```sh
pip install PySide6
python3 tests/preview/preview.py /tmp/wisp-preview
# with no display:
xvfb-run -a -s "-screen 0 1920x1080x24" python3 tests/preview/preview.py /tmp/wisp-preview
```

The stand-ins only mimic the parts of each module that the wisp uses, so a
passing preview does not replace a try in a real Plasma session.
