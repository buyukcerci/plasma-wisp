<!--
SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
SPDX-License-Identifier: GPL-2.0-or-later
-->

# Packaging

Draft packages for distributions. Nothing here is published yet; see
[docs/publishing.md](../docs/publishing.md) for the options and what is
left to do.

## Arch Linux (AUR)

- [`aur/plasma-wisp`](aur/plasma-wisp/PKGBUILD): builds a release tarball
  (`v<version>` tag on GitHub).
- [`aur/plasma-wisp-git`](aur/plasma-wisp-git/PKGBUILD): builds the newest
  commit on `main`.

Both need the repository to be public, since `makepkg` downloads the source
from GitHub without signing in.

Try one locally (Arch, CachyOS, EndeavourOS, Manjaro):

```sh
cd packaging/aur/plasma-wisp-git
makepkg -si
systemctl --user restart plasma-plasmashell.service
```

If you installed with `sudo cmake --install build` before, remove those
files first so pacman doesn't find them in the way:

```sh
sudo xargs rm -v < build/install_manifest.txt
```

After changing a PKGBUILD, regenerate its `.SRCINFO`:

```sh
makepkg --printsrcinfo > .SRCINFO
```

Before the first release: tag it (`git tag v0.1.0 && git push origin v0.1.0`),
then run `updpkgsums` in `aur/plasma-wisp` to replace `SKIP` with the real
checksum.

### Rebuilds after Qt updates

The package carries a small compiled QML module. Like other QML plugins, it
may stop loading after a Qt minor update (6.10 to 6.11, for example) until
it is rebuilt. AUR helpers don't rebuild on their own, so if the wisp
disappears after a Qt update, rebuild it (for example, `makepkg -sif` in the
package folder). Plasma updates alone don't need a rebuild.
