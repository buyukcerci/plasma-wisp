#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Run the wisp against the real KDE components, in a nested KWin.

The preview (tests/preview) runs the QML against stand-ins. This runs the
same WispController with Plasma's own modules instead: the MPRIS model, the
task model, KWindowSystem, Kirigami's ImageColors, layer-shell-qt and the
plasmoid's own C++ module, inside a KWin with no screen (kwin_wayland
--virtual). Real windows are opened, maximized, minimized, sent to other
desktops and closed through KWin's scripting, and pretend players publish
tracks and covers over D-Bus as browsers and music players do.

Started by run.sh, which brings up the session bus and KWin. Needs Plasma 6,
PySide6 built against the system's Qt, dbus-python and PyGObject; see
.github/workflows/tests.yml for the packages on Arch Linux.

A check that fails because of a known, still open bug is listed in KNOWN
with the reason: it is reported as "known" and does not fail the run, and
is reported as "fixed?" once it passes.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PySide6.QtCore import QEventLoop, QTimer, QUrl
from PySide6.QtDBus import QDBusConnection, QDBusInterface
from PySide6.QtGui import QColor, QGuiApplication, QImage
from PySide6.QtQml import QQmlApplicationEngine, QQmlPropertyMap
from PySide6.QtQuick import QQuickWindow
import shiboken6

HERE = Path(__file__).resolve().parent
UI = HERE.parent.parent / "package" / "contents" / "ui"
sys.path.insert(0, str(HERE.parent / "preview"))
from preview import GREY, ORANGE, PURPLE, TEAL, CoverServer, cover_hue, make_cover  # noqa: E402

# Checks that fail today because of a bug still being fixed: name -> why.
KNOWN = {}

failures = []
known = []


def check(condition, what, name=None):
    reason = KNOWN.get(name) if name else None
    if condition:
        print(("fixed? " if reason else "ok   ") + what)
    elif reason:
        print(f"known {what} [{reason}]")
        known.append(what)
    else:
        print("FAIL " + what)
        failures.append(what)


def wait(ms):
    loop = QEventLoop()
    QTimer.singleShot(ms, loop.quit)
    loop.exec()


