[Plasma Wisp](../README.md) · [Installation](install.md) · [Usage](usage.md) · [Settings](settings.md) · [Browser tabs](browser-tabs.md) · [Calendar and mail](calendar-and-mail.md) · **Development**

# Development

[Installation](install.md) tells how to build the wisp. The rest is here.

## Running it in a window

To try the installed wisp without adding it to your desktop, run it in its own
window with `plasmoidviewer` (from the `plasma-sdk` package):

```sh
plasmoidviewer -a io.github.buyukcerci.plasmawisp
```

## Tests

- **`tests/unit/`** checks the text and calendar helpers (`format.js`,
  `events.js`) and the C++ module, and that:
  - every setting is declared, used and offered,
  - every text is translated,
  - the C++ module links to none of Plasma's libraries (it would need a
    rebuild after some Plasma updates),
  - the version is the same in every file.

  Run them with `ctest --test-dir build` after building.
- **`tests/preview/`** runs the wisp's QML against small stand-ins for
  Plasma's modules and a pretend player, saves a picture of each state and
  checks the behavior. See
  [tests/preview/README.md](../tests/preview/README.md).
- **`tests/integration/`** runs it with Plasma's real modules in a nested
  KWin: real windows, real players over D-Bus, real covers. See
  [tests/integration/README.md](../tests/integration/README.md).

GitHub runs all three on every push and pull request.

## Debugging

Errors from the widget show up in the shell's log:

```sh
journalctl --user -f -u plasma-plasmashell.service
```

The wisp's own lines there begin with `plasma-wisp:`. They tell which player
and cover it shows, and which window it steps aside for.

## Translations

The wisp speaks English and Turkish, and follows Plasma's language. Each
language is one file, `po/<language>/*.po`; the texts in the code are the
English ones. To add a language, say German:

```sh
name=plasma_applet_io.github.buyukcerci.plasmawisp
mkdir po/de
msginit -l de -i po/$name.pot -o po/de/$name.po
```

Translate that file (with Lokalize or Poedit, for example), add
`Description[de]` to `package/metadata.json`, then build and install.

After changing texts in the code, run `po/update.sh`, which brings all the
files up to date, and fill in what is new; a unit test tells what is missing.

## License header

Source files carry an SPDX header:

```
SPDX-License-Identifier: GPL-2.0-or-later
```

## Design notes

- [Feasibility](feasibility.md): the study of a floating (non-panel) indicator
  on Plasma 6 Wayland, and the proposed architecture.
- [Look-and-feel mockup](mockup/): interactive; open `docs/mockup/index.html`
  in a browser.
- [Performance](performance.md): what the wisp costs in each state, and how to
  measure it in your own session.
- [Publishing](publishing.md): where the wisp can be published, and how.
- [Packaging](../packaging/README.md): draft packages for Arch Linux.
