# Look-and-feel mockup

`index.html` is the approved interactive mockup of the wisp's look. It is a
single self-contained page: open it in any modern browser. No build step or
server is needed (it loads Noto Sans from Google Fonts and falls back to the
system font when offline).

What it shows:

- **Idle:** a thin, still line of light at the top center. Nothing animates.
- **Music playing:** the line grows into a capsule of dark glass with the
  title and play/pause. The line stays on as a bright seam along the
  capsule's top edge, the glass is tinted by its light, and the glow spreads
  evenly round the capsule, so it floats like the line.
- **File copy:** a trail of light travels around the capsule's edge as the
  copy progresses.
- **Music and copy:** two activities at once; hovering lists both.
- **Hover** expands the capsule, **click** shows which window would be raised,
  and **Send a notification** plays the short shimmer.
- **Accent color:** the system accent or a color picked from album art.

The "Nothing animating / Animating" box lists what would be running at that
moment, to keep the rule visible that the idle wisp costs no GPU time.

This is a design reference, not part of the plasmoid. Timings, sizes and
colors here are the starting point for the QML implementation.
