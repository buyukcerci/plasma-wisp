# Preview without Plasma

`preview.py` runs the plasmoid's QML (`package/contents/ui`) outside Plasma,
to see and check the wisp while developing:

- `stubs/` holds small QML stand-ins for the modules that only exist inside
  a Plasma session: Plasma's MPRIS model, its task model, Kirigami's
  `ImageColors`, and the plasmoid's own C++ `InputRegion`.
- A pretend player (`FakePlayer` in `preview.py`) plays, pauses and stops.
- The layer-shell lines are left out, so the wisp opens as a plain window.

It goes through idle, hover, playing, expanded, paused and stopped, saves a
picture of each state, and checks the input area, the buttons, the click
that raises the player, the cover color, and that nothing repaints while
the wisp rests.

```sh
pip install PySide6
python3 tests/preview/preview.py /tmp/wisp-preview
# with no display:
xvfb-run -a python3 tests/preview/preview.py /tmp/wisp-preview
```

The stand-ins only mimic the parts of each module that the wisp uses, so a
passing preview does not replace a try in a real Plasma session.
