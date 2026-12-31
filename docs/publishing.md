<!--
SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
SPDX-License-Identifier: GPL-2.0-or-later
-->

# Publishing Plasma Wisp: where and how

Date: 2026-12-15

Plasma Wisp is a plasmoid with a small compiled C++ QML module
(`io.github.buyukcerci.plasmawisp.private`: input region, Unity
LauncherEntry listener, process info). That one fact decides most of this:
it has to be built on, or for, the user's system.

## Short answer

1. **AUR first.** It fits a compiled plasmoid well, the author's own
   distribution is Arch-based, and the drafts are in
   [packaging/aur](../packaging/aur).
2. **openSUSE Build Service (OBS) next**, if people on Fedora, openSUSE or
   Debian/Ubuntu ask for it. One project there can build for several
   distributions.
3. **Not the KDE Store** ("Get New Widgets"): it can't install compiled
   widgets.
4. **Not Flatpak:** a plasmoid runs inside `plasmashell`, which a Flatpak
   can't extend.
5. **KDE's own repositories** (invent.kde.org) are possible later, but are
   a long process with conditions the project doesn't meet today.

## Options

| Option | Fits a compiled plasmoid? | What it takes | Effort |
| --- | --- | --- | --- |
| AUR `plasma-wisp-git` | Yes, built from source on the user's machine | Public repo, AUR account with an SSH key, PKGBUILD + .SRCINFO pushed to `aur.archlinux.org` | Small |
| AUR `plasma-wisp` (releases) | Yes | As above, plus a `v0.1.0` tag and a checksum, updated each release | Small, per release |
| KDE Store / Get New Widgets | No: "You cannot ship a widget that needs to be compiled on the KDE Store" ([KDE docs](https://develop.kde.org/docs/plasma/widget/c-api/)). Get New Widgets only unpacks `package/` into `~/.local/share/plasma/plasmoids`, so the C++ module would be missing and the widget wouldn't load. | Would need a pure-QML version, which loses click-through (QML can't set a window's input region) | Not workable without a redesign |
| Flatpak | No | - | - |
| openSUSE OBS | Yes; builds RPM and DEB (and Arch) packages from one project | OBS account, a `.spec` (and Debian files for DEB), public tarball | Medium |
| Fedora COPR | Yes, Fedora only | Fedora account, a `.spec` | Medium |
| Ubuntu PPA | Only on Ubuntu releases that ship Plasma 6.6 or newer (not 24.04 LTS) | Launchpad account, GPG-signed Debian source package | Medium to high |
| KDE (invent.kde.org) | Yes, built by distributions | Incubation: a KDE sponsor, KDE Review, KDE Licensing Policy, REUSE CI, an `org.kde.*` id, and preferably more than one developer ([incubation checklist](https://develop.kde.org/docs/getting-started/add-project/incubation/)) | High, months |

## Notes per option

### AUR

- The source has to be downloadable without signing in; the repository is
  public.
- `-git` packages are the norm for projects without releases; a release
  package needs tags.
- The PKGBUILD's `license` uses SPDX ids (`GPL-2.0-or-later`).
- Dependencies (Arch package names): `qt6-base`, `qt6-declarative`,
  `libplasma`, `plasma-workspace` (Plasma's MPRIS, task and notification
  models; 6.6 or newer), `ki18n`, `kio`, `kservice`, `kwindowsystem`,
  `layer-shell-qt`, `kirigami`, `kcmutils`, `kdeclarative`
  (`org.kde.kquickcontrols`); build: `cmake`, `extra-cmake-modules`.
- The QML module may need a rebuild after a Qt minor update; see
  [packaging/README.md](../packaging/README.md).

### KDE's own repositories

Beyond the checklist above:

- Wisp uses Plasma's private QML modules (`org.kde.plasma.private.mpris`,
  `org.kde.taskmanager`, `org.kde.notificationmanager`). Inside KDE that is
  acceptable and even an advantage (breakage is caught upstream); outside
  it, every Plasma release can break the widget without warning.
- KDE is still discussing a policy on AI-assisted contributions (no policy
  adopted as of December 2026). Much of this code was written with an AI
  assistant, and the commits say so, so expect that to come up in review.

## Repository check (2026-12-15)

| Item | State |
| --- | --- |
| License | GPL-2.0-or-later, `LICENSE` at the root, plus `LICENSES/` and `REUSE.toml`: `reuse lint` passes |
| SPDX headers | On every source file |
| `metadata.json` | Id, name, version 0.1.0, license, website, icon present. Authors: Osman Büyükçerçi, with an email address |
| Version | 0.1.0 in `metadata.json` and `CMakeLists.txt`; no git tags yet |
| Install paths | All through KDEInstallDirs (`KDE_INSTALL_QMLDIR`, `KDE_INSTALL_ICONDIR`), nothing hard-coded |
| Third-party assets | None shipped. The mockup in `docs/` loads Noto Sans from Google Fonts (OFL) at view time; it isn't installed |
| README | What the wisp shows and how to install it, with the rest on pages in `docs/`. No screenshot yet |
| Repository visibility | Public |
