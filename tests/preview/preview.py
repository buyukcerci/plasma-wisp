#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Render the wisp outside Plasma and check how it behaves.

Runs package/contents/ui against small stand-ins for Plasma's MPRIS, task
manager, notification and Kirigami modules (stubs/, notifications_stub.py),
with a pretend player (FakePlayer). The layer-shell lines are left out, so
the wisp opens as a plain window.

It walks through idle, hover, music playing, expanded, paused and stopped,
then file copies, a download and notifications, saves a picture of each
state to the output folder, and checks the input area, the buttons, the
click on the capsule, the cover color, the trail, the glow, and that
nothing repaints while the wisp rests.

Needs PySide6 (pip install PySide6) and a display; under no display, run it
with xvfb-run:

    xvfb-run -a python3 tests/preview/preview.py /tmp/wisp-preview

All of it takes some minutes. The parts (PARTS below) stand on their own:
name some after the folder to run just those, each on a display of its own to
run them side by side.
"""

import http.server
import os
import re
import shutil
import sys
import tempfile
import threading
import time
from pathlib import Path

from PySide6.QtCore import (Property, QDateTime, QEventLoop, QObject, QPoint, QPointF, QRect, QRectF, Qt, QTime,
                            QTimer, QUrl, Signal, Slot)
from PySide6.QtGui import QColor, QDesktopServices, QGuiApplication, QImage, QLinearGradient, QPainter
from PySide6.QtQml import QQmlApplicationEngine, QQmlProperty
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import i18n_stub  # noqa: E402
import notifications_stub  # noqa: E402
from notifications_stub import server as notification_server  # noqa: E402
from notifications_stub import store as notifications  # noqa: E402

HERE = Path(__file__).resolve().parent
UI = HERE.parent.parent / "package" / "contents" / "ui"

STOPPED, PLAYING, PAUSED = 1, 2, 3  # Mpris.PlaybackStatus values

PARTS = ("media", "covers", "browser", "jobs", "notices", "settings", "looks", "windows", "calendar", "mail", "line")

failures = []


class FakePlayer(QObject):
    """The properties and methods of Plasma's PlayerContainer that the wisp
    uses. Method calls are recorded in log."""

    changed = Signal()
    trackChanged = Signal()

    # A message of a player that changes several things at once is taken in
    # by D-Bus property, in the order of their names, telling of each.
    MESSAGE_ORDER = ("artist", "artUrl", "length", "track", "playbackStatus", "position", "rate", "volume")

    def __init__(self):
        super().__init__()
        self.values = {
            "track": "", "artist": "", "artUrl": "", "identity": "Elisa",
            "desktopEntry": "org.kde.elisa", "instancePid": 4242, "kdePid": 0,
            "playbackStatus": STOPPED, "length": 228000000.0, "position": 72000000.0,
            "rate": 1.0, "canControl": True, "canPlay": True, "canPause": True,
            "canGoNext": True, "canGoPrevious": True, "canRaise": True, "volume": 1.0,
        }
        self.log = []

    def set(self, **values):
        order = {name: place for place, name in enumerate(self.MESSAGE_ORDER)}
        for name in sorted(values, key=lambda name: order.get(name, -1)):
            self.values[name] = values[name]
            (self.trackChanged if name == "track" else self.changed).emit()

    def _prop(name, kind, notify=changed):
        return Property(kind, lambda self: self.values[name], notify=notify)

    track = _prop("track", str, trackChanged)
    artist = _prop("artist", str)
    artUrl = _prop("artUrl", str)
    identity = _prop("identity", str)
    desktopEntry = _prop("desktopEntry", str)
    instancePid = _prop("instancePid", int)
    kdePid = _prop("kdePid", int)
    playbackStatus = _prop("playbackStatus", int)
    length = _prop("length", float)
    position = _prop("position", float)
    rate = _prop("rate", float)
    canControl = _prop("canControl", bool)
    canPlay = _prop("canPlay", bool)
    canPause = _prop("canPause", bool)
    canGoNext = _prop("canGoNext", bool)
    canGoPrevious = _prop("canGoPrevious", bool)
    canRaise = _prop("canRaise", bool)
    volume = _prop("volume", float)

    @Slot()
    def Play(self):
        self.log.append("Play")
        self.set(playbackStatus=PLAYING)

    @Slot()
    def Pause(self):
        self.log.append("Pause")
        self.set(playbackStatus=PAUSED)

    @Slot()
    def Next(self):
        self.log.append("Next")

    @Slot()
    def Previous(self):
        self.log.append("Previous")

    @Slot()
    def Raise(self):
        self.log.append("Raise")

    @Slot()
    def updatePosition(self):
        self.log.append("updatePosition")


class UrlCatcher(QObject):
    """Takes the URLs the wisp opens (Qt.openUrlExternally) instead of the
    desktop."""

    def __init__(self):
        super().__init__()
        self.opened = []

    @Slot(QUrl)
    def open(self, url):
        self.opened.append(url.toString())


def check(condition, what):
    print(("ok   " if condition else "FAIL ") + what)
    if not condition:
        failures.append(what)


def wait(ms):
    loop = QEventLoop()
    QTimer.singleShot(ms, loop.quit)
    loop.exec()


def copy_ui(dest):
    """Copy the plasmoid's QML, without the layer-shell parts."""
    shutil.copytree(UI, dest)
    window = dest / "WispWindow.qml"
    text = window.read_text()
    text = re.sub(r"^import org\.kde\.layershell.*\n", "", text, flags=re.M)
    text = re.sub(r"^(\s*)LayerShell\.Window\.\w+: \{\n.*?^\1\}\n", "", text, flags=re.M | re.S)
    text = re.sub(r"^\s*LayerShell\.Window\..*\n", "", text, flags=re.M)
    window.write_text(text)


# Covers: two halves of the same hue, so a cover is told from the flat square
# the capsule shows while it has none (CoverArt's placeholder).
ORANGE = ("#ff9a3c", "#b8401a")
TEAL = ("#2ec4b6", "#0b6e66")
PURPLE = ("#b06cff", "#4b1d8f")
GREY = ("#9a9a9a", "#3a3a3a")


def make_cover(path, halves=ORANGE):
    """A square cover, its left half one shade and its right half another."""
    image = QImage(256, 256, QImage.Format_RGB32)
    painter = QPainter(image)
    painter.fillRect(0, 0, 128, 256, QColor(halves[0]))
    painter.fillRect(128, 0, 128, 256, QColor(halves[1]))
    painter.end()
    image.save(str(path))


