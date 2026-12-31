[Plasma Wisp](../README.md) · **Installation** · [Usage](usage.md) · [Settings](settings.md) · [Browser tabs](browser-tabs.md) · [Calendar and mail](calendar-and-mail.md) · [Development](development.md)

# Installation

For now Plasma Wisp is built from source. On Arch-based systems you can also
build it as a package: see [Packaging](../packaging/README.md).

## Requirements

- Plasma 6.6 or newer on Wayland
- CMake 3.22 or newer, a C++ compiler, gettext
- Extra CMake Modules (ECM), libplasma 6, and the KDE Frameworks 6.8 or newer
  development files of KI18n, KIO and KService
- Qt 6.6 or newer: Qt Declarative (Quick, QML) development files
- Python 3, for the unit tests that are built along
  (`-DBUILD_TESTING=OFF` leaves them out)
- At runtime: layer-shell-qt (QML module `org.kde.layershell`), Kirigami,
  KWindowSystem, KCMUtils and KDeclarative (for the settings page), and
  Plasma's own MPRIS, task, notification and calendar models (part of
  plasma-workspace, which every Plasma desktop has)

Package names differ between distributions. For example:

```sh
# Arch Linux
sudo pacman -S --needed base-devel cmake extra-cmake-modules python qt6-declarative libplasma ki18n kio kservice layer-shell-qt kirigami kwindowsystem kcmutils kdeclarative

# Fedora
sudo dnf install cmake gcc-c++ gettext python3 extra-cmake-modules qt6-qtdeclarative-devel libplasma-devel kf6-ki18n-devel kf6-kio-devel kf6-kservice-devel layer-shell-qt kf6-kirigami kf6-kwindowsystem kf6-kcmutils kf6-kdeclarative
```

CMake lists anything missing in its summary at the end of the configure step.

## Build and install

The plasmoid comes with a small C++ QML module, so it is installed system-wide
where `plasmashell` can find it:

```sh
git clone https://github.com/buyukcerci/plasma-wisp.git
cd plasma-wisp
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build build
sudo cmake --install build
```

Restart Plasma's shell so it picks up the new QML module:

```sh
systemctl --user restart plasma-plasmashell.service
```

## Add it to the desktop

1. Right-click the desktop or a panel and choose **Add Widgets…**
2. Search for **Plasma Wisp** and drag it onto the desktop or a panel.
3. A thin line of light appears at the top center of the screen.

Add it once: each added widget opens its own wisp.

The widget itself only hosts the wisp, so it stays out of sight: on the
desktop it draws nothing, and in a panel it is hidden. To move or remove it,
enter edit mode (right-click the desktop, **Enter Edit Mode**), where its icon
shows again.

## Try it

1. Hover the line to see it widen. Clicks next to it go to the window
   underneath.
2. Play something (in Elisa, Spotify, or a video in the browser). The line
   turns into the music capsule; hover it for the controls, click it to bring
   the player forward.
3. Copy a large file or folder in Dolphin. A trail of light runs around the
   capsule; hover it for the speed, the time left, pause and cancel.
4. Download something in the browser. It shows as "Downloading".
5. Send a test notification; the wisp glows and shows a short summary:

   ```sh
   notify-send "Test" "Hello"
   ```

[Usage](usage.md) describes all it shows, and
[Settings](settings.md) what you can change.

## Update

In the `plasma-wisp` folder, pull the new changes, rebuild, reinstall and
restart the shell:

```sh
git pull
cmake --build build
sudo cmake --install build
systemctl --user restart plasma-plasmashell.service
```

## Uninstall

```sh
sudo cmake --build build --target uninstall
```