def wait_for(condition, ms=4000):
    for _ in range(ms // 100):
        if condition():
            return True
        wait(100)
    return condition()


class KWin:
    """Moves windows around through KWin's scripting, over D-Bus."""

    def __init__(self, work):
        self.bus = QDBusConnection.sessionBus()
        self.work = work
        self.count = 0

    def run(self, script):
        self.count += 1
        name = f"wisptest{self.count}"
        path = self.work / f"{name}.js"
        path.write_text(script)
        scripting = QDBusInterface("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting", self.bus)
        reply = scripting.call("loadScript", str(path), name)
        args = reply.arguments()
        if not args:
            print(f"kwin: loadScript failed: {reply.errorMessage()}")
            return
        script_id = args[0]
        QDBusInterface("org.kde.KWin", f"/Scripting/Script{script_id}", "org.kde.kwin.Script", self.bus).call("run")
        wait(300)
        scripting.call("unloadScript", name)

    def on(self, title, body):
        """Runs body with w as the window called title."""
        self.run(f"""
            const w = workspace.windowList().find(w => w.caption === {title!r});
            if (w) {{ {body} }} else {{ print("wisptest: no window {title}"); }}
        """)

    def show_desktop(self, shown):
        reply = QDBusInterface("org.kde.KWin", "/KWin", "org.kde.KWin", self.bus).call("showDesktop", shown)
        if reply.errorMessage():
            self.run(f"workspace.showingDesktop = {'true' if shown else 'false'};")


class Players:
    """Pretend MPRIS players, each its own process on the session bus."""

    def __init__(self):
        self.processes = {}

    def start(self, suffix, identity, kde_pid=0):
        args = [sys.executable, str(HERE / "fake_player.py"), suffix, identity]
        if kde_pid:
            args.append(str(kde_pid))
        process = subprocess.Popen(args, stdout=subprocess.PIPE, text=True)
        process.stdout.readline()
        self.processes[suffix] = process
        return process.pid

    def track(self, suffix, title, art="", status="Playing", artist="Lumen Coast"):
        control = QDBusInterface(f"org.mpris.MediaPlayer2.{suffix}", "/org/mpris/MediaPlayer2",
                                 "org.wisptest.Control", QDBusConnection.sessionBus())
        reply = control.call("SetTrack", title, artist, art, status)
        if reply.errorMessage():
            print(f"player {suffix}: {reply.errorMessage()}")

    def volume(self, suffix, volume):
        control = QDBusInterface(f"org.mpris.MediaPlayer2.{suffix}", "/org/mpris/MediaPlayer2",
                                 "org.wisptest.Control", QDBusConnection.sessionBus())
        reply = control.call("SetVolume", float(volume))
        if reply.errorMessage():
            print(f"player {suffix}: {reply.errorMessage()}")

    def stop(self, suffix):
        process = self.processes.pop(suffix)
        process.terminate()
        process.wait()

    def stop_all(self):
        for suffix in list(self.processes):
            self.stop(suffix)


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "wisp-realkde").resolve()
    out.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="wisp-realkde-"))
    shutil.copytree(UI, work / "ui")
    shutil.copy(HERE / "Host.qml", work / "Host.qml")
    covers = work / "covers"
    covers.mkdir()
    for name, halves in (("orange.png", ORANGE), ("teal.png", TEAL), ("slow-purple.png", PURPLE),
                         ("grey.png", GREY)):
        make_cover(covers / name, halves)
    os.environ["no_proxy"] = os.environ["NO_PROXY"] = "127.0.0.1,localhost"
    server = CoverServer(covers)

    app = QGuiApplication(sys.argv)
    app.setApplicationName("wisp-realkde")
    engine = QQmlApplicationEngine()
    warnings = []
    engine.warnings.connect(lambda ws: warnings.extend(w.toString() for w in ws))
    bridge = QQmlPropertyMap()
    for key, value in (("loaded", False), ("windowVisible", False), ("windowWidth", 0), ("screen", ""),
                       ("zone", ""), ("tucked", False), ("inputWidth", 0.0), ("wispHeight", 0.0),
                       ("mediaActive", False), ("title", ""), ("artUrl", ""), ("playerName", ""),
                       ("accent", ""), ("windowRects", "[]"), ("showingDesktop", False), ("covers", "[]"),
                       ("pictureDir", str(work)), ("grabProbe", ""), ("grabProbeDone", False)):
        bridge.insert(key, value)
    engine.rootContext().setContextProperty("bridge", bridge)
    engine.load(QUrl.fromLocalFile(str(work / "Host.qml")))
    if not wait_for(lambda: bridge.value("loaded"), 5000):
        print("\n".join(warnings))
        sys.exit("Host.qml failed to load with the real modules")
    kwin = KWin(work)
    players = Players()

    def value(key):
        return bridge.value(key)

    def picture():
        """What the wisp's window shows, a moment from now."""
        wait(450)
        for window in QGuiApplication.topLevelWindows():
            if window.isVisible():
                # As a plain QQuickWindow: PySide can't take the QML type.
                quick = shiboken6.wrapInstance(shiboken6.getCppPointer(window)[0], QQuickWindow)
                return quick.grabWindow()
        return QImage()

    def shot(name):
        picture().save(str(out / f"{name}.png"))

    def accent():
        return QColor(value("accent")).name()

    def accent_is(halves):
        color = QColor(value("accent"))
        diff = abs(color.hslHueF() - cover_hue(halves))
        return min(diff, 1 - diff) < 0.06 and color.hslSaturationF() >= 0.4

    def cover_shown(halves):
        covers = json.loads(value("covers"))
        if not covers:
            return False, "no cover shown"
        image = picture()
        for cover in covers:
            if not cover["hasImage"]:
                return False, f"placeholder: the image did not load ({cover['source']})"
            for fx, half in ((0.25, halves[0]), (0.75, halves[1])):
                seen = image.pixelColor(round(cover["x"] + cover["width"] * fx), round(cover["y"] + cover["height"] / 2))
                want = QColor(half)
                if max(abs(seen.red() - want.red()), abs(seen.green() - want.green()),
                       abs(seen.blue() - want.blue())) > 40:
                    return False, f"drawn {seen.name()} where the cover is {half}"
        return True, f"{len(covers)} shown"

    def looks():
        image = picture()
        cx = value("windowWidth") // 2
        width, height = value("inputWidth"), value("wispHeight")
        if width == 0 and height == 2 and image.pixelColor(cx, 0).alpha() > 0:
            return "tucked"
        if width > 100 and height > 2 and image.pixelColor(cx, 12).alpha() > 200:
            return "line"
        return f"neither (tucked {value('tucked')}, height {height}, input width {width})"

    def windows_seen():
        return f"windows under watch {value('windowRects')}, showing desktop {value('showingDesktop')}"

    wait(1500)
    # Kirigami's ImageColors reads the cover by grabbing it. In this nested
    # KWin with no GPU, grabbed pictures come out empty (the window itself
    # draws fine), so the colors taken from covers can't be checked here;
    # the preview checks them.
    bridge.insert("grabProbe", QUrl.fromLocalFile(str(covers / "orange.png")).toString())
    wait_for(lambda: value("grabProbeDone"), 3000)
    grabbed = QImage(str(work / "grab-probe.png"))
    grabs_work = not grabbed.isNull() and grabbed.pixelColor(2, 5).name() == ORANGE[0]
    bridge.insert("grabProbe", "")
    print(f"     grabbing items works here: {'yes' if grabs_work else 'no, the colors from covers are skipped'}")

    def accent_check(halves, what, name):
        if grabs_work:
            check(wait_for(lambda: accent_is(halves)), f"{what} ({accent()})", name)
        else:
            print(f"skip {what}")
    check(value("windowVisible"), "the wisp's layer-shell window is up in KWin")
    print(f"     screen {value('screen')}, zone {value('zone')}")
    check(wait_for(lambda: looks() == "line"), f"no windows: the line ({looks()})")
    shot("01-idle")

    # Music, through Plasma's MPRIS model.
    players.start("wisptest", "Wisp Test Player")
    players.track("wisptest", "Tide Pool", QUrl.fromLocalFile(str(covers / "orange.png")).toString())
    check(wait_for(lambda: value("title") == "Tide Pool"), f"Plasma's MPRIS model gives the track ({value('title')!r})")
    check(wait_for(lambda: value("mediaActive")), "music: the capsule")
    check(wait_for(lambda: cover_shown(ORANGE)[0]), f"art from a file: drawn ({cover_shown(ORANGE)[1]}, url {value('artUrl')!r})", "art-file")
    accent_check(ORANGE, "art from a file: Kirigami's colors give the accent", "accent-file")
    shot("02-art-file")
    players.track("wisptest", "Second Wind", server.url("teal.png"))
    check(wait_for(lambda: cover_shown(TEAL)[0]), f"next track, art from a web address: drawn ({cover_shown(TEAL)[1]})", "art-web")
    accent_check(TEAL, "next track: the accent follows", "accent-web")
    shot("03-art-web")
    players.track("wisptest", "Late Light", "")
    wait(400)
    players.track("wisptest", "Late Light", server.url("slow-purple.png"))
    check(wait_for(lambda: cover_shown(PURPLE)[0]), f"art after the title: drawn ({cover_shown(PURPLE)[1]})", "art-late")
    accent_check(PURPLE, "art after the title: the accent follows", "accent-late")
    players.track("wisptest", "Ash", server.url("grey.png"))
    check(wait_for(lambda: cover_shown(GREY)[0] and accent() == "#3daee9"),
          f"grey cover: drawn, system accent ({cover_shown(GREY)[1]}, {accent()})", "art-grey")
    players.track("wisptest", "Ash", "", "Stopped")
    players.stop("wisptest")
    check(wait_for(lambda: not value("mediaActive"), 6000), "player gone: no capsule")

    # A browser and Plasma's browser integration speaking for it: Plasma
    # shows the integration's player only, with the tab's art.
    browser_pid = players.start("chromium.instance4242", "Brave")
    players.start("plasma-browser-integration", "Brave", kde_pid=browser_pid)
    players.track("chromium.instance4242", "Live", QUrl.fromLocalFile(str(covers / "grey.png")).toString())
    players.track("plasma-browser-integration", "Live", server.url("teal.png"))
    check(wait_for(lambda: value("title") == "Live"), "browser: the track")
    check(wait_for(lambda: cover_shown(TEAL)[0]), f"browser integration: its art is drawn ({cover_shown(TEAL)[1]}, "
          f"player {value('playerName')!r}, url {value('artUrl')!r})", "art-browser")
    shot("04-art-browser")
    # A muted preview under the mouse on YouTube's home page: the integration
    # follows it and stays on it afterwards, while the browser's own player
    # stays on the music that is heard.
    players.track("plasma-browser-integration", "Preview", server.url("orange.png"))
    wait(1500)
    check(wait_for(lambda: value("title") == "Live"), f"hover preview: the music stays ({value('title')!r})")
    players.track("plasma-browser-integration", "Preview", server.url("orange.png"), "Paused")
    wait(1500)
    check(wait_for(lambda: value("title") == "Live"), f"preview over: still the music ({value('title')!r})")
    players.track("plasma-browser-integration", "Live", server.url("teal.png"))
    check(wait_for(lambda: cover_shown(TEAL)[0]), f"the music's tab again: the integration's art ({cover_shown(TEAL)[1]})")
    # A muted preview (the integration reports volume 0) that the page also
    # names to the browser's own player, while the music goes on: the
    # capsule keeps the music, with its cover.
    players.volume("plasma-browser-integration", 0.0)
    players.track("plasma-browser-integration", "Preview", server.url("orange.png"))
    players.track("chromium.instance4242", "Preview - YouTube", QUrl.fromLocalFile(str(covers / "grey.png")).toString())
    wait(1500)
    check(wait_for(lambda: value("title") == "Live" and cover_shown(TEAL)[0]),
          f"muted preview named by both players: the music and its cover stay ({value('title')!r}, "
          f"{cover_shown(TEAL)[1]})")
    accent_check(TEAL, "muted preview: the accent stays the music's", "accent-preview")
    players.track("plasma-browser-integration", "Preview", server.url("orange.png"), "Paused")
    wait(1500)
    check(wait_for(lambda: value("title") == "Live"), f"muted preview over: still the music ({value('title')!r})")
    players.volume("plasma-browser-integration", 1.0)
    players.track("chromium.instance4242", "Live", QUrl.fromLocalFile(str(covers / "grey.png")).toString())
    players.track("plasma-browser-integration", "Live", server.url("teal.png"))
    check(wait_for(lambda: value("title") == "Live" and cover_shown(TEAL)[0]),
          f"the music's tab plays aloud again: the integration ({cover_shown(TEAL)[1]})")
    players.stop_all()
    check(wait_for(lambda: not value("mediaActive"), 6000), "players gone: no capsule")

    # Windows, through Plasma's task model, moved by KWin.
    kwin.run("if (workspace.desktops.length < 2) workspace.createDesktop(1, 'Two');")
    browser = subprocess.Popen([sys.executable, str(HERE / "test_window.py"), "Browser", "wisptest.browser"],
                               stdout=subprocess.PIPE, text=True)
    browser.stdout.readline()
    wait(800)
    kwin.on("Browser", "w.setMaximize(true, true);")
    check(wait_for(lambda: looks() == "tucked"), f"a maximized window: tucked ({looks()}; {windows_seen()})", "max")
    shot("05-tucked")
    kwin.on("Browser", "w.minimized = true;")
    check(wait_for(lambda: looks() == "line"), f"minimized: the line ({looks()}; {windows_seen()})", "min")
    kwin.on("Browser", "w.minimized = false;")
    check(wait_for(lambda: looks() == "tucked"), f"restored: tucked ({looks()}; {windows_seen()})", "restore")
    kwin.on("Browser", "w.desktops = [workspace.desktops[1]];")
    check(wait_for(lambda: looks() == "line"), f"sent to desktop 2: the line ({looks()}; {windows_seen()})", "desk-send")
    kwin.run("workspace.currentDesktop = workspace.desktops[1];")
    check(wait_for(lambda: looks() == "tucked"), f"followed to desktop 2: tucked ({looks()}; {windows_seen()})", "desk-follow")
    kwin.run("workspace.currentDesktop = workspace.desktops[0];")
    check(wait_for(lambda: looks() == "line"), f"back on desktop 1: the line ({looks()}; {windows_seen()})", "desk-back")
    kwin.on("Browser", "w.onAllDesktops = true;")
    check(wait_for(lambda: looks() == "tucked"), f"on every desktop: tucked ({looks()}; {windows_seen()})", "desk-all")
    kwin.show_desktop(True)
    check(wait_for(lambda: looks() == "line"), f"desktop shown: the line ({looks()}; {windows_seen()})", "show-desktop")
    shot("06-desktop-shown")
    kwin.show_desktop(False)
    check(wait_for(lambda: looks() == "tucked"), f"desktop shown no more: tucked ({looks()}; {windows_seen()})", "show-desktop-off")
    kwin.on("Browser", "w.setMaximize(false, false); w.frameGeometry = {x: 400, y: 400, width: 700, height: 400};")
    check(wait_for(lambda: looks() == "line"), f"moved lower down: the line ({looks()}; {windows_seen()})", "moved")
    kwin.on("Browser", "w.setMaximize(true, true);")
    wait_for(lambda: looks() == "tucked")
    browser.terminate()
    browser.wait()
    check(wait_for(lambda: looks() == "line"), f"closed: the line ({looks()}; {windows_seen()})", "closed")
    shot("07-closed")

    qml_warnings = [w for w in warnings if "missing.png" not in w]
    for w in qml_warnings:
        print("QML warning:", w)
    print(f"\nPictures in {out}")
    shutil.rmtree(work, ignore_errors=True)
    if known:
        print(f"{len(known)} known failure(s), see KNOWN in {Path(__file__).name}")
    if failures:
        sys.exit(f"{len(failures)} check(s) failed")


if __name__ == "__main__":
    main()
