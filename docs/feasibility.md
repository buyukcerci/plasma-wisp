# Feasibility: a floating Plasma Wisp on Plasma 6

Date: 2026-12-15
Target: KDE Plasma 6 on Wayland (KWin). X11 is a secondary note at the end.

## Question

Can Plasma Wisp be a free-floating, island-style pill near the top center of the screen,
rather than a widget inside a panel, while still:

1. staying above normal windows,
2. letting clicks pass through everywhere except the pill,
3. animating smoothly between collapsed and expanded on hover,
4. never stealing keyboard focus,
5. working across multiple monitors,
6. reading Plasma's activity sources (MPRIS, KJob progress, Unity
   LauncherEntry, notifications), and
7. raising the window that owns an activity when the pill is clicked?

## Short answer

Yes. The recommended design is a **plasmoid that runs inside `plasmashell`
and opens its own layer-shell window** for the wisp. Running inside
`plasmashell` is what gives access to the job and notification models; the
layer-shell window is what makes the wisp float.

A standalone app also works for the window itself, but it cannot get KJob
progress or Plasma's notifications through the normal libraries, because
`plasmashell` already owns those D-Bus services (details below).

## Building blocks checked

### 1. Layer shell on KWin (LayerShellQt)

KWin supports `wlr-layer-shell`, and KDE ships
[layer-shell-qt](https://github.com/KDE/layer-shell-qt) (read at commit
`7b9644a`, 2026-12-14). `LayerShellQt::Window` exposes:

- `anchors` (top/bottom/left/right), `margins`, `exclusionZone`
- `layer`: `LayerBackground`, `LayerBottom`, `LayerTop`, `LayerOverlay`
- `keyboardInteractivity`: `None`, `Exclusive`, `OnDemand`
- `screen` and `wantsToBeOnActiveScreen` (the older `screenConfiguration` is
  deprecated since 6.6)
- `scope`, `activateOnShow`, `desiredSize`

It is also a QML module, `org.kde.layershell`, used as attached properties on
any `Window`. The shell integration is set **per window**
(`Window::initializeShell()` calls `setShellIntegration` on that one
`QWaylandWindow`), so a single process can mix normal windows and layer
surfaces. The repo's own test `tests/become-layershell.qml` turns an ordinary
QML `Window` into a layer surface by setting `win.LayerShell.Window.*` and
re-showing it.

How each requirement maps:

| Requirement | Layer-shell answer |
| --- | --- |
| Always on top | `LayerTop` sits above normal windows. `LayerOverlay` also sits above fullscreen windows; make it a setting, since covering a fullscreen video is usually unwanted. |
| Top-center placement | Anchor `AnchorTop` only; the compositor centers the surface horizontally. Use `margins.top` for the gap. `exclusionZone: -1` or `0` so windows are not pushed down. |
| No focus stealing | `keyboardInteractivity: KeyboardInteractivityNone`. Switch to `OnDemand` only while an expanded view needs typing (if ever). |
| Click-through outside the pill | A layer surface receives input over its whole area, transparent pixels included. Set the Wayland input region to the pill's shape with `QWindow::setMask()` (QtWayland maps it to `wl_surface.set_input_region`). Needs a few lines of C++, since QML `Window` has no mask property. To verify in the first prototype. |
| Smooth hover animation | Two options: (a) resize the surface on every frame, which costs a compositor configure round trip per size change and tends to stutter; (b) make the surface as large as the fully expanded wisp, keep it transparent, animate the pill inside it with QML, and update the input mask as it grows. Option (b) is the usual approach and is recommended. |
| Multi-monitor | One wisp window per `QScreen`, created and destroyed on `screenAdded`/`screenRemoved`, or a single wisp with `wantsToBeOnActiveScreen: true` that follows the active output. Make it a setting. |
| Blur behind the pill | `KWindowEffects::enableBlurBehind(window, region)` from KWindowSystem with the pill's rounded region. To verify on a layer surface in the prototype. |

### 2. Raising the owning window

A normal Wayland client cannot activate another app's window. Plasma does it
through the privileged `org_kde_plasma_window_management` protocol
([plasma-wayland-protocols](https://github.com/KDE/plasma-wayland-protocols),
version 23), whose `org_kde_plasma_window.set_state` request can set the
active state. Plasma's task manager library (`libtaskmanager`, QML module
`org.kde.taskmanager`) wraps it: `TasksModel.requestActivate(index)` ends in
`WaylandTasksModel::requestActivate`.

