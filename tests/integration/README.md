# Tests against real KDE parts

`run.sh` starts a nested KWin with no screen (`kwin_wayland --virtual`) on
its own session bus and runs the wisp there with Plasma's real modules:
the MPRIS model, the task model, Kirigami's `ImageColors` and the
plasmoid's own C++ module. `realkde.py` then:

- plays tracks from pretend players over D-Bus (`fake_player.py`), with
  covers from a file, from a web address, arriving after the title, and
  from a browser with Plasma's browser integration, and checks the cover
  drawn in the capsule;
- opens a window (`test_window.py`) and has KWin maximize, minimize,
  restore, move it between desktops, show the desktop and close it,
  checking that the wisp tucks away and comes back as the line.

The color taken from the cover is checked only where grabbing a picture of
an item works, which is how Kirigami reads the cover. In GitHub's
container (no GPU) it doesn't, so there the preview checks the colors.

A check that fails because of a known open bug is listed in `KNOWN` in
`realkde.py`: it is reported but does not fail the run.

It needs Plasma 6 installed and the plasmoid built and installed. GitHub
runs it in an Arch Linux container on every push and pull request
(`.github/workflows/tests.yml`).

```sh
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build && sudo cmake --install build
tests/integration/run.sh /tmp/wisp-realkde
```

Not covered here: plasmashell itself (the widget's config and panel
placement), real apps such as Brave or Spotify, a real GPU, and the real
notification server.
