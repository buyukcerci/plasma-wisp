#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Render the wisp outside Plasma and check how it behaves.

Runs package/contents/ui against small stand-ins for Plasma's MPRIS, task
manager and Kirigami modules (stubs/), with a pretend player (FakePlayer).
The layer-shell lines are left out, so the wisp opens as a plain window.

It walks through idle, hover, music playing, expanded, paused and stopped,
saves a picture of each state to the output folder, and checks the input
area, the buttons, the click on the capsule, the cover color, and that
nothing repaints while the wisp rests.

Needs PySide6 (pip install PySide6) and a display; under no display, run it
with xvfb-run:

    xvfb-run -a python3 tests/preview/preview.py /tmp/wisp-preview
"""

import re
import shutil
import sys
import tempfile
from pathlib import Path

from PySide6.QtCore import Property, QEventLoop, QObject, QPoint, Qt, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QColor, QGuiApplication, QImage, QLinearGradient, QPainter
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

HERE = Path(__file__).resolve().parent
UI = HERE.parent.parent / "package" / "contents" / "ui"

STOPPED, PLAYING, PAUSED = 1, 2, 3  # Mpris.PlaybackStatus values

failures = []


class FakePlayer(QObject):
    """The properties and methods of Plasma's PlayerContainer that the wisp
    uses. Method calls are recorded in log."""

    changed = Signal()
    trackChanged = Signal()

    def __init__(self):
        super().__init__()
        self.values = {
            "track": "", "artist": "", "artUrl": "", "identity": "Elisa",
            "desktopEntry": "org.kde.elisa", "instancePid": 4242, "kdePid": 0,
            "playbackStatus": STOPPED, "length": 228000000.0, "position": 72000000.0,
            "rate": 1.0, "canControl": True, "canPlay": True, "canPause": True,
            "canGoNext": True, "canGoPrevious": True, "canRaise": True,
        }
        self.log = []

    def set(self, **values):
        self.values.update(values)
        self.changed.emit()
        if "track" in values:
            self.trackChanged.emit()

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
    text = re.sub(r"^\s*LayerShell\.Window\..*\n", "", text, flags=re.M)
    window.write_text(text)


def make_cover(path):
    """A warm, orange cover with a darker corner."""
    image = QImage(256, 256, QImage.Format_RGB32)
    painter = QPainter(image)
    gradient = QLinearGradient(0, 0, 256, 256)
    gradient.setColorAt(0, QColor("#ffb36b"))
    gradient.setColorAt(1, QColor("#b8401a"))
    painter.fillRect(image.rect(), gradient)
    painter.end()
    image.save(str(path))


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "wisp-preview").resolve()
    out.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="wisp-preview-"))
    copy_ui(work / "ui")
    shutil.copy(HERE / "Preview.qml", work / "Preview.qml")
    cover = work / "cover.png"
    make_cover(cover)

    app = QGuiApplication(sys.argv)
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(HERE / "stubs"))
    warnings = []
    engine.warnings.connect(lambda ws: warnings.extend(w.toString() for w in ws))
    engine.load(QUrl.fromLocalFile(str(work / "Preview.qml")))
    if not engine.rootObjects():
        print("\n".join(warnings))
        sys.exit("Preview.qml failed to load")
    player = FakePlayer()
    mpris_test = engine.singletonInstance("org.kde.plasma.private.mpris", "MprisTest")

    # The stand-in singletons.
    tasks_test = engine.singletonInstance("org.kde.taskmanager", "TaskTest")
    colors_test = engine.singletonInstance("org.kde.kirigami", "ImageColorsTest")
    colors_test.setProperty("grabPath", str(out / "cover-grab.png"))

    windows = [w for w in QGuiApplication.topLevelWindows() if isinstance(w, QQuickWindow)]
    check(len(windows) == 1, "one wisp window")
    window = windows[0]
    wisp = window.contentItem().childItems()[0]

    frames = [0]
    window.frameSwapped.connect(lambda: frames.__setitem__(0, frames[0] + 1))

    def frames_during(ms):
        frames[0] = 0
        wait(ms)
        return frames[0]

    def shot(name):
        window.grabWindow().save(str(out / f"{name}.png"))

    def hit():
        r = wisp.property("hitRect")
        return (round(r.x()), round(r.y()), round(r.width()), round(r.height()))

    def accent():
        return QColor(wisp.property("accentColor")).name()

    def move(x, y):
        QTest.mouseMove(window, QPoint(x, y))

    def click(x, y):
        QTest.mouseClick(window, Qt.LeftButton, Qt.NoModifier, QPoint(x, y))

    wait(800)
    cx = window.width() // 2

    # Idle.
    shot("1-idle")
    check(hit() == (cx - 80 - 8, 0, 176, 24), f"idle input area hugs the line {hit()}")
    check(frames_during(1000) == 0, "idle: nothing repaints")

    # Hovering the idle line widens it.
    move(cx, 12)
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
    check(accent() == "#ff8a5b", f"accent from the cover art ({accent()})")
    check((out / "cover-grab.png").exists(), "cover probe could be grabbed for its colors")
    check(frames_during(1000) > 10, "playing: bar meter animates")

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
    check(frames_during(1000) == 0, "paused: nothing repaints")

    # Stopping goes back to the idle line after a short delay.
    player.set(playbackStatus=STOPPED)
    wait(500)
    check(wisp.property("mediaActive"), "a brief stop keeps the capsule")
    wait(2000)
    shot("7-stopped")
    check(not wisp.property("mediaActive"), "stopped: back to the line")
    check(accent() == "#3daee9", "stopped: system accent again")
    check(frames_during(1000) == 0, "stopped: nothing repaints")

    # No player at all.
    mpris_test.setProperty("player", None)
    wait(2000)
    check(not wisp.property("mediaActive"), "no player: line")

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