Who may bind it: in current KWin (`src/wayland_server.cpp`, read
2026-12-15), `org_kde_plasma_window_management` is in a
`restrictedInterfaces` set that is refused only to **sandboxed** clients
(`client->isSandboxed()`, e.g. Flatpak). `plasmashell` always has it, and a
non-sandboxed native app currently does too. So:

- Inside `plasmashell` (plasmoid): `TasksModel` works out of the box.
- Standalone native app: works today as long as it is not shipped as a
  Flatpak.

Mapping an activity to a window: match on the app id / desktop entry
(MPRIS `DesktopEntry`, the notification's `desktop-entry` hint, the job's
`desktopEntry`, the LauncherEntry `app_uri`) against `TasksModel`'s
`AppId`/launcher URL, then prefer the most recently active window of that app.

### 3. Activity sources

| Source | How | Inside plasmashell | Standalone app |
| --- | --- | --- | --- |
| Media | MPRIS2 over D-Bus (Plasma's media applet uses its own MPRIS model) | Yes | Yes, plain D-Bus |
| KJob progress | `NotificationManager.JobsModel` (`libnotificationmanager`) | Yes | **No** (see below) |
| Notifications | `NotificationManager.NotificationsModel` | Yes | **No** through the library; only by D-Bus monitoring |
| App progress / badges | `com.canonical.Unity.LauncherEntry` `Update` signals | Yes, listen to the broadcast signal | Yes, same |
| Windows | `TaskManager.TasksModel` | Yes | Yes if not sandboxed |

Why jobs and notifications need `plasmashell`: in `libnotificationmanager`,
`JobsModel::createJobsModel()` returns a per-process shared instance, and the
first owner registers `org.kde.JobViewServer` / `org.kde.kuiserver` on the
session bus. The notification server registers `org.freedesktop.Notifications`
the same way. `plasmashell` registers both as the master with
`DontAllowReplacement`, so a second process cannot become the server and
receives nothing. A plasmoid lives in the same process and gets the same
shared models that the system tray uses.

A standalone app can only mirror notifications by acting as a D-Bus monitor
(BecomeMonitor) and decoding `Notify` calls; this works but is fragile, and
there is no equivalent for KJob progress because jobs are delivered as
method calls on objects that only the server owns.

## Options compared

| Option | Floating | Click-through | Smooth hover | No focus steal | Data sources | Raise window | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **A. Plasmoid + own layer-shell window** | Yes | Yes (input mask) | Yes | Yes | All, shared with Plasma | Yes (`TasksModel`) | **Recommended** |
| B. Standalone Qt/QML app with LayerShellQt | Yes | Yes | Yes | Yes | MPRIS, LauncherEntry, windows. No KJob; notifications only via bus monitoring | Yes if not Flatpak | Good fallback; also portable to other layer-shell compositors |
| C. Plasmoid in a floating, transparent, "fit content" top panel | Looks floating, is a panel | Only outside the panel | Poor: growing means resizing the panel or opening a popup | Popups take focus | All | Yes | Simplest, but the hover expansion is the weak spot; fit-content floating panels also have known sizing bugs |
| D. `PlasmaCore.Dialog` / plasma-shell surface role (`notification`, `onscreendisplay`) | Yes, plasmashell positions it via `set_position` | Needs mask | OK | Mostly | All (inside plasmashell) | Yes | Works, but this is Plasma-internal API; layer shell does the same job with a public, documented protocol |
| E. KWin script or effect | Effects can draw overlays | n/a | Yes | Yes | None of the D-Bus models; scripts run in KWin's JS sandbox | Yes (KWin owns windows) | Not suitable as the main UI; useful later as a helper (for example hiding the wisp when a window is under it) |

## Recommended architecture

```
plasmashell process
└── Plasma Wisp plasmoid (QML + small C++ plugin)
    ├── Compact representation: tiny or hidden; only hosts the logic.
    │   (It must live in some containment: the desktop or a panel.)
    ├── WispController (C++ / QML)
    │   ├── MprisSource        ── MPRIS2 over D-Bus
    │   ├── JobsSource         ── NotificationManager.JobsModel
    │   ├── NotificationSource ── NotificationManager.NotificationsModel
    │   ├── LauncherEntrySource── com.canonical.Unity.LauncherEntry signals
    │   └── ActivityModel      ── merged, prioritized list of activities
    ├── WindowResolver         ── TaskManager.TasksModel: app id → window,
    │                             requestActivate() on click
    └── WispWindow (one per screen, or one on the active screen)
        ├── QML Window + org.kde.layershell attached properties
        │   anchors: top, layer: Top (setting: Overlay),
        │   keyboardInteractivity: None, exclusionZone: -1
        ├── Fixed max-size transparent surface; pill animates inside
        ├── InputMask helper (C++): QWindow::setMask(pill shape)
        └── Blur helper (C++): KWindowEffects::enableBlurBehind(pill shape)
```

Keep the activity sources and `ActivityModel` free of plasmoid-specific code,
so a standalone build (option B) stays possible later with a reduced feature
set.

## Risks and open questions

- **Duplicate notifications.** Plasma will still show its own notification
  popups. Decide whether the wisp only shows ongoing items (media, jobs,
  progress) and leaves one-off notifications to Plasma, or offers a "do not
  disturb"-style hand-off.
- **Plasmoid hosting.** A plasmoid has to be placed somewhere. Placing it on
  the desktop or in an existing panel with a minimal compact representation
  works, but users must add it once. Document this clearly.
- **Input mask and blur on layer surfaces** need to be confirmed in the first
  prototype on current Plasma.
- **Fullscreen apps and games.** Default to `LayerTop` so fullscreen windows
  cover the wisp; offer `LayerOverlay` as a setting.
- **Library stability.** `libtaskmanager` and `libnotificationmanager` are
  Plasma's own libraries, not frameworks with API guarantees. Pin to Plasma 6
  and expect small changes between minor releases.
- **Naming.** The project was first called Plasma Island, but a public
  `plasma-island` project with the same approach already exists
  (github.com/Phobby/plasma-island). Plain "Wisp" is also taken by several
  small Linux desktop tools (a Hyprland island shell, Wayland widget and
  notification daemons). "Plasma Wisp" had no matches on GitHub as of
  2026-12-15.

## Prior art

Several community projects already build this kind of island on Plasma 6
Wayland, which confirms the approach is workable:

- [Phobby/plasma-island](https://github.com/Phobby/plasma-island):
  plasmoid in QML that opens its own window, optional C++ module for blur,
  click-through and a D-Bus API. GPL-2.0-or-later.
- [hkancelik/dynamic-island](https://github.com/hkancelik/dynamic-island):
  standalone QML app on layer-shell with a Python backend over a local HTTP
  API. GPL-3.0.
- [huynhthanhtien/atoll](https://github.com/huynhthanhtien/atoll) (fork of
  jojo2k7/atoll): native Qt 6/QML app on `wlr-layer-shell`, mirrors
  notifications by monitoring the bus, uses a KWin script only for "dodge
  windows". GPL-3.0-or-later.
- Others found but not reviewed: PatrickLmbn/dynamic-island,
  Alnyz/dynamic-island, diegraldev/PlasmaKde-Dynamic-Islands,
  TKrT0/isle-plasma (Rust), Arvin385/plasma-dynamic-island.

Takeaway: standalone apps mirror notifications by bus monitoring and have no
KJob progress; the plasmoid-based one gets Plasma's models directly. That
matches the analysis above.

## X11 (secondary)

There is no layer shell on X11. The equivalent is a frameless, transparent
`QWindow` with `Qt::WindowStaysOnTopHint | Qt::WindowDoesNotAcceptFocus |
Qt::Tool`, `_NET_WM_STATE_ABOVE`/skip-taskbar via KWindowSystem, and an XShape
input region (also `QWindow::setMask()`). Window activation works through
KWindowSystem. KDE has announced that Plasma 6.8 is Wayland-only
([KDE blog, 2025-11-26](https://blogs.kde.org/2025/11/26/going-all-in-on-a-wayland-future/)),
so X11 support is low priority.

## Sources

- layer-shell-qt: https://github.com/KDE/layer-shell-qt
  (`src/interfaces/window.h`, `src/interfaces/window.cpp`,
  `src/declarative/types.h`, `tests/become-layershell.qml`)
- plasma-wayland-protocols: https://github.com/KDE/plasma-wayland-protocols
  (`plasma-window-management.xml`, `plasma-shell.xml`)
- KWin: https://github.com/KDE/kwin (`src/wayland_server.cpp`,
  `restrictedInterfaces` and `allowInterface`)
- plasma-workspace: https://github.com/KDE/plasma-workspace
  (`libtaskmanager/`, `libnotificationmanager/jobsmodel.cpp`,
  `libnotificationmanager/jobsmodel_p.cpp`, `libnotificationmanager/server_p.cpp`)
- Plasma widget docs: https://develop.kde.org/docs/plasma/widget/setup/