def cover_hue(halves):
    """The hue of a cover's colors together, 0..1."""
    a, b = QColor(halves[0]), QColor(halves[1])
    return QColor((a.red() + b.red()) // 2, (a.green() + b.green()) // 2, (a.blue() + b.blue()) // 2).hslHueF()


class ColorAnalyzer(QObject):
    """Works out an image's colors roughly as Kirigami.ImageColors does, for
    the stand-in ImageColors: the pixels are grouped by hue (grey apart), the
    most common group gives the dominant color and the most colorful of the
    common ones the highlight. A transparent image has no palette."""

    @Slot("QVariant", result="QVariantMap")
    def analyze(self, image):
        if not isinstance(image, QImage) or image.isNull():
            return {}
        image = image.convertToFormat(QImage.Format_ARGB32)
        groups = {}
        total = 0
        for y in range(0, image.height(), 2):
            for x in range(0, image.width(), 2):
                c = image.pixelColor(x, y)
                if c.alpha() < 128:
                    continue
                total += 1
                key = "grey" if c.hslSaturationF() < 0.15 else int(max(0.0, c.hslHueF()) * 12) % 12
                g = groups.setdefault(key, [0, 0, 0, 0])
                g[0] += 1
                g[1] += c.red()
                g[2] += c.green()
                g[3] += c.blue()
        if total == 0:
            return {}
        found = sorted(((n, QColor(r // n, g // n, b // n)) for n, r, g, b in groups.values()),
                       key=lambda pair: -pair[0])
        common = [c for n, c in found if n >= total * 0.1] or [found[0][1]]
        highlight = max(common, key=lambda c: c.hslSaturationF())
        return {"palette": [c for _, c in found], "dominant": found[0][1], "highlight": highlight}


class CoverServer:
    """Serves covers over HTTP on localhost, as a browser's player gives a
    web address for its art. A name that starts with "slow-" comes after
    slow_ms; a missing file is a 404."""

    def __init__(self, root):
        server = self

        class Handler(http.server.SimpleHTTPRequestHandler):
            def __init__(self, *args, **kwargs):
                super().__init__(*args, directory=str(root), **kwargs)

            def do_GET(self):
                server.requests.append(self.path)
                if self.path.lstrip("/").startswith("slow-"):
                    time.sleep(server.slow_ms / 1000)
                super().do_GET()

            def log_message(self, *args):
                pass

        self.requests = []
        self.slow_ms = 700
        self.httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        threading.Thread(target=self.httpd.serve_forever, daemon=True).start()

    def url(self, name):
        return f"http://127.0.0.1:{self.httpd.server_port}/{name}"


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "wisp-preview").resolve()
    chosen = sys.argv[2:] or PARTS
    if unknown := set(chosen) - set(PARTS):
        sys.exit(f"No such part: {', '.join(sorted(unknown))} (there are {', '.join(PARTS)})")
    out.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="wisp-preview-"))
    copy_ui(work / "ui")
    shutil.copy(HERE / "Preview.qml", work / "Preview.qml")
    cover = work / "cover.png"
    make_cover(cover)

    # Covers come from a local server: no proxy in between.
    os.environ["no_proxy"] = os.environ["NO_PROXY"] = "127.0.0.1,localhost"
    app = QGuiApplication(sys.argv)
    notifications_stub.register()
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(HERE / "stubs"))
    i18n_stub.install(engine)
    warnings = []
    engine.warnings.connect(lambda ws: warnings.extend(w.toString() for w in ws))
    engine.load(QUrl.fromLocalFile(str(work / "Preview.qml")))
    if not engine.rootObjects():
        print("\n".join(warnings))
        sys.exit("Preview.qml failed to load")
    player = FakePlayer()
    # The controller's MediaSource, to see which player its buttons work.
    def media_player():
        return QQmlProperty.read(engine.rootObjects()[0], "media.player")
    mpris_test = engine.singletonInstance("org.kde.plasma.private.mpris", "MprisTest")

    # The stand-in singletons.
    tasks_test = engine.singletonInstance("org.kde.taskmanager", "TaskTest")
    colors_test = engine.singletonInstance("org.kde.kirigami", "ImageColorsTest")
    colors_test.setProperty("grabPath", str(out / "cover-grab.png"))
    analyzer = ColorAnalyzer()
    colors_test.setProperty("analyzer", analyzer)

    windows = [w for w in QGuiApplication.topLevelWindows() if isinstance(w, QQuickWindow)]
    check(len(windows) == 1, "one wisp window")
    window = windows[0]
    stage = window.contentItem().childItems()[0]
    wisp = stage.childItems()[0]

    frames = [0]
    window.frameSwapped.connect(lambda: frames.__setitem__(0, frames[0] + 1))

    def frames_during(ms):
        frames[0] = 0
        wait(ms)
        return frames[0]

    def rests(ms):
        """Whether nothing repaints for this long. On a busy machine an
        animation may end later than its time says: that much is waited for."""
        for _ in range(20):
            if frames_during(200) == 0:
                return frames_during(ms) == 0
        return False

    def soon(condition, ms=3000):
        """Whether it comes true within that time, for the same reason."""
        for _ in range(ms // 100):
            if condition():
                return True
            wait(100)
        return condition()

    def shot(name):
        window.grabWindow().save(str(out / f"{name}.png"))

    def hit():
        r = window.property("inputRect")
        return (round(r.x()), round(r.y()), round(r.width()), round(r.height()))

    def accent():
        return QColor(wisp.property("accentColor")).name()

    def move(x, y):
        QTest.mouseMove(window, QPoint(x, y))

    def click(x, y):
        QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, QPoint(x, y))

    def items(root=None):
        root = root or window.contentItem()
        for child in root.childItems():
            yield child
            yield from items(child)

    def shown(item):
        while item is not None:
            if not item.isVisible() or item.opacity() < 0.5:
                return False
            item = item.parentItem()
        return True

    def accent_is(halves):
        """Whether the accent is the cover's color, made to glow."""
        color = QColor(wisp.property("accentColor"))
        diff = abs(color.hslHueF() - cover_hue(halves))
        return min(diff, 1 - diff) < 0.04 and color.hslSaturationF() >= 0.5

    def cover_shown(halves):
        """Whether every shown cover in the capsule draws this cover's two
        halves, and at least one shows; with the reason when not."""
        covers = [item for item in items() if item.metaObject().className().startswith("CoverArt") and shown(item)]
        if not covers:
            return False, "no cover shown"
        picture = window.grabWindow()
        for item in covers:
            if not item.property("hasImage"):
                return False, "placeholder: the image did not load"
            for fx, half in ((0.25, halves[0]), (0.75, halves[1])):
                p = item.mapToScene(QPointF(item.width() * fx, item.height() * 0.5))
                seen = picture.pixelColor(round(p.x()), round(p.y()))
                want = QColor(half)
                if max(abs(seen.red() - want.red()), abs(seen.green() - want.green()),
                       abs(seen.blue() - want.blue())) > 40:
                    return False, f"drawn {seen.name()} where the cover is {half}"
        return True, f"{len(covers)} shown"

    def placeholder_shown():
        covers = [item for item in items() if item.metaObject().className().startswith("CoverArt") and shown(item)]
        return bool(covers) and not any(item.property("hasImage") for item in covers)

    # The covers the web server serves.
    covers = work / "covers"
    covers.mkdir()
    for name, halves in (("teal.png", TEAL), ("slow-purple.png", PURPLE), ("grey.png", GREY),
                         ("orange.png", ORANGE)):
        make_cover(covers / name, halves)
    server = CoverServer(covers)
    local_cover = QUrl.fromLocalFile(str(cover)).toString()
    controller = engine.rootObjects()[0]
    launcher = engine.singletonInstance("io.github.buyukcerci.plasmawisp.private", "LauncherTest")
    clock = engine.singletonInstance("io.github.buyukcerci.plasmawisp.private", "ClockTest")
    app_launcher = engine.singletonInstance("io.github.buyukcerci.plasmawisp.private", "AppLauncher")
    kwindowsystem = engine.singletonInstance("org.kde.kwindowsystem", "KWindowSystem")
    calendar_test = engine.singletonInstance("org.kde.plasma.workspace.calendar", "CalendarTest")
    urls = UrlCatcher()
    QDesktopServices.setUrlHandler("file", urls, "open")
    QDesktopServices.setUrlHandler("https", urls, "open")

    def buttons(icon):
        """The centers of the shown buttons with this icon."""
        found = []
        for item in items():
            if "IconButton" in item.metaObject().className() and item.property("iconName") == icon \
                    and shown(item):
                p = item.mapToScene(QPointF(item.width() / 2, item.height() / 2))
                found.append((round(p.x()), round(p.y())))
        return found

    def texts():
        return [item.property("text") for item in items()
                if item.metaObject().className().startswith("QQuickText") and shown(item)]

    def collapsed():
        return wisp.property("collapsedMode")

    def activities():
        return [a.property("title") for a in wisp.property("activities").toVariant()]

    def notice_shown():
        return wisp.property("noticeShown")

    chat = dict(app="Telegram", app_icon="org.telegram.desktop", desktop_entry="org.telegram.desktop",
                body="<b>Ay\u015fe:</b> Yar\u0131n \u00f6\u011flen yeme\u011fe \u00e7\u0131kal\u0131m m\u0131?<br/>"
                     "Saat 12 uygunsa masay\u0131 ay\u0131rt\u0131r\u0131m, sonra da sinemaya gideriz &amp; kahve.")

    defaults = {name: controller.property(name) for name in (
        "position", "edgeOffset", "sizePercent", "lineLength", "lineThickness", "hideIdleLine",
        "hideOnFullScreen", "colorMode", "glowPercent", "accentSource", "customAccent", "showMedia", "showJobs",
        "showDownloads", "notificationGlow", "notificationSummary", "notificationSeconds", "pauseHideDelay",
        "underWindow")}

    def settings(**values):
        for name, value in values.items():
            controller.setProperty(name, value)
        wait(900)

    def reset():
        settings(**defaults)

    def alpha_at(x, y):
        return window.grabWindow().pixelColor(x, y).alpha()

    def play():
        mpris_test.setProperty("player", player)
        player.set(playbackStatus=PLAYING)
        wait(1300)

    def stop():
        player.set(playbackStatus=STOPPED)
        mpris_test.setProperty("player", None)
        wait(2000)

    def color_at(x, y):
        return window.grabWindow().pixelColor(x, y)

    def text_item(text):
        found = [item for item in items() if item.metaObject().className().startswith("QQuickText")
                 and shown(item) and item.property("text") == text]
        return found[0] if found else None

    def under(*windows):
        tasks_test.setProperty("windows", [dict({"appId": "brave-origin", "pid": 500, "lastActivated": 0}, **w)
                                           for w in windows])
        wait(700)

    def tucked():
        return controller.property("tucked")

    def maximized_top():
        return controller.property("topInset")

    def started():
        value = app_launcher.property("started")
        return list(value.toVariant() if hasattr(value, "toVariant") else value)

    def center(item):
        point = item.mapToScene(QPointF(item.width() / 2, item.height() / 2))
        return round(point.x()), round(point.y())

    def button(text):
        found = [item for item in items() if shown(item) and item.property("text") == text
                 and not item.metaObject().className().startswith("QQuickText")]
        return found[0] if found else None

    # The display may have any size.
    screen = window.property("screenGeometry")
    maximized = {"geometry": QRect(screen.x(), screen.y(), screen.width(), screen.height() - 40), "maximized": True}

    def forget():
        """Nothing missed, no ended job: the plain line."""
        controller.setProperty("missed", [])
        controller.setProperty("endedJob", None)

    def part(name):
        """Whether to run this part; if so, starts it from the idle line,
        with nothing left of the part before it."""
        if name not in chosen:
            return False
        print(f"-- {name}")
        notification_server.setProperty("valid", name not in ("media", "covers", "browser", "jobs"))
        mpris_test.setProperty("player", None)
        mpris_test.setProperty("players", [])
        player.set(**dict(FakePlayer().values, track="Midnight Drive", artist="Lumen Coast", artUrl=local_cover))
        player.log.clear()
        reset()
        forget()
        calendar_test.setProperty("loads", 0)
        tasks_test.setProperty("windows", [])
        move(window.width() // 2, 250)
        wait(800)
        return True

    wait(800)
    cx = window.width() // 2

    if part("media"):
        # Idle.
        shot("1-idle")
        check(hit() == (cx - 80 - 8, 0, 176, 12), f"idle input area hugs the line {hit()}")
        check(wisp.property("height") == 2 and wisp.property("y") == 0 and alpha_at(cx, 0) > 0,
              f"idle: a slim line at the screen edge ({wisp.property('height')} at {wisp.property('y')})")
        check(rests(1000), "idle: nothing repaints")

        # Hovering the idle line widens it.
        move(cx, 5)
        wait(800)
        shot("2-idle-hover")
        check(wisp.property("width") == 220, "hovered line widens to 220")
        move(cx, 150)
        wait(800)

        # Music starts.
        player.set(track="Midnight Drive", artist="Lumen Coast",
                   artUrl=QUrl.fromLocalFile(str(cover)).toString(), playbackStatus=PLAYING)
        mpris_test.setProperty("player", player)
        tasks_test.setProperty("windows", [
            {"appId": "firefox", "pid": 100, "lastActivated": 0},
            {"appId": "org.kde.elisa", "pid": 4242, "lastActivated": 0},
        ])
        wait(1200)
        shot("3-playing")
        check(wisp.property("mediaActive"), "music: capsule shown")
        check(hit() == (cx - 150 - 8, 0, 316, 60), f"capsule input area {hit()}")
        check(accent_is(ORANGE), f"accent from the cover art ({accent()})")
        ok, why = cover_shown(ORANGE)
        check(ok, f"the capsule draws the cover ({why})")
        playing_frames = frames_during(1000)
        check(playing_frames > 10, "playing: bar meter animates")
        # The meter steps 30 times a second, not once per screen refresh.
        check(playing_frames <= 36, f"playing: at most about 30 frames a second ({playing_frames})")
        # The line stays on as the capsule's seam: bright at the top center,
        # 2 px thin, with the tinted glass below it.
        seam = window.grabWindow().pixelColor(cx, 10)
        glass = window.grabWindow().pixelColor(cx, 10 + 6)
        check(seam.lightness() > 200, f"capsule: the line shows as a bright seam at the top ({seam.name()})")
        check(glass.lightness() < 120, f"capsule: the seam is thin, glass under it ({glass.name()})")

        # Hover expands it.
        move(cx, 25)
        wait(900)
        shot("4-expanded")
        check(wisp.property("expanded"), "hover expands the capsule")
        check(hit() == (cx - 200 - 8, 0, 416, 144), f"expanded input area {hit()}")
        check("updatePosition" in player.log, "expanding asks the player for its position")

        # Buttons in the expanded capsule: previous, play/pause, next sit at the
        # right end of the second row (see MediaExpanded.qml).
        x0, y0 = cx - 200, 10
        button_y = y0 + 124 - 14 - 15
        click(x0 + 400 - 16 - 15, button_y)
        click(x0 + 400 - 16 - 30 - 10 - 15, button_y)
        click(x0 + 400 - 16 - 2 * 40 - 15, button_y)
        log = player.log
        check(log[-3:] == ["Next", "Pause", "Previous"], f"buttons call the player {log[-3:]}")
        check(player.values["playbackStatus"] == PAUSED, "paused")

        # A click on the capsule body raises the player's window (pid match).
        click(x0 + 40, y0 + 30)
        check(tasks_test.property("activated") == 1, "click activates the Elisa window")

        # A browser with two windows: the one whose title shows the track wins
        # over the one used last.
        def raise_with(windows, **player_values):
            player.set(**player_values)
            tasks_test.setProperty("windows", windows)
            wait(450)
            tasks_test.setProperty("activated", -1)
            click(x0 + 40, y0 + 30)
            return tasks_test.property("activated")

        brave = dict(identity="Brave", desktopEntry="", instancePid=500, kdePid=0)
        other = {"appId": "brave-origin", "title": "Inbox - Brave", "pid": 500, "lastActivated": 2000}
        playing = {"appId": "brave-origin", "title": "Midnight Drive - Lumen Coast - Brave", "pid": 500,
                   "lastActivated": 1000}
        check(raise_with([other, playing], **brave) == 1, "two browser windows: the one showing the track")
        # The playing tab is no longer the active one: the window last seen
        # showing it is still picked.
        moved = dict(playing, title="Recipes - Brave")
        check(raise_with([other, moved]) == 1, "track tab in the background: remembered window")
        # Words of the track in another order still count.
        reordered = dict(other, title="Lumen Coast: Drive at Midnight - Brave", lastActivated=0)
        check(raise_with([reordered, dict(other, title="News - Brave")]) == 0, "partial title match")
        # The player's D-Bus process is a child of the browser.
        preview_process = engine.singletonInstance("io.github.buyukcerci.plasmawisp.private", "ProcessInfo")
        preview_process.setProperty("parents", {"901": 500})
        check(raise_with([{"appId": "firefox", "pid": 100, "lastActivated": 5000},
                          {"appId": "brave-origin", "pid": 500, "lastActivated": 0}],
                         identity="Brave", instancePid=901) == 1, "window of the player's parent process")
        # No pid to go by: the app name.
        check(raise_with([{"appId": "firefox", "pid": 100, "lastActivated": 5000},
                          {"appId": "brave-origin", "appName": "Brave Origin", "pid": 600, "lastActivated": 0}],
                         instancePid=902) == 1, "window found by app name")
        # Nothing matches: the player is asked to raise itself.
        player.log.clear()
        check(raise_with([{"appId": "firefox", "pid": 100, "lastActivated": 5000}],
                         identity="Elisa", desktopEntry="org.kde.elisa", instancePid=4242) == -1
              and player.log == ["Raise"], "no window: MPRIS Raise")
        # Plasma Browser Integration's player (it names the browser's pid and
        # can raise): the playing tab is asked to come up first, and the window
        # waits until the tab switch retitles it.
        player.log.clear()
        player.set(identity="Brave", desktopEntry="org.kde.plasma.browser_integration.host",
                   instancePid=777, kdePid=500)
        background = dict(playing, title="Recipes - Brave")
        tasks_test.setProperty("windows", [dict(other, title="Mail - Brave", lastActivated=3000), background])
        wait(450)
        tasks_test.setProperty("activated", -1)
        click(x0 + 40, y0 + 30)
        check(player.log == ["Raise"] and tasks_test.property("activated") == -1,
              "browser integration: tab raised, window waits for it")
        tasks_test.setProperty("windows", [dict(other, title="Mail - Brave", lastActivated=3000), playing])
        # The wait also lets the wisp note this window as the track's.
        wait(400)
        check(tasks_test.property("activated") == 1, "browser integration: the retitled window comes up")
        # The playing tab is already showing: its window comes up at once.
        player.log.clear()
        tasks_test.setProperty("activated", -1)
        click(x0 + 40, y0 + 30)
        check(player.log == ["Raise"] and tasks_test.property("activated") == 1,
              "browser integration: showing tab, window at once")
        # No window gets retitled: after the wait, the window last seen
        # showing the track comes up.
        tasks_test.setProperty("windows", [dict(other, title="Mail - Brave", lastActivated=3000), background])
        wait(450)
        tasks_test.setProperty("activated", -1)
        click(x0 + 40, y0 + 30)
        wait(700)
        check(tasks_test.property("activated") == 1, "browser integration: remembered window after the wait")
        warnings[:] = [w for w in warnings if "plasma-wisp:" not in w]
        player.set(identity="Elisa", desktopEntry="org.kde.elisa", instancePid=4242, kdePid=0)
        tasks_test.setProperty("windows", [
            {"appId": "firefox", "pid": 100, "lastActivated": 0},
            {"appId": "org.kde.elisa", "pid": 4242, "lastActivated": 0},
        ])
        wait(400)
        shot("5-expanded-paused")

        # Leaving collapses it; paused, nothing repaints.
        move(cx, 190)
        wait(900)
        shot("6-paused")
        check(not wisp.property("expanded"), "leaving collapses the capsule")
        check(rests(1000), "paused: nothing repaints")

        # Stopping goes back to the idle line after a short delay.
        player.set(playbackStatus=STOPPED)
        wait(500)
        check(wisp.property("mediaActive"), "a brief stop keeps the capsule")
        wait(2000)
        shot("7-stopped")
        check(not wisp.property("mediaActive"), "stopped: back to the line")
        check(accent() == "#3daee9", "stopped: system accent again")
        check(rests(1000), "stopped: nothing repaints")

        # No player at all.
        mpris_test.setProperty("player", None)
        wait(2000)
        check(not wisp.property("mediaActive"), "no player: line")

        # Buttons that can't be used keep their clicks: they are not for the
        # player's window.
        player.set(playbackStatus=PLAYING, canGoNext=False, canGoPrevious=False)
        mpris_test.setProperty("player", player)
        tasks_test.setProperty("windows", [{"appId": "org.kde.elisa", "pid": 4242, "lastActivated": 0}])
        move(cx, 25)
        wait(1300)
        tasks_test.setProperty("activated", -1)
        player.log.clear()
        click(x0 + 400 - 16 - 15, button_y)
        click(x0 + 400 - 16 - 2 * 40 - 15, button_y)
        check(tasks_test.property("activated") == -1 and "Next" not in player.log and "Previous" not in player.log,
              f"no next, no previous: a click on them does nothing ({player.log})")
        player.set(canGoNext=True, canGoPrevious=True)

        # Which of two browser windows: words such as "the" and "official video"
        # say nothing, and the whole title wins over a part of it.
        for track, right, wrong in (
                ("The Hills", "The Hills - YouTube - Brave", "The New York Times - Brave"),
                ("The Weeknd - The Hills (Official Video)", "The Weeknd - The Hills (Official Video) - YouTube - Brave",
                 "The Beatles - Help! (Official Video) - YouTube - Brave"),
                ("Duvet - YouTube", "B\u00f4a - Duvet - Brave", "Home - YouTube - Brave"),
                ("Midnight Drive", "Lumen Coast: Midnight Drive - Brave", "Midnight Oil on tour - Brave")):
            seen = raise_with([dict(other, title=wrong, lastActivated=5000), dict(playing, title=right)],
                              **brave, track=track)
            check(seen == 1, f"two windows, {track!r}: the one that shows it, not {wrong!r} ({seen})")
        # The tab goes to the background, and the other window shows a word of it.
        seen = raise_with([dict(other, title="Midnight Oil on tour - Brave", lastActivated=5000),
                           dict(playing, title="Recipes - Brave")])
        check(seen == 1, f"a part of the title doesn't outdo the window last seen with all of it ({seen})")
        # The next track plays in the other window, whose title has a part of
        # it: the first one showed all of the last track, which says nothing now.
        raise_with([dict(playing, title="Midnight Drive - Brave", lastActivated=5000), dict(other, title="News - Brave")])
        seen = raise_with([dict(playing, title="Recipes - Brave", lastActivated=5000),
                           dict(other, title="Second Wind (Remastered) - Brave")], track="The Second Wind of Autumn")
        check(seen == 1, f"another track: the window that shows a part of it, not the last track's ({seen})")
        # A title of nothing but words that many titles have, in another order.
        # (Two windows not seen before, so none is remembered.)
        seen = raise_with([dict(other, id="album", title="Band: Full Album Live - Brave"),
                           dict(playing, id="news", title="News - Brave", lastActivated=5000)],
                          track="Live (Full Album)")
        check(seen == 0, f"a title of common words only: the window that has them all ({seen})")
        move(cx, 250)
        warnings[:] = [w for w in warnings if "plasma-wisp:" not in w]

        # The player quits: its title went with it, so the capsule goes at once.
        wait(800)
        mpris_test.setProperty("player", None)
        wait(100)
        check(not wisp.property("mediaActive"), "the player quits: no empty capsule")

    if part("covers"):
        # Cover art the way players give it: a file, a web address, art that
        # comes after the title, art that changes with the track, art that fails
        # to load, a grey cover, and another player taking over. Each time the
        # capsule has to draw the cover itself, not the placeholder, and take its
        # color from the cover's pixels.
        player.set(track="Tide Pool", artist="Lumen Coast", artUrl=local_cover, playbackStatus=PLAYING)
        mpris_test.setProperty("player", player)
        wait(1300)
        ok, why = cover_shown(ORANGE)
        check(ok and accent_is(ORANGE), f"art from a file: drawn and colored ({why}, {accent()})")
        player.set(track="Second Wind", artUrl=server.url("teal.png"))
        wait(1000)
        ok, why = cover_shown(TEAL)
        check(ok, f"next track, art from a web address: drawn ({why})")
        check(accent_is(TEAL), f"next track: the accent follows the new cover ({accent()})")
        shot("8-art-web")
        move(cx, 25)
        wait(900)
        ok, why = cover_shown(TEAL)
        check(wisp.property("expanded") and ok, f"open: the large cover is drawn ({why})")
        move(cx, 190)
        wait(900)
        # Browsers often send the title first and the art a moment later.
        player.set(track="Late Light", artUrl="")
        wait(300)
        check(placeholder_shown() and accent() == "#3daee9", f"no art yet: placeholder, system accent ({accent()})")
        player.set(artUrl=server.url("slow-purple.png"))
        wait(server.slow_ms + 800)
        ok, why = cover_shown(PURPLE)
        check(ok and accent_is(PURPLE), f"art that comes after the title: drawn and colored ({why}, {accent()})")
        player.set(track="Lost", artUrl=server.url("missing.png"))
        wait(900)
        check(placeholder_shown() and accent() == "#3daee9", f"art that fails to load: placeholder, system accent ({accent()})")
        # The failed load is expected; its warnings are not the wisp's.
        warnings[:] = [w for w in warnings if "missing.png" not in w]
        player.set(track="Ash", artUrl=server.url("grey.png"))
        wait(900)
        ok, why = cover_shown(GREY)
        check(ok and accent() == "#3daee9", f"grey cover: drawn, system accent ({why}, {accent()})")


    if part("browser"):
        # A browser's integration player takes over from the browser's own.
        browser_player = FakePlayer()
        browser_player.set(track="Live", artist="Channel", identity="Brave", artUrl=server.url("orange.png"),
                           playbackStatus=PLAYING)
        mpris_test.setProperty("player", browser_player)
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and accent_is(ORANGE), f"another player takes over: its cover ({why}, {accent()})")
        # A live stream: browsers report the largest 64-bit length.
        endless = 9223372036854775807.0
        browser_player.set(length=endless, position=346000000.0)
        wait(300)
        check(wisp.property("mediaLength") == 0, f"live stream: no length, no progress ({wisp.property('mediaLength')})")
        # Every video has a length of its own, which a browser's two players
        # tell alike but for the rounding.
        lengths = {}

        def video(player, title, **more):
            """Puts a player on another video. Only naming it (set(track=...))
            leaves it on the one it is on, as when a page names a preview while
            its music plays."""
            length = lengths.setdefault(title.removesuffix(" - YouTube"), 61.7e6 + 13.1e6 * len(lengths))
            player.set(**{"track": title, "length": length + (312 if player is brave_own else 0), **more})

        # Plasma's choice stays on a browser's own player, which gives the
        # browser's icon as the cover, while Plasma Browser Integration plays the
        # same tab for that browser: the integration's player is used.
        brave_own = FakePlayer()
        video(brave_own, "Duvet - YouTube", artist="", identity="Brave Origin", desktopEntry="brave-origin",
              instancePid=2417, artUrl=server.url("grey.png"), playbackStatus=PLAYING)
        integration = FakePlayer()
        video(integration, "Duvet", artist="Boa", identity="Brave Origin",
              desktopEntry="org.kde.plasma.browser_integration.host", instancePid=45148, kdePid=0,
              artUrl=server.url("orange.png"), playbackStatus=PLAYING)
        mpris_test.setProperty("players", [brave_own, integration])
        mpris_test.setProperty("player", brave_own)
        wait(1000)
        ok, why = cover_shown(GREY)
        check(ok and wisp.property("mediaTitle") == "Duvet - YouTube",
              f"browser's own player, integration for another browser: own cover ({why})")
        integration.set(kdePid=2417)
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and accent_is(ORANGE) and wisp.property("mediaTitle") == "Duvet",
              f"integration player for that browser: its cover and title ({why}, {wisp.property('mediaTitle')})")
        # The integration stays on a paused tab while the browser's own player
        # plays the same track: the browser's own, with the track's title and
        # cover as the integration last gave them, not the browser's icon.
        integration.set(playbackStatus=PAUSED)
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and wisp.property("mediaTitle") == "Duvet" and media_player() is brave_own,
              f"integration paused, the browser's own plays: the browser's own, the page's cover "
              f"({why}, {wisp.property('mediaTitle')})")
        # Another track in the browser's own player, which the integration has
        # not seen: its own title and cover.
        video(brave_own, "Kick stream - Kick", length=endless)
        wait(1000)
        ok, why = cover_shown(GREY)
        check(ok and wisp.property("mediaTitle") == "Kick stream - Kick",
              f"another tab plays: the browser's own title and cover ({why}, {wisp.property('mediaTitle')})")
        video(brave_own, "Duvet - YouTube", playbackStatus=PAUSED)
        wait(1000)
        check(wisp.property("mediaTitle") == "Duvet", f"both paused: the integration's again ({wisp.property('mediaTitle')})")
        integration.set(playbackStatus=PLAYING)
        brave_own.set(playbackStatus=PLAYING)
        mpris_test.setProperty("players", [brave_own])
        wait(1000)
        ok, why = cover_shown(GREY)
        check(ok and wisp.property("mediaTitle") == "Duvet - YouTube", f"integration gone: the browser's own again ({why})")
        mpris_test.setProperty("players", [])
        # Plasma shows only the integration's player, and the browser's own is
        # read from D-Bus (BrowserPlayer). A muted preview under the mouse on
        # YouTube's home page takes the integration over, and it stays there.
        browser_player_test = engine.singletonInstance("io.github.buyukcerci.plasmawisp.private", "BrowserPlayerTest")
        browser_player_test.setProperty("player", brave_own)
        video(integration, "Duvet", artUrl=server.url("orange.png"), playbackStatus=PLAYING)
        mpris_test.setProperty("players", [integration])
        mpris_test.setProperty("player", integration)
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and wisp.property("mediaTitle") == "Duvet", f"integration shown, same track: its cover ({why})")
        # The preview is muted, and the integration says so with volume 0.
        video(integration, "Some other video", artUrl=server.url("teal.png"), volume=0.0)
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and wisp.property("mediaTitle") == "Duvet" and accent_is(ORANGE),
              f"hover preview: the music that plays stays, with its cover and color "
              f"({why}, {wisp.property('mediaTitle')}, {accent()})")
        integration.set(playbackStatus=PAUSED)
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and wisp.property("mediaTitle") == "Duvet" and accent_is(ORANGE),
              f"preview over: still the music ({why}, {wisp.property('mediaTitle')}, {accent()})")
        # An unmuted video that plays while the music is paused does take over.
        brave_own.set(playbackStatus=PAUSED)
        video(integration, "A video", volume=1.0, playbackStatus=PLAYING)
        wait(1000)
        check(wisp.property("mediaTitle") == "A video",
              f"a video with sound, the music paused: the video ({wisp.property('mediaTitle')})")
        # The page names the preview to the browser's own player too, while the
        # music goes on: both players show the preview, but the music is heard.
        video(integration, "Duvet", artUrl=server.url("orange.png"), playbackStatus=PLAYING)
        brave_own.set(playbackStatus=PLAYING)
        wait(1000)
        video(integration, "Some other video", artUrl=server.url("teal.png"), volume=0.0)
        brave_own.set(track="Some other video - YouTube")
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and wisp.property("mediaTitle") == "Duvet" and accent_is(ORANGE)
              and media_player() is brave_own,
              f"preview named by both players: the music stays, buttons on the browser's own "
              f"({why}, {wisp.property('mediaTitle')}, {accent()})")
        integration.set(playbackStatus=PAUSED)
        wait(1000)
        check(wisp.property("mediaTitle") == "Duvet", f"that preview over: still the music ({wisp.property('mediaTitle')})")
        brave_own.set(playbackStatus=PAUSED)
        wait(1000)
        check(wisp.property("mediaTitle") == "Duvet" and media_player() is brave_own,
              f"the music paused there: still the music, for Play to go on with ({wisp.property('mediaTitle')})")
        brave_own.log.clear()
        integration.log.clear()
        move(cx, 25)
        wait(900)
        play_button = buttons("play")
        if play_button:
            click(*play_button[0])
        wait(300)
        check(brave_own.log[-1:] == ["Play"] and "Play" not in integration.log,
              f"Play resumes the music, not the preview ({brave_own.log}, {integration.log})")
        move(cx, 250)
        wait(800)
        # A second preview, told by the integration first.
        video(integration, "Third video", artUrl=server.url("grey.png"), playbackStatus=PLAYING)
        wait(100)
        check(wisp.property("mediaTitle") == "Duvet", f"another preview: the music ({wisp.property('mediaTitle')})")
        brave_own.set(track="Third video - YouTube")
        wait(700)
        ok, why = cover_shown(ORANGE)
        check(ok and wisp.property("mediaTitle") == "Duvet",
              f"named by both: the music, with its own cover ({why}, {wisp.property('mediaTitle')})")
        brave_own.set(track="Duvet - YouTube")
        video(integration, "Duvet", artUrl=server.url("orange.png"), playbackStatus=PLAYING, volume=1.0)
        brave_own.set(playbackStatus=PLAYING)
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and wisp.property("mediaTitle") == "Duvet", f"the music's tab again: the integration's cover ({why})")
        check(accent_is(ORANGE), f"the music's tab again: the accent follows its cover ({accent()})")
        # The browser's own player names a preview a little before the
        # integration does.
        titles = []
        title_timer = QTimer()
        title_timer.timeout.connect(lambda: titles.append(wisp.property("mediaTitle")))
        # And those it has for less than that: each is taken for a new track.
        wisp.mediaTitleChanged.connect(lambda: titles.append(wisp.property("mediaTitle")))
        title_timer.start(20)
        brave_own.set(track="Fourth video - YouTube")
        wait(200)
        video(integration, "Fourth video", artUrl=server.url("teal.png"), volume=0.0)
        wait(900)
        title_timer.stop()
        check(set(titles) == {"Duvet"}, f"a preview told in steps: the music's title throughout ({set(titles)})")
        # And the next one, the last one over: neither player says it is one.
        titles.clear()
        integration.set(playbackStatus=PAUSED)
        wait(500)
        title_timer.start(20)
        brave_own.set(track="Another preview - YouTube")
        wait(200)
        video(integration, "Another preview", volume=0.0, playbackStatus=PLAYING)
        wait(900)
        title_timer.stop()
        check(set(titles) == {"Duvet"}, f"and another after it: the music's title throughout ({set(titles)})")
        # The next song, told the same way.
        video(integration, "Duvet", artUrl=server.url("orange.png"), volume=1.0)
        brave_own.set(track="Duvet - YouTube")
        wait(800)
        video(brave_own, "Twilight - YouTube")
        wait(200)
        video(integration, "Twilight", artUrl=server.url("teal.png"))
        wait(100)
        check(wisp.property("mediaTitle") == "Twilight", f"the next song: its title ({wisp.property('mediaTitle')})")
        wait(700)
        ok, why = cover_shown(TEAL)
        check(ok, f"the next song: its cover ({why})")
        # The one after it, told by the integration first.
        titles.clear()
        title_timer.start(20)
        video(integration, "Everlong", artUrl=server.url("orange.png"))
        wait(100)
        video(brave_own, "Everlong - YouTube")
        wait(700)
        title_timer.stop()
        check(set(titles) <= {"Twilight", "Everlong"} and titles[-1] == "Everlong",
              f"the next, the other way round: never with the site's name ({set(titles)})")
        video(integration, "Twilight", artUrl=server.url("teal.png"))
        video(brave_own, "Twilight - YouTube")
        wait(700)
        # The user mutes the page itself: what comes next there is no
        # preview.
        integration.set(volume=0.0)
        wait(800)
        check(wisp.property("mediaTitle") == "Twilight", f"muted: the same song ({wisp.property('mediaTitle')})")
        for song in ("Cyberia", "Anemone"):
            video(integration, song, artUrl=server.url("orange.png"))
            wait(150)
            video(brave_own, f"{song} - YouTube")
            wait(800)
            check(wisp.property("mediaTitle") == song and wisp.property("mediaLength") > 0,
                  f"muted, the next song: {song} ({wisp.property('mediaTitle')})")
        # Sound on again, then a preview: the music stays.
        integration.set(volume=1.0)
        wait(500)
        video(integration, "Fifth video", volume=0.0)
        brave_own.set(track="Fifth video - YouTube")
        wait(700)
        check(wisp.property("mediaTitle") == "Anemone", f"heard again, a preview: the music ({wisp.property('mediaTitle')})")
        # A preview on a page the user muted is one all the same.
        def heard_again(title="Duvet"):
            """The page plays its music aloud, and both players tell so."""
            video(integration, title, artUrl=server.url("orange.png"), volume=1.0, playbackStatus=PLAYING)
            video(brave_own, f"{title} - YouTube", playbackStatus=PLAYING)
            wait(900)

        def titles_during(*steps, after=1200):
            """Every title the capsule has while these steps are taken (each a
            pause in ms, or something to call), and for a while after."""
            titles[:] = [wisp.property("mediaTitle")]
            title_timer.start(20)
            for step in (*steps, after):
                wait(step) if isinstance(step, int) else step()
            title_timer.stop()
            return set(titles)

        def name_both(title):
            """The page changes the name of what it plays."""
            integration.set(track=title)
            brave_own.set(track=f"{title} - YouTube")

        heard_again()
        integration.set(volume=0.0)
        wait(500)
        video(integration, "Cyberia")
        video(brave_own, "Cyberia - YouTube")
        wait(800)
        video(integration, "Sixth video")
        brave_own.set(track="Sixth video - YouTube")
        wait(1000)
        check(wisp.property("mediaTitle") == "Cyberia" and media_player() is brave_own,
              f"a preview on a page the user muted: the song that plays there ({wisp.property('mediaTitle')})")

        # The preview starts under the music's title, which is the page's, and
        # the page names it late.
        for number, late in enumerate((250, 450, 900)):
            heard_again()
            name = f"Late video {number}"
            seen = titles_during(
                lambda: video(integration, name, track="Duvet", artUrl=server.url("teal.png"), volume=0.0), late,
                lambda: brave_own.set(track=f"{name} - YouTube"), 200, lambda: integration.set(track=name))
            check(seen == {"Duvet"} and media_player() is brave_own,
                  f"a preview the page names after {late} ms: the music's title throughout ({seen})")
        # Or never does: Pause is for the music, and Play too.
        heard_again()
        video(integration, "Unnamed video", track="Duvet", volume=0.0)
        wait(1000)
        check(media_player() is brave_own, "a preview the page never names: the buttons work the music")
        brave_own.set(playbackStatus=PAUSED)
        integration.set(playbackStatus=PAUSED)
        wait(500)
        check(media_player() is brave_own, "and still do with both paused")
        # The page names it before it plays, while it loads.
        heard_again()
        name_both("Early video")
        wait(1500)
        video(integration, "Early video", artUrl=server.url("teal.png"), volume=0.0)
        wait(100)
        early = wisp.property("mediaTitle")
        wait(1000)
        ok, why = cover_shown(ORANGE)
        check(ok and early == wisp.property("mediaTitle") == "Duvet" and media_player() is brave_own,
              f"a preview named before it plays: the music once it does ({early}, {wisp.property('mediaTitle')}, {why})")
        # Paused and played again during a preview: the page may leave its name
        # on the music.
        seen = titles_during(
            lambda: brave_own.set(playbackStatus=PAUSED), 700,
            lambda: brave_own.set(playbackStatus=PLAYING),
            lambda: video(integration, "Duvet", track="Early video", volume=1.0, playbackStatus=PLAYING))
        check(seen == {"Duvet"}, f"the music paused and played on, under the preview's name: its own title ({seen})")
        # A name the page corrects is taken, after a while.
        heard_again("Cyberia")
        name_both("Its real name")
        wait(5600)
        video(integration, "Seventh video", volume=0.0)
        wait(700)
        check(wisp.property("mediaTitle") == "Its real name",
              f"the page corrected the music's title: that one stays with a preview ({wisp.property('mediaTitle')})")
        # The music was paused before the preview starts, in the same tab.
        heard_again()
        integration.set(playbackStatus=PAUSED)
        brave_own.set(playbackStatus=PAUSED)
        wait(700)
        seen = titles_during(
            lambda: video(integration, "Eighth video", track="Duvet", volume=0.0, playbackStatus=PLAYING), 300,
            lambda: brave_own.set(track="Eighth video - YouTube"), 100,
            lambda: integration.set(track="Eighth video"))
        check(seen == {"Duvet"} and media_player() is brave_own,
              f"music paused, then a preview: still the music, for Play to go on with ({seen})")
        # That one, and a muted video in another tab, bring the tucked wisp out
        # no more than any other silence.
        heard_again()
        integration.set(playbackStatus=PAUSED)
        brave_own.set(playbackStatus=PAUSED)
        under(maximized)
        wait(4500)
        before = tucked()
        came_out = []
        controller.tuckedChanged.connect(lambda: came_out.append(tucked()))
        video(integration, "Muted elsewhere", volume=0.0, playbackStatus=PLAYING)
        wait(500)
        check(before and tucked() and not came_out,
              f"tucked, music paused, a muted video starts: it stays tucked ({before}, {came_out})")
        under()
        # The next song loads, with a preview left over from before.
        heard_again()
        video(integration, "Ninth video", volume=0.0)
        brave_own.set(track="Ninth video - YouTube")
        wait(500)
        integration.set(playbackStatus=PAUSED)
        seen = titles_during(lambda: brave_own.set(track="", length=0.0, playbackStatus=STOPPED), after=1000)
        check(seen == {"Duvet"} and media_player() is brave_own and wisp.property("mediaActive"),
              f"the next song loads: the last one stays a moment, not the preview ({seen})")
        wait(1500)
        check(not wisp.property("mediaActive"), "it takes long: the line, no preview")
        video(brave_own, "Twilight - YouTube", playbackStatus=PLAYING)
        wait(700)
        check(wisp.property("mediaTitle") == "Twilight - YouTube", f"it plays: its title ({wisp.property('mediaTitle')})")
        heard_again("Twilight")
        check(wisp.property("mediaTitle") == "Twilight", f"and as the integration has it ({wisp.property('mediaTitle')})")
        video(integration, "Fifth video", volume=0.0)
        brave_own.set(track="Fifth video - YouTube")
        wait(700)

        # Its tab is closed: the title must not come back with the next video.
        brave_own.set(playbackStatus=STOPPED)
        integration.set(playbackStatus=STOPPED)
        wait(2000)
        video(integration, "Silent clip", playbackStatus=PLAYING)
        video(brave_own, "Silent clip - YouTube", playbackStatus=PLAYING)
        wait(700)
        check(wisp.property("mediaTitle").startswith("Silent clip"),
              f"a closed tab's title stays gone ({wisp.property('mediaTitle')})")

        # Paused for long, the browser's player is let go; its page's title
        # and the turns its two players take don't bring it back.
        integration.set(track="Home / X", volume=1.0, playbackStatus=PAUSED)
        brave_own.set(track="Home / X", playbackStatus=PAUSED)
        settings(pauseHideDelay=1)
        wait(2500)
        check(not wisp.property("mediaActive"), "paused in the browser for long: the line")
        for title in ("(1) Home / X", "(2) Home / X", "Messages / X"):
            integration.set(track=title)
            brave_own.set(track=title)
            wait(400)
            check(not wisp.property("mediaActive"), f"the page's title is now {title!r}: still the line")
        # A muted video starts in another tab. That it plays is told a moment
        # before that it is muted.
        video(integration, "Muted video", volume=0.0, playbackStatus=PLAYING)
        wait(500)
        check(not wisp.property("mediaActive"), "a muted video in another tab: still the line")
        video(integration, "Messages / X", volume=1.0, playbackStatus=PLAYING)
        wait(500)
        check(wisp.property("mediaActive"), "it plays: the capsule")
        reset()
        # The tab is closed. Without the integration, the browser's player
        # stays, with no track.
        mpris_test.setProperty("players", [brave_own])
        mpris_test.setProperty("player", brave_own)
        video(brave_own, "Duvet - YouTube", playbackStatus=PLAYING)
        wait(900)
        seen = titles_during(lambda: brave_own.set(track="", artist="", artUrl="", length=0.0, playbackStatus=STOPPED),
                             after=1300)
        check(seen == {"Duvet - YouTube"}, f"the tab is closed: its title until the capsule goes ({seen})")
        wait(1000)
        check(not wisp.property("mediaActive"), "and then the line")
        browser_player_test.setProperty("player", None)
        mpris_test.setProperty("players", [])
        mpris_test.setProperty("player", browser_player)
        check(any(r.endswith("teal.png") for r in server.requests), "the web covers came from the server")
        mpris_test.setProperty("player", None)
        player.set(track="Midnight Drive", artist="Lumen Coast", artUrl=local_cover, playbackStatus=STOPPED)
        wait(2000)
        check(not wisp.property("mediaActive"), "covers done: line")

        # Another track picked in a paused player of another kind does.
        settings(pauseHideDelay=1)
        player.set(playbackStatus=PAUSED)
        mpris_test.setProperty("player", player)
        wait(3500)
        gone = not wisp.property("mediaActive")
        player.set(track="Another One")
        wait(400)
        check(gone and wisp.property("mediaActive"),
              f"a paused player let go, another track picked: shown (let go {gone}, now {wisp.property('mediaActive')})")
        mpris_test.setProperty("player", None)
        reset()

    if part("jobs"):
        # Jobs, downloads and notifications.

        # A copy that runs before Plasma's notification server is up: nothing.
        copy = notifications.add_job(
            summary="Copying", percentage=30, processedBytes=3.0e9, totalBytes=1.0e10, speed=1.2e8,
            totalFiles=1, text='<a href="file:///home/osman/big.iso">big.iso</a> to '
                              '<a href="file:///home/osman/Backup">Backup</a>',
            destUrl=QUrl("file:///home/osman/Backup"))
        wait(600)
        check(collapsed() == "line", "jobs wait for the notification server")

        # The server starts: the running copy shows, with a trail.
        notification_server.setProperty("valid", True)
        wait(1200)
        shot("8-job")
        check(collapsed() == "job", f"a running copy shows ({collapsed()})")
        check(abs(wisp.property("progress") - 0.3) < 0.01, f"trail at 30% ({wisp.property('progress')})")
        check(hit() == (cx - 150 - 8, 0, 316, 60), f"job capsule input area {hit()}")
        check(rests(1000), "copy with no progress change: nothing repaints")
        notifications.update(copy.row, percentage=60)
        check(frames_during(500) > 5, "progress change: the trail moves")
        wait(300)
        check(abs(wisp.property("progress") - 0.6) < 0.01, "trail at 60%")
        check(rests(1000), "trail settles: nothing repaints")

        # Hover: the job's details.
        move(cx, 25)
        wait(900)
        shot("9-job-expanded")
        check(wisp.property("expandedMode") == "job", "hover shows the job")
        check(hit() == (cx - 200 - 8, 0, 416, 132), f"expanded job input area {hit()}")
        shown_texts = " | ".join(t for t in texts() if t)
        check("Copying" in shown_texts and "big.iso to Backup" in shown_texts, f"job title and detail ({shown_texts})")
        check("2.8 GiB of 9.3 GiB" in shown_texts and "114 MiB/s" in shown_texts and "58 s left" in shown_texts,
              "amounts, speed and time left")

        pause = buttons("pause")
        check(len(pause) == 1, f"one pause button {pause}")
        if pause:
            click(*pause[0])
            wait(400)
        check(copy.log == ["suspend"], f"pause suspends the job {copy.log}")
        check(wisp.property("allPaused"), "the wisp knows the job is paused")
        shot("10-job-paused")
        resume = buttons("play")
        if resume:
            click(*resume[0])
            wait(400)
        check(copy.log == ["suspend", "resume"], f"resume resumes it {copy.log}")
        click(cx - 120, 40)
        wait(200)
        check(urls.opened == ["file:///home/osman/Backup"], f"click opens where it copies to {urls.opened}")
        copy.set(destUrl=QUrl("sftp://server/home/osman"))
        urls.opened.clear()
        click(cx - 120, 40)
        wait(200)
        check(urls.opened == [], f"a remote destination is not opened {urls.opened}")
        copy.set(destUrl=QUrl("file:///home/osman/Backup"))

        # A download in Brave as well: two things, a list on hover.
        tasks_test.setProperty("windows", [
            {"appId": "org.kde.dolphin", "pid": 300, "lastActivated": 0},
            {"appId": "brave-browser", "appName": "Brave", "pid": 500, "lastActivated": 0},
        ])
        launcher.set("brave-browser", 20, True)
        wait(900)
        check(activities() == ["Downloading", "Copying"], f"download listed first, as the newest {activities()}")
        check(wisp.property("expandedMode") == "list", "two things: a list")
        check(hit() == (cx - 210 - 8, 0, 436, 10 + 2 * 10 + 2 * 70 + 6 + 10), f"list input area {hit()}")
        shot("11-list")
        tasks_test.setProperty("activated", -1)
        click(cx - 120, 10 + 10 + 35)
        check(tasks_test.property("activated") == 1, "clicking the download raises Brave")

        # Music too: the job chip in the collapsed capsule, then everything in
        # the list.
        move(cx, 250)
        wait(800)
        mpris_test.setProperty("player", player)
        player.set(playbackStatus=PLAYING)
        wait(1200)
        check(collapsed() == "both", f"music and jobs ({collapsed()})")
        shot("12-music-and-jobs")
        moving = notifications.add_job(summary="Moving", percentage=10, totalFiles=3, text="3 files to Photos",
                                       destUrl=QUrl("file:///home/osman/Photos"))
        move(cx, 25)
        wait(1000)
        shot("13-list-music-and-jobs")
        check("and 1 more" in texts(), f"four things: three rows and one more ({[t for t in texts() if 'more' in t]})")
        cancel = buttons("close")
        check(len(cancel) == 1, f"a cancel button on the move (downloads have none) {cancel}")
        if cancel:
            click(*cancel[0])
            wait(600)
        check(moving.log == ["kill"] and "Moving" not in activities(), f"cancel stops the move {activities()}")
        move(cx, 250)
        wait(800)
        player.set(playbackStatus=STOPPED)
        mpris_test.setProperty("player", None)
        wait(2500)

        # The copy finishes: "Done", the full trail, a click opens the folder;
        # then it goes.
        broken = notifications.add_job(summary="Copying", percentage=50, text="photo.jpg to USB stick")
        wait(300)
        notifications.update(broken.row, jobState=0, jobError=28)  # KIO::ERR_DISK_FULL
        copy.set(effectiveDestUrl=QUrl("file:///home/osman/Backup/big.iso"))
        notifications.update(copy.row, percentage=100, jobState=0, jobError=0)
        launcher.set("brave-browser", 0, False)  # Brave hid its progress at 20%: cancelled
        wait(800)
        check(activities() == ["Failed", "Done"], f"cancelled and finished jobs linger {activities()}")
        check(wisp.property("progress") == 1, "all ended, one done: full trail")
        shot("14-done")
        urls.opened.clear()
        move(cx, 25)
        wait(900)
        shot("15-done-list")
        click(cx - 120, 10 + 10 + 70 + 6 + 35)
        wait(200)
        check(urls.opened == ["file:///home/osman/Backup"], f"a finished file opens its folder {urls.opened}")
        move(cx, 250)
        wait(3400)
        check(collapsed() == "line", f"after a few seconds: back to the line ({activities()})")
        check(rests(1000), "back to the line: nothing repaints")

        # A finished download lingers too.
        launcher.set("brave-browser", 40, True)
        wait(500)
        move(cx, 25)
        wait(900)
        shot("16-download-expanded")
        check(wisp.property("expandedMode") == "job", "one download, hovered: its details")
        move(cx, 250)
        wait(800)
        launcher.set("brave-browser", 100, True)
        wait(300)
        launcher.set("brave-browser", 0, False)
        wait(600)
        check(activities() == ["Download finished"], f"finished download {activities()}")
        wait(4200)
        check(collapsed() == "line", "finished download goes")

        # An app with a row for its job puts the same progress on its button in
        # the task manager: one row.
        copy = notifications.add_job(summary="Copying", percentage=40, text="big.iso to Backup")
        launcher.set("org.kde.dolphin", 40, True)
        launcher.set("brave-browser", 10, True)
        wait(700)
        check(sorted(activities()) == ["Copying", "Downloading"], f"a job and its app's progress: once {activities()}")
        launcher.set("brave-browser", 0, False)
        settings(showJobs=False)
        check(activities() == ["In progress"], f"jobs off: the app's progress {activities()}")
        reset()
        launcher.set("org.kde.dolphin", 0, False)
        notifications.remove(copy.row)
        wait(700)

        # A download that Plasma's browser extension tells of as a job, and that
        # ends a moment before the browser hides its own progress: shown once.
        download = notifications.add_job(app="Brave", desktop_entry="brave-browser", summary="Downloading",
                                         percentage=60, text="big.iso")
        launcher.set("brave-browser", 60, True)
        wait(700)
        launcher.set("brave-browser", 100, True)
        notifications.update(download.row, percentage=100, jobState=0, jobError=0)
        wait(1500)
        launcher.set("brave-browser", 0, False)
        seen = []
        for _ in range(50):
            seen += [title for title in activities() if title not in seen]
            wait(100)
        check(seen == ["Done"] and collapsed() == "line", f"a download that is a job too ends once ({seen}, {collapsed()})")

        # A job that tells no percentage: none shown, and a trail with no end.
        unknown = notifications.add_job(summary="Deleting", percentage=0, text="3 files")
        wait(700)
        check(collapsed() == "job" and not any("%" in t for t in texts()) and wisp.property("progress") == -1,
              f"no percentage: none shown ({texts()}, {wisp.property('progress')})")
        notifications.remove(unknown.row)
        wait(700)

    if part("notices"):
        # Notifications: a short glow, the same ones that pop up. The summary is
        # checked below; off here, to see the glow alone.
        controller.setProperty("notificationSummary", False)
        notifications.notify("Hello")
        wait(300)
        shot("17-glow")
        check(frames_during(300) > 5, "a notification: the wisp glows")
        wait(2000)
        check(rests(1000), "the glow ends")
        notifications.notify("Old one", age_ms=60000)
        check(frames_during(800) == 0, "an old notification: no glow")
        notifications.notify("Quiet", urgency=notifications_stub.LOW)
        check(frames_during(800) > 5, "low priority: glows, as Plasma shows its popup")
        wait(2500)
        notifications.low_priority_popups = False
        notifications.settingsChanged.emit()
        quieter = notifications.notify("Quieter", urgency=notifications_stub.LOW)
        check(frames_during(800) == 0, "low priority, its popups off in Plasma: no glow")
        notifications.remove(quieter)
        notifications.low_priority_popups = True
        notifications.settingsChanged.emit()
        notification_server.setProperty("inhibited", True)
        wait(200)
        notifications.notify("Shh")
        check(frames_during(800) == 0, "Do Not Disturb: no glow")
        notifications.notify("Fire", urgency=notifications_stub.CRITICAL)
        check(frames_during(600) > 5, "Do Not Disturb, critical: glows like its popup shows")
        wait(2500)
        notification_server.setProperty("inhibited", False)
        controller.setProperty("notificationSummary", True)
        wait(200)

        # The notification summary: icon, title, app and the start of the text,
        # for five seconds.
        tasks_test.setProperty("windows", [
            {"appId": "firefox", "pid": 100, "lastActivated": 0},
            {"appId": "org.telegram.desktop", "appName": "Telegram", "pid": 800, "lastActivated": 0},
        ])
        notifications.notify("Yeni mesaj", **chat)
        wait(900)
        shot("18-notice")
        check(notice_shown(), "a notification: its summary shows")
        check(hit() == (cx - 190 - 8, 0, 396, 10 + 52 + 10), f"summary input area {hit()}")
        shown_texts = texts()
        check("Yeni mesaj" in shown_texts and "Telegram" in shown_texts, f"title and app name ({shown_texts})")
        body = [t for t in shown_texts if t.startswith("Ay\u015fe: Yar\u0131n")]
        check(body and "<" not in body[0] and "& kahve" in body[0] and "  " not in body[0],
              f"the body as plain text on one line ({body})")
        body_item = [item for item in items() if item.metaObject().className().startswith("QQuickText")
                     and shown(item) and str(item.property("text")).startswith("Ay\u015fe")]
        check(body_item and body_item[0].property("truncated"), "a long body is cut to fit")
        wait(1700)
        check(rests(800), "summary at rest, after the glow: nothing repaints")
        wait(2000)
        check(soon(lambda: not notice_shown() and collapsed() == "line"), "after five seconds: back to the line")
        wait(800)
        check(rests(800), "back to the line: nothing repaints")

        # Hovering keeps it; it goes soon after the pointer leaves.
        notifications.notify("Uzun okuma", **chat)
        wait(500)
        move(cx, 30)
        wait(6000)
        check(notice_shown(), "hovered: the summary stays")
        move(cx, 250)
        wait(2600)
        check(not notice_shown(), "pointer gone: the summary goes")

        # A click raises the app and closes the summary.
        notifications.notify("T\u0131kla", **chat)
        wait(800)
        tasks_test.setProperty("activated", -1)
        click(cx - 120, 10 + 26)
        wait(300)
        check(tasks_test.property("activated") == 1 and not notice_shown(), "click raises Telegram and closes it")
        move(cx, 250)
        wait(800)

        # A notification with no icon and no text: a bell and its title.
        notifications.notify("Pil zay\u0131f", app="Power")
        wait(900)
        shot("19-notice-plain")
        check(notice_shown() and "Pil zay\u0131f" in texts(), "no icon, no body: the title alone")
        controller.setProperty("notificationSummary", False)
        wait(200)
        check(not notice_shown(), "summary turned off: the one showing goes")
        controller.setProperty("notificationSummary", True)
        wait(800)

        # Over the music: the summary for a moment, then the music again.
        mpris_test.setProperty("player", player)
        player.set(playbackStatus=PLAYING)
        wait(1300)
        notifications.notify("M\u00fczi\u011fin \u00fcst\u00fcnde", **chat)
        wait(900)
        shot("20-notice-over-music")
        check(notice_shown() and wisp.property("mediaActive"), "summary over the music, which keeps playing")
        check(hit() == (cx - 198, 0, 396, 72), f"summary input area over music {hit()}")
        wait(4600)
        check(not notice_shown() and collapsed() == "media", f"then the music capsule again ({collapsed()})")

        # The open capsule under the pointer: only the glow, the controls stay.
        move(cx, 25)
        wait(900)
        notifications.notify("Rahats\u0131z etme", **chat)
        wait(300)
        check(not notice_shown() and wisp.property("expanded"), "open capsule: no summary, controls stay")
        check(frames_during(300) > 5, "open capsule: it still glows")
        move(cx, 250)
        wait(2500)
        player.set(playbackStatus=STOPPED)
        mpris_test.setProperty("player", None)
        wait(2000)

        # Do Not Disturb: no summary, as there is no popup.
        notification_server.setProperty("inhibited", True)
        wait(200)
        notifications.notify("Sessiz", **chat)
        wait(600)
        check(not notice_shown(), "Do Not Disturb: no summary")
        notification_server.setProperty("inhibited", False)
        wait(600)
        check(not notice_shown(), "Do Not Disturb off: earlier notifications do not come back")

        # A title is plain text: what looks like markup in it stays.
        notifications.notify("vector<int> build: a < b &amp; c", app="Konsole")
        wait(900)
        check("vector<int> build: a < b &amp; c" in texts(), f"a title with angle brackets, whole ({texts()})")
        wait(5000)

    if part("settings"):
        # The settings, changed while the wisp runs.
        check(defaults["position"] == 0 and defaults["sizePercent"] == 100 and defaults["glowPercent"] == 100
              and defaults["pauseHideDelay"] == 120, "settings start at their defaults")

        # Bottom center: the wisp sits at the bottom edge and grows upward.
        settings(position=3, edgeOffset=20)
        h = window.height()
        check(h == 310 + 20, f"bottom: room for the offset ({h})")
        check(hit() == (cx - 88, h - 2 - 10, 176, 10 + 2), f"bottom: input area from the line to the edge {hit()}")
        shot("20-bottom-idle")
        play()
        check(hit() == (cx - 158, h - 20 - 40 - 10, 316, 10 + 40 + 20), f"bottom: capsule grows upward {hit()}")
        move(cx, h - 40)
        wait(900)
        check(wisp.property("expanded"), "bottom: hover expands it")
        check(hit() == (cx - 208, h - 20 - 124 - 10, 416, 10 + 124 + 20), f"bottom: expanded upward {hit()}")
        shot("21-bottom-expanded")
        # Out of the way of every position.
        move(2, 150)
        wait(800)

        # The corners.
        settings(position=1, edgeOffset=10)
        check(hit() == (24 - 8, 0, 316, 60), f"top left: the capsule starts at the left {hit()}")
        shot("22-top-left")
        settings(position=2)
        check(hit() == (window.width() - 24 - 300 - 8, 0, 316, 60), f"top right: ends at the right {hit()}")
        shot("23-top-right")
        reset()

        # Larger: the window grows, the input area follows the shown size.
        settings(sizePercent=150)
        cx = window.width() // 2
        check(window.width() == 720 + 48, f"150%: the window grows ({window.width()})")
        check(hit() == (cx - 150 * 1.5 - 12, 0, 474, 10 + 60 + 15), f"150%: capsule input area {hit()}")
        shot("24-large")
        stop()
        check(hit() == (cx - 80 - 12, 0, 184, 2 + 15), f"150%: the line keeps its length on screen {hit()}")
        reset()
        cx = window.width() // 2

        # Line length and thickness.
        settings(lineLength=240, lineThickness=6)
        check(hit() == (cx - 120 - 8, 0, 256, 6 + 10), f"a longer, thicker line {hit()}")
        shot("25-long-line")
        reset()

        # The idle line hidden: nothing shows and every click goes through, until
        # something happens.
        settings(hideIdleLine=True)
        check(window.property("inputRect").width() == 0, "hidden line: no input area")
        check(alpha_at(cx, 0) == 0, "hidden line: nothing drawn")
        check(rests(800), "hidden line: nothing repaints")
        notifications.notify("Hello again")
        wait(300)
        check(alpha_at(cx, 12) > 0, "hidden line: a notification shows it while it glows")
        wait(600)
        shot("26-hidden-line-notice")
        check(hit()[2] == 396, f"hidden line: the summary takes the pointer {hit()}")
        wait(4800)
        check(alpha_at(cx, 0) > 0 and hit()[2] == 176, f"hidden line: a missed notification keeps it there {hit()}")
        move(cx, 5)
        wait(900)
        check(notice_shown() and "Hello again" in texts(), f"hovered: shows what was missed ({texts()})")
        move(cx, 250)
        wait(3600)
        check(alpha_at(cx, 0) == 0 and window.property("inputRect").width() == 0,
              "hidden line: gone again once someone looked")
        settings(notificationSummary=False)
        notifications.notify("Glow only")
        wait(300)
        check(alpha_at(cx, 0) > 0, "hidden line, summary off: shown while it glows")
        wait(2500)
        check(alpha_at(cx, 0) == 0, "hidden line, summary off: gone again after the glow")
        play()
        check(hit() == (cx - 158, 0, 316, 60), f"hidden line: music still shows the capsule {hit()}")
        stop()
        reset()

        # Glow off and stronger.
        play()
        below = (cx, 10 + 40 + 8)
        glow_alpha = alpha_at(*below)
        settings(glowPercent=0)
        check(glow_alpha > 0 and alpha_at(*below) == 0, f"glow off: no glow under the capsule ({glow_alpha})")
        # After the bottom and corner positions, the seam is still a thin line at
        # the top (switching anchors once pinned it to the capsule's height).
        glass = window.grabWindow().pixelColor(cx, 10 + 6)
        check(glass.lightness() < 120, f"glow off: the seam is still thin after moving the wisp ({glass.name()})")
        shot("27-no-glow")
        settings(glowPercent=150)
        check(alpha_at(*below) > glow_alpha, "glow 150%: a stronger glow")
        reset()

        # The accent color.
        check(accent_is(ORANGE), f"accent from the cover by default ({accent()})")
        settings(accentSource=1)
        check(accent() == "#3daee9", "system accent, even with a cover")
        settings(accentSource=2, customAccent=QColor("#e040a0"))
        check(accent() == "#e040a0", "custom accent")
        stop()
        check(accent() == "#e040a0", "custom accent without music")
        reset()

        # Sources off.
        play()
        settings(showMedia=False)
        check(collapsed() == "line", "music off: the line, though music plays")
        settings(showMedia=True)
        check(collapsed() == "media", "music on again: the capsule")
        stop()
        job = notifications.add_job(summary="Copying", percentage=20, text="a.txt to Documents")
        launcher.set("brave-browser", 30, True)
        wait(900)
        check(sorted(activities()) == ["Copying", "Downloading"], f"a copy and a download {activities()}")
        settings(showJobs=False)
        check(activities() == ["Downloading"], f"jobs off: only the download {activities()}")
        settings(showDownloads=False)
        check(collapsed() == "line", "jobs and downloads off: the line")
        settings(showJobs=True)
        check(activities() == ["Copying"], f"jobs on again {activities()}")
        notifications.update(job.row, jobState=0, jobError=0, percentage=100)
        launcher.set("brave-browser", 0, False)
        reset()
        wait(4500)
        settings(notificationGlow=False, notificationSummary=False)
        notifications.notify("Unseen")
        check(frames_during(800) == 0, "notification glow and summary off: nothing")
        settings(notificationSummary=True)
        notifications.notify("Summary only")
        wait(900)
        check(wisp.property("noticeShown"), "glow off: the summary still shows")
        settings(notificationSeconds=1)
        notifications.notify("Short one")
        wait(1600)
        check(not wisp.property("noticeShown"), "one-second summary goes after a second")
        reset()

        # Paused media goes back to the line after the delay.
        settings(pauseHideDelay=1)
        play()
        player.set(playbackStatus=PAUSED)
        wait(500)
        check(collapsed() == "media", "just paused: still the capsule")
        wait(2500)
        check(collapsed() == "line", "paused past the delay: the line")
        player.set(playbackStatus=PLAYING)
        wait(600)
        check(collapsed() == "media", "playing again: the capsule")
        stop()
        reset()

        # A full-screen window on the wisp's screen hides it.
        elsewhere = screen.translated(screen.width(), 0)
        play()
        tasks_test.setProperty("windows", [{"appId": "mpv", "pid": 700, "lastActivated": 0, "fullScreen": True,
                                            "screen": screen}])
        tasks_test.setProperty("active", 0)
        wait(600)
        check(window.property("inputRect").width() == 0 and not stage.isVisible(), "full screen: hidden")
        settings(hideOnFullScreen=False)
        check(stage.isVisible() and hit()[2] == 316, "full screen, hiding off: shown")
        reset()
        tasks_test.setProperty("windows", [{"appId": "mpv", "pid": 700, "lastActivated": 0, "fullScreen": True,
                                            "screen": elsewhere}])
        wait(600)
        check(stage.isVisible(), "full screen on another screen: shown")
        tasks_test.setProperty("windows", [{"appId": "mpv", "pid": 700, "lastActivated": 0, "fullScreen": False,
                                            "screen": screen}])
        wait(600)
        check(stage.isVisible() and hit()[2] == 316, "not full screen: shown")
        tasks_test.setProperty("active", -1)
        stop()


    if part("looks"):
        # Light and dark. By default the wisp follows the color scheme, which is
        # dark in the preview.
        check(defaults["colorMode"] == 0 and wisp.property("dark"), "follows the color scheme: dark by default")
        # Inside the capsule, between the title and the bar meter.
        on_glass = (cx + 40, 10 + 32)
        for mode in ("dark", "light"):
            forget()
            settings(systemDark=mode == "dark")
            check(wisp.property("dark") == (mode == "dark"), f"{mode} color scheme: {mode} wisp")
            shot(f"28-{mode}-idle")
            check(rests(800), f"{mode}: the idle line rests, nothing repaints")
            play()
            shot(f"29-{mode}-playing")
            glass = color_at(*on_glass)
            title = text_item("Midnight Drive")
            title_color = QColor(title.property("color")) if title else QColor()
            if mode == "dark":
                check(glass.lightness() < 60, f"dark: dark glass ({glass.name()})")
                check(title_color.lightness() > 200, f"dark: light text ({title_color.name()})")
            else:
                check(glass.lightness() > 200, f"light: light glass ({glass.name()})")
                check(title_color.lightness() < 60, f"light: dark text ({title_color.name()})")
            seam = color_at(cx, 10)
            check(abs(seam.lightness() - glass.lightness()) > 25 or seam.hslSaturation() > 80,
                  f"{mode}: the seam stands out from the glass ({seam.name()} on {glass.name()})")
            move(cx, 25)
            wait(900)
            shot(f"30-{mode}-expanded")
            move(cx, 250)
            wait(800)
            stop()
            job = notifications.add_job(summary="Copying", percentage=45, processedBytes=4.5e8, totalBytes=1.0e9,
                                        speed=5.0e7, text="photos.zip to Backup")
            wait(900)
            shot(f"31-{mode}-job")
            move(cx, 25)
            wait(900)
            shot(f"32-{mode}-job-expanded")
            move(cx, 250)
            notifications.update(job.row, jobState=0, jobError=0, percentage=100)
            wait(4800)
            settings(notificationSummary=True)
            notifications.notify("Yeni mesaj", **chat)
            wait(900)
            shot(f"33-{mode}-notice")
            wait(5000)

        # The setting wins over the color scheme, and takes effect at once.
        settings(systemDark=False, colorMode=2)
        check(wisp.property("dark"), "Dark: dark even with a light color scheme")
        settings(systemDark=True, colorMode=1)
        check(not wisp.property("dark"), "Light: light even with a dark color scheme")
        play()
        settings(colorMode=2)
        check(color_at(*on_glass).lightness() < 60, "switched while showing: the capsule turns dark at once")
        # The accent, glow and size settings work in light mode too.
        settings(colorMode=1, accentSource=2, customAccent=QColor("#e040a0"), glowPercent=150, sizePercent=120)
        cx = window.width() // 2
        check(accent() == "#e040a0" and not wisp.property("dark"), "light: custom accent")
        shot("34-light-custom-accent")
        play()
        bars = [item for item in items() if item.metaObject().className().startswith("EqBars") and shown(item)]
        ink = QColor(bars[0].property("color")) if bars else QColor()
        check(ink.lightness() < 120 and abs(ink.hslHue() - QColor("#e040a0").hslHue()) <= 2,
              f"light: text in a deeper shade of the same accent ({ink.name()})")
        stop()
        reset()
        settings(systemDark=True)
        cx = window.width() // 2


    if part("windows"):
        # A window under the wisp, such as a maximized browser with its tabs along
        # the top: the wisp steps aside by default.
        under(maximized)
        check(tucked() and wisp.property("tucked"), "a maximized window: tucked")
        check(window.property("inputRect").width() == 0, "tucked: every click goes to the window")
        check(wisp.property("height") == 2, f"tucked: a slim line ({wisp.property('height')})")
        check(wisp.property("y") == 0 and alpha_at(cx, 0) > 0, f"tucked: the line lies at the screen edge ({wisp.property('y')})")
        check(rests(800), "tucked: nothing repaints")
        shot("40-tucked")
        # Music comes out for a few seconds, then goes back to the line.
        play()
        check(collapsed() == "media" and hit()[2] == 316, f"tucked, music starts: it comes out {hit()}")
        ok, why = cover_shown(ORANGE)
        check(ok, f"tucked, music starts: its cover is drawn ({why})")
        shot("41-tucked-peek")
        wait(4000)
        check(tucked() and collapsed() == "line" and window.property("inputRect").width() == 0,
              "then tucked again, as the line")
        check(alpha_at(cx, 0) > 0, "tucked music: the line stays lit")
        check(rests(800), "tucked music: nothing repaints")
        player.set(playbackStatus=PAUSED)
        wait(300)
        check(not tucked() and collapsed() == "media", "pause: out again")
        # The pointer keeps it out, and it goes soon after the pointer leaves.
        move(cx, 30)
        wait(4500)
        check(not tucked() and wisp.property("expanded"), "hovered: it stays out, open")
        move(2, 150)
        wait(2300)
        check(tucked(), "pointer gone: tucked again")
        # The keyboard shortcut brings it out and puts it back.
        controller.peek()
        wait(600)
        check(not tucked() and hit()[2] == 316, "shortcut: out")
        controller.peek()
        wait(600)
        check(tucked(), "shortcut again: tucked")
        stop()
        # A notification's summary still shows.
        settings(notificationGlow=False)
        notifications.notify("Tucked notice")
        wait(900)
        check(wisp.property("noticeShown") and hit()[2] == 396, f"tucked: a summary still shows {hit()}")
        wait(5500)
        check(tucked() and window.property("inputRect").width() == 0, "and goes back to the tucked line")
        reset()
        # Windows that are not under it.
        spot = window.property("zone")
        under({"geometry": QRect(cx, 300, 600, 400)})
        check(not tucked() and hit()[2] == 176, f"a window lower down: not tucked {hit()}")
        under({"geometry": QRect(0, 0, round(spot.x()) - 4, 900)})
        check(not tucked(), "a window at the top, beside the wisp: not tucked")
        under(dict(maximized, minimized=True))
        check(not tucked(), "a minimized window: not tucked")
        beside = screen.translated(screen.width(), 0).toRect()
        under({"geometry": beside, "maximized": True, "screen": beside})
        check(not tucked(), "a maximized window on another screen: not tucked")
        # A top panel: maximized windows start below it, and so does the wisp.
        under({"geometry": QRect(0, 44, screen.width(), screen.height() - 84), "maximized": True})
        check(tucked() and maximized_top() == 44, "below a top panel: tucked")
        under({"geometry": QRect(500, 120, 900, 600)})
        check(not tucked(), "a window clear of the wisp below the panel: not tucked")
        controller.setProperty("availableScreenRect", QRectF(0, 30, screen.width(), screen.height() - 30))
        controller.setProperty("availableScreen", screen)
        under({"geometry": QRect(500, 60, 900, 600)})
        check(tucked(), "the desktop's free area: the wisp's spot is below its 30 px panel")
        # The widget is on the desktop of another screen than the wisp.
        controller.setProperty("availableScreen", QRectF(screen.width(), 0, 1000, 700))
        check(maximized_top() == 44, f"another screen's free area says nothing about this one ({maximized_top()})")
        controller.setProperty("availableScreenRect", QRectF())
        # Make room: a strip as tall as the capsule is reserved, nothing tucks.
        under(maximized)
        settings(underWindow=1)
        check(window.property("reservedSize") == 10 + 40 + 6 and not tucked(),
              f"make room: reserves {window.property('reservedSize')} px")
        settings(position=1)
        check(window.property("reservedSize") == 0 and tucked(), "make room in a corner: steps aside instead")
        settings(position=0, underWindow=2)
        check(window.property("reservedSize") == 0 and not tucked() and hit()[2] == 176, f"stay on top: as before {hit()}")
        reset()
        check(window.property("reservedSize") == 0 and tucked(), "step aside is the default")
        under()
        check(not tucked() and hit()[2] == 176, f"the window gone: the line takes the pointer again {hit()}")
        # Showing the desktop hides the windows without minimizing them.
        under(maximized)
        check(tucked(), "a maximized window again: tucked")
        kwindowsystem.setProperty("showingDesktop", True)
        wait(500)
        check(not tucked() and hit()[2] == 176, f"desktop shown: not tucked, the line takes the pointer {hit()}")
        kwindowsystem.setProperty("showingDesktop", False)
        wait(500)
        check(tucked(), "windows back: tucked again")
        # A switch to an empty desktop may come only as a new layout.
        tasks_test.setProperty("changeSignal", "layoutChanged")
        under()
        check(not tucked(), "switched to an empty desktop: not tucked")
        under(maximized)
        check(tucked(), "and back: tucked")
        tasks_test.setProperty("changeSignal", "rows")
        under()
        # One browser window through a working day, each change told the way
        # Plasma's model tells it (rows come and go, data changes for one role),
        # and each step checked on screen: the slim line at the edge taking no
        # clicks, or the idle line taking the pointer again.
        def looks():
            r = window.property("inputRect")
            if r.width() == 0 and wisp.property("height") == 2 and alpha_at(cx, 0) > 0:
                return "tucked"
            if round(r.width()) == 176 and wisp.property("height") == 2 and alpha_at(cx, 0) > 0:
                return "line"
            return f"neither (height {wisp.property('height')}, input {hit()}, alpha {alpha_at(cx, 0)})"

        def day(what, expected, **brave):
            brave = {"id": "brave", "appId": "brave-origin", "pid": 500, "lastActivated": 0, **maximized, **brave}
            tasks_test.setProperty("windows", [] if brave.get("closed") else [brave])
            wait(900)
            seen = looks()
            check(seen == expected, f"{what}: {expected} ({seen})")

        def desktop(name, activity="activity-1"):
            tasks_test.setProperty("currentDesktop", name)
            tasks_test.setProperty("currentActivity", activity)

        tasks_test.setProperty("sent", {})
        day("a maximized window", "tucked")
        day("minimized", "line", minimized=True)
        day("restored", "tucked")
        day("moved lower down", "line", geometry=QRect(300, 400, 900, 500), maximized=False)
        day("maximized again", "tucked")
        day("sent to desktop 2", "line", desktop="desktop-2")
        desktop("desktop-2")
        day("followed to desktop 2", "tucked", desktop="desktop-2")
        desktop("desktop-1")
        day("back on desktop 1, the window left on 2", "line", desktop="desktop-2")
        day("on every desktop", "tucked", desktop="all")
        desktop("desktop-1", "activity-2")
        day("another activity", "line")
        desktop("desktop-1")
        day("back to its activity", "tucked")
        kwindowsystem.setProperty("showingDesktop", True)
        day("desktop shown", "line")
        kwindowsystem.setProperty("showingDesktop", False)
        day("desktop shown no more", "tucked")
        day("closed", "line", closed=True)
        sent = tasks_test.property("sent").toVariant() if hasattr(tasks_test.property("sent"), "toVariant") \
            else tasks_test.property("sent")
        check(sent.get("rowsRemoved", 0) >= 2 and sent.get("rowsInserted", 0) >= 2 and sent.get("dataChanged", 0) >= 2
              and "layoutChanged" not in sent, f"the day came as rows and data changes, as in Plasma ({sent})")
        # Two windows: the wisp waits for both to go.
        tasks_test.setProperty("windows", [dict({"id": "a", "appId": "konsole", "pid": 1}, **maximized),
                                           dict({"id": "b", "appId": "dolphin", "pid": 2}, **maximized)])
        wait(900)
        check(looks() == "tucked", f"two windows: tucked ({looks()})")
        tasks_test.setProperty("windows", [dict({"id": "b", "appId": "dolphin", "pid": 2}, **maximized)])
        wait(900)
        check(looks() == "tucked", f"one of two closed: still tucked ({looks()})")
        tasks_test.setProperty("windows", [])
        wait(900)
        check(looks() == "line", f"both closed: the line ({looks()})")

        # A full-screen video hides with the rest when the desktop is shown.
        under({"geometry": screen.toRect(), "fullScreen": True})
        tasks_test.setProperty("active", 0)
        wait(500)
        full = window.property("hidden")
        kwindowsystem.setProperty("showingDesktop", True)
        wait(500)
        check(full and not window.property("hidden"), f"full screen hides it, desktop shown brings it back ({full})")
        kwindowsystem.setProperty("showingDesktop", False)
        tasks_test.setProperty("active", -1)
        under()

        # A window elsewhere that demands attention: Plasma's model lists it,
        # but it is not under the wisp.
        under(dict(maximized, desktop="desktop-2", attention=True))
        check(not tucked(), "a window on another desktop that demands attention: not tucked")
        under(dict(maximized, activity="activity-2", attention=True))
        check(not tucked(), "nor one on another activity")
        under(dict(maximized, attention=True))
        check(tucked(), "one that is here: tucked")

        # News brings the tucked wisp out: a job that ends, too.
        stop()
        copy = notifications.add_job(summary="Copying", percentage=20, text="a.txt to Documents")
        wait(700)
        check(not tucked(), "tucked, a copy starts: out")
        wait(4200)
        check(tucked(), "then tucked again")
        notifications.update(copy.row, jobState=0, jobError=0, percentage=100)
        wait(700)
        check(not tucked() and any("Done" in t for t in texts()), f"the copy is done: out again ({texts()})")
        wait(4500)
        launcher.set("brave-browser", 40, True)
        wait(5000)
        check(tucked(), "a download, after a while: tucked")
        launcher.set("brave-browser", 100, True)
        launcher.set("brave-browser", 0, False)
        wait(700)
        check(not tucked() and any("Download finished" in t for t in texts()), f"the download is done: out again ({texts()})")
        wait(4500)
        # And a calendar event that is due, even with the glow off.
        settings(notificationGlow=False)
        now = QDateTime.currentMSecsSinceEpoch()
        calendar_test.setProperty("events", [{"title": "Standup", "start": now + 5 * 60000, "end": now + 20 * 60000}])
        controller.setProperty("calendarEvents", True)
        wait(900)
        check(not tucked() and collapsed() == "event", f"an event is due: out ({collapsed()})")
        wait(4500)
        check(tucked(), "then tucked again")
        controller.setProperty("calendarEvents", False)
        calendar_test.setProperty("events", [])
        reset()
        under()

        # Far from the edge, there may be a title bar in between: only the wisp
        # itself takes the pointer. The line stays at the edge.
        forget()
        settings(underWindow=2, edgeOffset=60)
        check(hit() == (cx - 88, 0, 176, 12), f"60 px from the edge: the line stays at the edge {hit()}")
        play()
        check(hit() == (cx - 158, 50, 316, 60), f"60 px from the edge: the input area stays with the capsule {hit()}")
        settings(edgeOffset=20)
        check(hit() == (cx - 158, 0, 316, 70), f"20 px: it reaches the edge {hit()}")
        stop()
        reset()

        # Making room takes effect with the next frame, so there has to be one.
        for value, what in ((1, "on"), (2, "off")):
            frames[0] = 0
            controller.setProperty("underWindow", value)
            wait(400)
            check(frames[0] > 0, f"make room {what}: a frame carries it to the compositor ({frames[0]})")
        reset()

        # A long line, on its whole length, and widened by the pointer.
        for percent in (100, 50):
            settings(lineLength=600, sizePercent=percent)
            middle = window.width() // 2
            move(middle, 5)
            wait(800)
            ends = (alpha_at(1, 1), alpha_at(window.width() - 2, 1))
            check(max(ends) < 40, f"a 600 px line, hovered, at {percent}%: fades out within the window {ends}")
            move(middle, 250)
            check(window.property("zone").width() >= 600, f"and counts as under a window where it is ({window.property('zone')})")
        reset()
        move(cx, 250)

        # Removed (Plasma keeps the widget until its "Undo" notification closes).
        controller.setProperty("removed", True)
        wait(200)
        check(not window.isVisible(), "removed: gone at once")
        controller.setProperty("removed", False)
        wait(400)
        check(window.isVisible(), "undone: back")

    if part("calendar"):
        # Right-clicking the wisp asks for the settings.
        asked = []
        controller.configureRequested.connect(lambda: asked.append(True))
        QTest.mouseClick(window, Qt.RightButton, Qt.NoModifier, QPoint(cx, 8))
        wait(200)
        check(asked == [True], "right-click opens the settings")
        left = []
        controller.configureRequested.connect(lambda: left.append(True))
        click(cx, 8)
        wait(200)
        check(not left, "a left click does not")

        # Calendar: off by default, and then the plugin is not even loaded.
        move(cx, 250)
        wait(900)
        check(calendar_test.property("loads") == 0, "calendar off: the plugin is not loaded")

        minute = 60000
        now = QDateTime.currentMSecsSinceEpoch()
        midnight = QDateTime(QDateTime.currentDateTime().date(), QTime(0, 0)).toMSecsSinceEpoch()
        meet = "https://meet.google.com/abc-defg-hij"
        calendar_test.setProperty("events", [
            {"title": "Haftalık plan", "description": f"Katıl: {meet}.", "start": now + 7 * minute + 30000,
             "end": now + 37 * minute, "allDay": False, "color": "#4285f4"},
            {"title": "Öğle yemeği", "description": "", "start": now + 3 * 60 * minute,
             "end": now + 4 * 60 * minute, "allDay": False, "color": ""},
            {"title": "Tatil", "description": "", "start": midnight, "end": midnight + 24 * 60 * minute - 1,
             "allDay": True, "color": ""},
        ])
        controller.setProperty("calendarEvents", True)
        wait(1300)
        shot("35-event")
        check(calendar_test.property("loads") == 1, "calendar on: the plugin is loaded once")
        check(collapsed() == "event", f"an event in eight minutes: its capsule ({collapsed()})")
        shown_texts = texts()
        check("Haftalık plan" in shown_texts and "8 min" in shown_texts, f"title and countdown ({shown_texts})")
        check("Tatil" not in shown_texts, "all-day events do not show")
        check(frames_during(800) > 5, "an event comes up: a glow")
        wait(2000)
        check(rests(800), "event at rest, after the glow: nothing repaints")

        move(cx, 25)
        wait(900)
        shot("36-event-expanded")
        check(wisp.property("expandedMode") == "event", "hovered: the event opens")
        shown_texts = texts()
        check("in 8 min" in shown_texts and "Join" in shown_texts, f"countdown and Join ({shown_texts})")
        check(any(t.startswith("Next: ") and "Öğle yemeği" in t for t in shown_texts), "the next event")
        check(any("Google Meet" in t for t in shown_texts), "the meeting service")
        urls.opened.clear()
        join_text = [i for i in items() if shown(i) and i.metaObject().className().startswith("QQuickText")
                     and i.property("text") == "Join"]
        if join_text:
            click(*center(join_text[0]))
        wait(300)
        check(urls.opened == [meet], f"Join opens the meeting ({urls.opened})")

        hide = button("Hide this event")
        check(hide is not None, "a button hides the event")
        if hide is not None:
            click(*center(hide))
        move(cx, 250)
        wait(1500)
        check(collapsed() == "line" and not wisp.property("eventActive"), f"hidden: back to the line ({collapsed()})")

        # A link that is not a meeting's is not opened; the capsule opens the
        # meeting with a click.
        calendar_test.setProperty("events", [
            {"title": "Standup", "description": "Notlar: https://example.com/notes", "start": now + 2 * minute,
             "end": now + 17 * minute, "allDay": False, "color": ""},
            {"title": "Müşteri", "description": "https://us02web.zoom.us/j/123?pwd=x", "start": now + 4 * minute,
             "end": now + 34 * minute, "allDay": False, "color": "#e67c73"},
        ])
        wait(900)
        check(wisp.property("calendarEvent").toVariant()["title"] == "Standup" and wisp.property("eventLink") == "",
              "a notes link is not a meeting link")
        urls.opened.clear()
        click(cx, 10 + 26)
        wait(300)
        check(urls.opened == [], "no meeting link: a click opens nothing")
        move(cx, 250)
        wait(900)

        # An event and a job, without music: the pointer opens the list, which
        # takes a moment to show. A click until then was meant for the event.
        meeting = {"title": "M\u00fc\u015fteri", "description": "https://us02web.zoom.us/j/123?pwd=x",
                   "start": now + 4 * minute, "end": now + 34 * minute, "allDay": False, "color": "#e67c73"}
        copy = notifications.add_job(summary="Copying", percentage=30, text="big.iso to Backup")
        calendar_test.setProperty("events", [meeting])
        wait(2500)
        join = buttons("video")
        urls.opened.clear()
        if collapsed() == "event" and join:
            move(*join[0])
            wait(60)
            click(*join[0])
        wait(300)
        check(urls.opened == ["https://us02web.zoom.us/j/123?pwd=x"] and wisp.property("expandedMode") == "list",
              f"Join, as soon as the pointer is there ({urls.opened}, {wisp.property('expandedMode')})")
        move(cx, 250)
        notifications.remove(copy.row)
        wait(900)

        # With music, the event is the chip, and hovering lists both.
        play()
        calendar_test.setProperty("events", [
            {"title": "Müşteri", "description": "https://us02web.zoom.us/j/123?pwd=x", "start": now + 4 * minute,
             "end": now + 34 * minute, "allDay": False, "color": "#e67c73"},
        ])
        wait(900)
        shot("37-event-chip-over-music")
        check(collapsed() == "both", f"music and an event: the chip ({collapsed()})")
        check(any(t in ("3 min", "4 min") for t in texts()), f"the chip counts down ({texts()})")
        move(cx, 25)
        wait(900)
        shot("37-event-and-music-list")
        check(wisp.property("expandedMode") == "list" and "M\u00fc\u015fteri" in texts() and "Midnight Drive" in texts()
              and any("Zoom" in t for t in texts()), f"hovered: the event and the music ({texts()})")
        urls.opened.clear()
        join = button("Join")
        if join is not None:
            click(*center(join))
        wait(200)
        check(urls.opened == ["https://us02web.zoom.us/j/123?pwd=x"], f"Join, over music ({urls.opened})")
        # The row itself joins, the music's raises its player.
        click(cx - 60, 10 + 10 + 35)
        wait(200)
        check(len(urls.opened) == 2, f"a click on the event joins too ({urls.opened})")
        tasks_test.setProperty("windows", [{"appId": "org.kde.elisa", "pid": 4242, "lastActivated": 0}])
        tasks_test.setProperty("activated", -1)
        click(cx - 60, 10 + 10 + 70 + 6 + 35)
        wait(200)
        check(tasks_test.property("activated") == 0 and len(urls.opened) == 2, "a click on the music raises the player")
        hide = button("Hide this event")
        if hide is not None:
            click(*center(hide))
        wait(900)
        check(not wisp.property("eventActive") and wisp.property("expandedMode") == "media",
              "hidden over music: the music alone")
        move(cx, 250)
        wait(800)
        stop()
        calendar_test.setProperty("events", [])
        wait(900)
        check(collapsed() == "line", "no events: the line")
        controller.setProperty("calendarEvents", False)
        wait(300)

        # A shell that was started weeks ago, in another month.
        def event(title, minutes, **more):
            start = QDateTime.currentMSecsSinceEpoch() + round(minutes * minute)
            return {"title": title, "start": start, "end": start + 30 * minute, **more}

        calendar_test.setProperty("startedOn", QDateTime.currentDateTime().addDays(-62))
        calendar_test.setProperty("events", [event("Next month", 4)])
        controller.setProperty("calendarEvents", True)
        wait(900)
        check("Next month" in texts(), f"started two months ago: events still show ({texts()})")
        # To-dos come from the plugin too.
        calendar_test.setProperty("events", [event("Buy milk", 3, type="Todo"), event("Standup", 5)])
        wait(900)
        check("Standup" in texts() and "Buy milk" not in texts(), f"a to-do is not an event ({texts()})")
        # What changes about the event shown, changes.
        standup = event("Standup", 5)
        calendar_test.setProperty("events", [standup])
        wait(400)
        calendar_test.setProperty("events", [dict(standup, end=standup["end"] + 60 * minute, color="#e67c73")])
        wait(400)
        seen = wisp.property("calendarEvent").toVariant()
        check(seen["end"] == standup["end"] + 60 * minute and seen["color"] == "#e67c73", f"a new end and color ({seen})")
        # Two at once: hiding the first shows the second, and not the first as
        # what comes next.
        calendar_test.setProperty("events", [event("First", 3), event("Second", 6)])
        wait(900)
        move(cx, 25)
        wait(900)
        hide = button("Hide this event")
        if hide is not None:
            click(*center(hide))
        wait(900)
        check("Second" in texts() and not any("First" in t for t in texts()), f"the hidden one stays hidden ({texts()})")
        move(cx, 250)
        wait(800)
        # The computer sleeps through the time it would have looked again.
        calendar_test.setProperty("events", [])
        wait(900)
        calendar_test.setProperty("quiet", True)
        calendar_test.setProperty("events", [event("After the nap", 2)])
        wait(500)
        before = collapsed()
        clock.jump.emit()
        wait(900)
        check(before == "line" and "After the nap" in texts(), f"awake again: the event that is due ({before}, {texts()})")
        calendar_test.setProperty("quiet", False)
        calendar_test.setProperty("events", [])
        controller.setProperty("calendarEvents", False)
        wait(500)

    if part("mail"):
        # New mail from KDE's mail notifier: sender, subject, how many.
        # It gives no title, and KDE's notification library puts its own name
        # there.
        notifications.notify("New email notify", app="New email notify", notify_rc="akonadi_newmailnotifier_agent",
                             app_icon="kmail",
                             body="From: Ayşe Yılmaz &lt;ayse@example.com&gt;<br/>Subject: Fatura hazır"
                                  "<br/>In: Inbox (Gmail)")
        wait(900)
        shot("38-mail")
        shown_texts = texts()
        check(notice_shown() and any(t.startswith("Ayşe Yılmaz") for t in shown_texts)
              and any("Fatura hazır" in t for t in shown_texts), f"mail: sender and subject ({shown_texts})")
        wait(5200)
        notifications.notify("New email notify", app="New email notify", notify_rc="akonadi_newmailnotifier_agent",
                             app_icon="kmail", body="2 new emails in Inbox from \"Gmail\"")
        wait(900)
        shot("39-mail-count")
        check("3 new" in texts() and "New mail" in texts(), f"three mails since the last click ({texts()})")
        wait(5200)

        # One in a language whose texts aren't there, with a number in the
        # folder's name: no number until the wisp's mail starts from none again.
        for body in ("Proje 7 klas\u00f6r\u00fcnde 3 yeni e-posta", "2 new emails in Inbox from \"Gmail\""):
            notifications.notify("New email notify", app="New email notify", notify_rc="akonadi_newmailnotifier_agent",
                                 app_icon="kmail", body=body)
            wait(900)
            check("New mail" in texts() and not any(t.endswith(" new") for t in texts()),
                  f"how many isn't clear: no number ({texts()})")
        wait(5200)
        controller.setProperty("newMail", 0)

        # Gmail in a browser tab. The browser gives the site apart from the text.
        notifications.notify("Mehmet Kaya", app="Brave", desktop_entry="brave-browser", origin="mail.google.com",
                             body="Toplantı notları")
        wait(900)
        shown_texts = texts()
        check("Mehmet Kaya" in shown_texts and not any("mail.google.com" in t for t in shown_texts),
              f"Gmail tab: sender and subject, no site line ({shown_texts})")
        wait(5200)

        # A click does what clicking the popup does: the Gmail tab's default
        # action, KDE's mail notifier's "Show mail" button; with neither, KMail
        # starts when it has no window.
        notifications.invoked.clear()
        row = notifications.notify("Mehmet Kaya", app="Brave", desktop_entry="brave-browser",
                                   body="mail.google.com\nYeni toplant\u0131", default_action=True)
        wait(800)
        click(cx - 120, 10 + 26)
        wait(300)
        check(notifications.invoked == [(row["notificationId"], "default")] and not notice_shown(),
              f"Gmail tab: a click opens the mail's tab ({notifications.invoked})")
        move(cx, 250)
        wait(800)
        row = notifications.notify("", app="New Mail Notifier", notify_rc="akonadi_newmailnotifier_agent",
                                   body="From: Zeynep<br/>Subject: Rapor<br/>In: Inbox", actions=["1", "2", "3"])
        wait(800)
        click(cx - 120, 10 + 26)
        wait(300)
        check(notifications.invoked[-1] == (row["notificationId"], "1") and not started(),
              f"KMail: a click shows the mail ({notifications.invoked})")
        move(cx, 250)
        wait(800)
        notifications.notify("", app="New Mail Notifier", notify_rc="akonadi_newmailnotifier_agent",
                             body="From: Zeynep<br/>Subject: Rapor 2<br/>In: Inbox")
        wait(800)
        click(cx - 120, 10 + 26)
        wait(300)
        check(started() == ["org.kde.kmail2"], "no buttons, no KMail window: KMail starts")
        move(cx, 250)
        wait(800)
        controller.setProperty("mailNotices", False)
        notifications.notify("", app="New Mail Notifier", notify_rc="akonadi_newmailnotifier_agent",
                             body="From: Ali<br/>Subject: Merhaba<br/>In: Inbox")
        wait(900)
        check(notice_shown() and not any(t.endswith(" new") for t in texts()), "mail off: a plain notification")
        check(any("Ali" in t and "Merhaba" in t for t in texts()), f"mail off: still from whom and what ({texts()})")
        controller.setProperty("mailNotices", True)
        wait(5200)

        # Hovered, the summary outlasts Plasma's popup, and the notification's
        # actions still work then: Plasma keeps it in its history.
        notifications.invoked.clear()
        row = notifications.notify("Mehmet Kaya", app="Brave", desktop_entry="brave-browser", origin="mail.google.com",
                                   body="Yeni toplant\u0131", default_action=True)
        wait(800)
        move(cx, 30)
        notifications.expire(row)
        wait(600)
        click(cx - 120, 10 + 26)
        wait(300)
        check(notifications.invoked == [(row["notificationId"], "default")],
              f"the popup is gone: a click still opens the mail ({notifications.invoked})")
        move(cx, 250)
        wait(600)

        # KMail's own notices are no new mail.
        controller.setProperty("newMail", 0)
        notifications.notify("Sending failed", app="KMail", desktop_entry="org.kde.kmail2", notify_rc="kmail2", body="No route")
        wait(900)
        check(notice_shown() and controller.property("newMail") == 0, "sending failed: not counted as new mail")
        wait(5000)

    if part("line"):
        # What the line tells under a window (LineStates), and what it keeps
        # until someone looks. The states also go side by side into one picture,
        # line-states.png: at their real size and enlarged, on a dark strip of
        # tabs.
        rows = []

        def spot(share, y=0):
            """The color of the line this far along it."""
            p = wisp.mapToScene(QPointF(wisp.width() * share, 0))
            return color_at(round(p.x()), y)

        def hue_is(color, hue):
            diff = abs(color.hslHueF() * 360 - hue)
            return color.hslSaturationF() > 0.3 and color.alpha() > 150 and min(diff, 360 - diff) < 14

        def told():
            return wisp.property("lineMark")

        def tuck():
            """Until the news is over."""
            return soon(lambda: tucked() and not notice_shown(), 12000) and wait(900) is None

        def keep(name):
            shot(f"50-line-{name}")
            picture = window.grabWindow()
            rows.append((name, picture.copy(QRect(cx - 120, 0, 240, 14))))

        GREEN, AMBER, RED, BLUE = 145, 28, 354, 201
        under(maximized)
        keep("plain")

        # A copy: the line fills as far as it has come.
        copy = notifications.add_job(summary="Copying", percentage=30, text="a.zip to Backup",
                                     destUrl=QUrl("file:///home/osman/Backup"))
        wait(600)
        check(not tucked() and collapsed() == "job", "a copy starts: the capsule first")
        tuck()
        check(told() == "progress" and abs(wisp.property("lineShare") - 0.3) < 0.01,
              f"then the line tells how far it is ({told()}, {wisp.property('lineShare')})")
        check(hue_is(spot(0.25), BLUE) and spot(0.6).alpha() < 90 and spot(0.6).alpha() > 20,
              f"filled to there, a faint track after it ({spot(0.25).name(QColor.HexArgb)}, {spot(0.6).name(QColor.HexArgb)})")
        check(window.property("inputRect").width() == 0, "and still takes no clicks")
        check(rests(1000), "no progress: nothing repaints")
        notifications.update(copy.row, percentage=62)
        check(frames_during(500) > 5, "progress: the line grows")
        check(rests(1000), "and rests again")
        check(hue_is(spot(0.55), BLUE) and spot(0.75).alpha() < 90, "filled to 62%")
        keep("progress")
        bright = spot(0.55).alpha()
        copy.suspend()
        wait(700)
        tuck()
        check(wisp.property("allPaused") and spot(0.55).alpha() < bright - 40,
              f"the copy paused: dimmer ({bright}, then {spot(0.55).alpha()})")
        copy.resume()
        wait(500)
        # It fails: a red bar that breaks off there, until someone looks.
        notifications.update(copy.row, jobState=0, jobError=28)
        wait(700)
        check(not tucked() and "Failed" in " ".join(texts()), f"it fails: the capsule says so ({texts()})")
        tuck()
        check(told() == "failed" and hue_is(spot(0.5), RED) and spot(0.63).alpha() < 60 and spot(0.8).alpha() > 20,
              f"then a red bar that breaks off at 62% ({told()}, {spot(0.5).name(QColor.HexArgb)}, "
              f"{spot(0.63).name(QColor.HexArgb)}, {spot(0.8).name(QColor.HexArgb)})")
        check(rests(1000), "a failed job's mark: nothing repaints")
        keep("failed")
        # One that goes well meanwhile does not hide it.
        launcher.set("brave-browser", 40, True)
        wait(600)
        tuck()
        check(told() == "progress" and abs(wisp.property("lineShare") - 0.4) < 0.01,
              f"a browser's download fills the line too ({told()}, {wisp.property('lineShare')})")
        launcher.set("brave-browser", 100, True)
        launcher.set("brave-browser", 0, False)
        wait(600)
        tuck()
        check(told() == "failed", f"the download is done: the failed copy still waits ({told()})")
        # The shortcut shows it again, and then it is over.
        controller.peek()
        wait(900)
        check(not tucked() and activities() == ["Failed"], f"shortcut: the failed copy again ({activities()})")
        tuck()
        check(told() == "" and not activities(), f"seen: the plain line ({told()}, {activities()})")

        # A finished one: green, also on the free desktop, until hovered.
        copy = notifications.add_job(summary="Copying", percentage=50, text="b.zip to Backup",
                                     destUrl=QUrl("file:///home/osman/Backup"))
        wait(500)
        notifications.update(copy.row, percentage=100, jobState=0, jobError=0)
        wait(500)
        tuck()
        check(told() == "done" and all(hue_is(spot(at), GREEN) for at in (0.05, 0.25, 0.95)),
              f"a finished copy: the whole line green ({told()}, {spot(0.05).name(QColor.HexArgb)})")
        keep("done")
        under()
        check(told() == "done" and hit()[2] == 176, f"no window under it: still there, and takes the pointer {hit()}")
        move(cx, 5)
        wait(900)
        check(collapsed() == "job" and activities() == ["Done"], f"hovered: the finished copy ({activities()})")
        urls.opened.clear()
        move(cx, 30)
        wait(300)
        click(cx - 120, 40)
        wait(200)
        check(urls.opened == ["file:///home/osman/Backup"], f"a click still opens its folder {urls.opened}")
        move(cx, 250)
        wait(2500)
        check(told() == "" and collapsed() == "line" and controller.property("endedJob") is None,
              f"looked at: the plain line ({told()}, {collapsed()})")
        # One that ends under the pointer has been seen.
        copy = notifications.add_job(summary="Copying", percentage=50, text="c.zip to Backup")
        wait(500)
        move(cx, 30)
        wait(500)
        notifications.update(copy.row, percentage=100, jobState=0, jobError=0)
        wait(500)
        move(cx, 250)
        wait(5000)
        check(told() == "" and collapsed() == "line", f"it ends under the pointer: no mark ({told()})")

        # Missed notifications: a dot each.
        under(maximized)
        first = notifications.notify("Yeni mesaj", **chat)
        wait(600)
        check(notice_shown() and "Telegram" in texts(), "a notification: its summary, with the app's name")
        tuck()
        check(wisp.property("missed") == 1 and rests(1000), f"missed: one dot, at rest ({wisp.property('missed')})")
        dot = (cx + 80 - 4 + 2, 3)
        check(color_at(*dot).alpha() > 150 and color_at(dot[0] + 9, 3).alpha() < 60, "at the line's right end")
        notifications.notify("\u0130kinci", **chat)
        wait(600)
        tuck()
        check(color_at(dot[0] + 9, 3).alpha() > 150, "two missed: two dots")
        keep("two missed")
        for title in ("\u00dc\u00e7", "D\u00f6rt", "Be\u015f"):
            notifications.notify(title, **chat)
            wait(300)
        tuck()
        check(wisp.property("missed") == 5 and color_at(dot[0] + 27, 3).alpha() > 150, "five missed: the third one is longer")
        launcher.set("brave-browser", 62, True)
        wait(600)
        tuck()
        check(told() == "progress" and color_at(*dot).alpha() > 150, "and beside a download")
        keep("download, five missed")
        launcher.set("brave-browser", 10, True)
        launcher.set("brave-browser", 0, False)
        wait(900)
        # Dealt with in Plasma: closed there, or read in its history.
        notifications.remove(first)
        wait(200)
        check(wisp.property("missed") == 4, f"one closed in Plasma: no longer missed ({wisp.property('missed')})")
        controller.peek()
        wait(900)
        check("Be\u015f" in texts() and "4 new" in texts(), f"shortcut: the newest, and how many ({texts()})")
        shot("51-line-missed-look")
        tuck()
        check(wisp.property("missed") == 0 and color_at(*dot).alpha() < 60, "looked at: no dots")
        notifications.notify("Alt\u0131", **chat)
        wait(300)
        tuck()
        check(wisp.property("missed") == 1, "missed again")
        notifications.read_history()
        wait(500)
        check(wisp.property("missed") == 0, "Plasma's history was looked at: none missed")
        # The summary hovered while it shows: seen.
        notifications.notify("Yedi", **chat)
        wait(700)
        move(cx, 30)
        wait(300)
        move(cx, 250)
        tuck()
        check(wisp.property("missed") == 0, "its summary was hovered: not missed")
        # Both a missed one and a finished copy: one after the other.
        notifications.notify("Sekiz", **chat)
        copy = notifications.add_job(summary="Copying", percentage=50, text="d.zip to Backup")
        wait(500)
        notifications.update(copy.row, percentage=100, jobState=0, jobError=0)
        wait(500)
        tuck()
        controller.peek()
        wait(900)
        check(notice_shown() and "Sekiz" in texts(), "shortcut: the notification first")
        check(soon(lambda: not notice_shown() and any("Done" in t for t in texts()), 7000), f"then the copy ({texts()})")
        tuck()
        check(told() == "" and wisp.property("missed") == 0, "then nothing is left")
        # With no summary there is nothing to look at later either.
        settings(notificationSummary=False)
        notifications.notify("Dokuz", **chat)
        wait(3000)
        check(wisp.property("missed") == 0, "summary off: no dots")
        settings(notificationSummary=True)

        # A meeting: shorter by the minute, orange.
        now = QDateTime.currentMSecsSinceEpoch()
        calendar_test.setProperty("events", [{"title": "Standup", "start": now + 4 * 60000 - 5000, "end": now + 20 * 60000}])
        controller.setProperty("calendarEvents", True)
        wait(900)
        tuck()
        check(told() == "meeting" and abs(wisp.property("lineShare") - 0.4) < 0.01,
              f"a meeting in 4 of 10 minutes ({told()}, {wisp.property('lineShare')})")
        check(hue_is(spot(0.33), AMBER) and hue_is(spot(0.67), AMBER) and spot(0.2).alpha() < 90 and spot(0.8).alpha() < 90,
              f"an orange bar in the middle ({spot(0.33).name(QColor.HexArgb)}, {spot(0.2).name(QColor.HexArgb)})")
        check(rests(1000), "a meeting coming up: nothing repaints")
        keep("meeting")
        controller.setProperty("calendarEvents", False)
        calendar_test.setProperty("events", [])
        wait(600)

        # Paused music parts the line, until the capsule would let it go.
        settings(pauseHideDelay=9)
        play()
        tuck()
        check(told() == "", f"music plays: the usual line ({told()})")
        player.set(playbackStatus=PAUSED)
        wait(600)
        tuck()
        middle, side = spot(0.5), spot(0.42)
        check(told() == "paused" and middle.alpha() < 90 and side.alpha() > 150 and spot(0.1).alpha() < 60,
              f"paused: in two parts ({told()}, {side.name(QColor.HexArgb)}, {middle.name(QColor.HexArgb)})")
        keep("music paused")
        check(soon(lambda: told() == "", 8000), "paused for long: the usual line")
        stop()
        reset()

        # Elsewhere, and in light mode.
        copy = notifications.add_job(summary="Copying", percentage=62, text="e.zip to Backup")
        for title in ("Bir", "\u0130ki", "\u00dc\u00e7", "D\u00f6rt"):
            notifications.notify(title, **chat)
        wait(500)
        tuck()
        settings(systemDark=False)
        shot("52-line-light")
        settings(systemDark=True, position=3)
        under({"geometry": QRect(screen.x(), screen.y(), screen.width(), screen.height()), "maximized": True})
        tuck()
        bottom = window.height() - 1
        check(hue_is(spot(0.5, bottom), BLUE) and color_at(dot[0], bottom - 3).alpha() > 150,
              f"at the bottom: the line and its dots at that edge ({spot(0.5, bottom).name(QColor.HexArgb)})")
        shot("53-line-bottom")
        settings(position=2)
        under(maximized)
        tuck()
        left = wisp.mapToScene(QPointF(0, 0)).x()
        check(color_at(round(left) + 1, 3).alpha() > 150, "top right: the dots at the left end")
        shot("54-line-right")
        settings(position=0, sizePercent=150)
        tuck()
        cx = window.width() // 2
        check(color_at(cx + 80 - 2, 3).alpha() > 150 and wisp.property("height") * 1.5 == 2, "at 150%: the same size on screen")
        shot("55-line-150")
        reset()
        cx = window.width() // 2
        notifications.remove(copy.row)
        wait(500)
        check(told() == "", f"a cancelled copy leaves no mark ({told()})")
        forget()
        under()

        # All of them in one picture.
        zoom, height = 4, 76
        sheet = QImage(240 * zoom + 460, height * len(rows), QImage.Format_RGB32)
        sheet.fill(QColor("#0f1218"))
        painter = QPainter(sheet)
        for i, (name, picture) in enumerate(rows):
            painter.setPen(QColor("#cfd5e2"))
            painter.drawText(QRect(12, i * height, 170, height - 8), Qt.AlignVCenter, name)
            painter.drawImage(190, i * height + 8, picture)
            painter.drawImage(QRect(450, i * height + 8, 240 * zoom, 14 * zoom), picture)
        painter.end()
        sheet.save(str(out / "line-states.png"))

    qml_warnings = [w for w in warnings if "ui/" in w or "Preview" in w]
    for w in qml_warnings:
        print("QML warning:", w)
    check(not qml_warnings, "no QML warnings")

    print(f"\nPictures in {out}")
    shutil.rmtree(work)
    if failures:
        sys.exit(f"{len(failures)} check(s) failed")


if __name__ == "__main__":
    main()
