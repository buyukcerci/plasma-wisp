#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""A pretend MPRIS player on the session bus, for realkde.py.

    fake_player.py BUS_NAME_SUFFIX IDENTITY [KDE_PID]

Owns org.mpris.MediaPlayer2.BUS_NAME_SUFFIX and answers like a player:
org.mpris.MediaPlayer2, org.mpris.MediaPlayer2.Player and their
properties, with PropertiesChanged on each change. realkde.py drives it
over org.wisptest.Control.SetTrack(title, artist, art_url, status), or
SetAll with the volume too. The title "Song|Name" is the video "Song" while
its page calls it "Name".
With KDE_PID it carries kde:pid in its metadata, as Plasma's browser
integration does for the browser it speaks for.
"""

import sys
import zlib

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

ROOT = "org.mpris.MediaPlayer2"
PLAYER = "org.mpris.MediaPlayer2.Player"
PROPS = "org.freedesktop.DBus.Properties"
CONTROL = "org.wisptest.Control"


class Player(dbus.service.Object):
    def __init__(self, bus, identity, kde_pid):
        super().__init__(bus, "/org/mpris/MediaPlayer2")
        self.kde_pid = kde_pid
        self.track = {"title": "", "artist": "", "art": "", "n": 0}
        self.length = 0
        self.props = {
            ROOT: {
                "Identity": dbus.String(identity),
                "DesktopEntry": dbus.String(""),
                "CanRaise": dbus.Boolean(True),
                "CanQuit": dbus.Boolean(False),
                "HasTrackList": dbus.Boolean(False),
                "SupportedUriSchemes": dbus.Array([], signature="s"),
                "SupportedMimeTypes": dbus.Array([], signature="s"),
            },
            PLAYER: {
                "PlaybackStatus": dbus.String("Stopped"),
                "Metadata": self.metadata(),
                "Position": dbus.Int64(0),
                "Rate": dbus.Double(1.0),
                "MinimumRate": dbus.Double(1.0),
                "MaximumRate": dbus.Double(1.0),
                "Volume": dbus.Double(1.0),
                "CanGoNext": dbus.Boolean(True),
                "CanGoPrevious": dbus.Boolean(True),
                "CanPlay": dbus.Boolean(True),
                "CanPause": dbus.Boolean(True),
                "CanSeek": dbus.Boolean(False),
                "CanControl": dbus.Boolean(True),
            },
        }

    def metadata(self):
        meta = {
            "mpris:trackid": dbus.ObjectPath(f"/org/wisptest/track/{self.track['n']}"),
            "mpris:length": dbus.Int64(self.length),
            "xesam:title": dbus.String(self.track["title"]),
            "xesam:artist": dbus.Array([self.track["artist"]], signature="s"),
        }
        if self.track["art"]:
            meta["mpris:artUrl"] = dbus.String(self.track["art"])
        if self.kde_pid:
            meta["kde:pid"] = dbus.Int64(self.kde_pid)
        return dbus.Dictionary(meta, signature="sv")

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, interface, name):
        return self.props[interface][name]

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return dbus.Dictionary(self.props.get(interface, {}), signature="sv")

    @dbus.service.method(PROPS, in_signature="ssv")
    def Set(self, interface, name, value):
        self.props[interface][name] = value
        self.PropertiesChanged(interface, {name: value}, [])

    @dbus.service.signal(PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, invalidated):
        pass

    @dbus.service.method(ROOT)
    def Raise(self):
        pass

    @dbus.service.method(ROOT)
    def Quit(self):
        pass

    def status(self, status):
        self.props[PLAYER]["PlaybackStatus"] = dbus.String(status)
        self.PropertiesChanged(PLAYER, {"PlaybackStatus": dbus.String(status)}, [])

    @dbus.service.method(PLAYER)
    def Play(self):
        self.status("Playing")

    @dbus.service.method(PLAYER)
    def Pause(self):
        self.status("Paused")

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        self.status("Paused" if self.props[PLAYER]["PlaybackStatus"] == "Playing" else "Playing")

    @dbus.service.method(PLAYER)
    def Stop(self):
        self.status("Stopped")

    @dbus.service.method(PLAYER)
    def Next(self):
        pass

    @dbus.service.method(PLAYER)
    def Previous(self):
        pass

    @dbus.service.method(PLAYER, in_signature="x")
    def Seek(self, offset):
        pass

    @dbus.service.method(PLAYER, in_signature="ox")
    def SetPosition(self, track, position):
        pass

    @dbus.service.method(PLAYER, in_signature="s")
    def OpenUri(self, uri):
        pass

    @dbus.service.signal(PLAYER, signature="x")
    def Seeked(self, position):
        pass

    @dbus.service.method(CONTROL, in_signature="d")
    def SetVolume(self, volume):
        """The volume, as Plasma's browser integration reports a muted video:
        0."""
        self.props[PLAYER]["Volume"] = dbus.Double(volume)
        self.PropertiesChanged(PLAYER, {"Volume": dbus.Double(volume)}, [])

    @dbus.service.method(CONTROL, in_signature="ssss")
    def SetTrack(self, title, artist, art_url, status):
        """A new track (or new art for the same one, when the title is the
        same), sent as one PropertiesChanged like players do."""
        self.change(title, artist, art_url, status, {})

    @dbus.service.method(CONTROL, in_signature="ssssd")
    def SetAll(self, title, artist, art_url, status, volume):
        """A new track with its volume in the same message, as Plasma's
        browser integration tells of a video that starts."""
        self.change(title, artist, art_url, status, {"Volume": dbus.Double(volume)})

    def change(self, title, artist, art_url, status, more):
        # Every video has a length of its own, the same in every player.
        video, _, name = title.rpartition("|")
        self.length = (60 + zlib.crc32((video or name).encode()) % 240) * 1000000
        title = name
        if title != self.track["title"]:
            self.track["n"] += 1
        self.track.update(title=title, artist=artist, art=art_url)
        changed = {"Metadata": self.metadata(), **more}
        self.props[PLAYER].update(changed)
        if status:
            self.props[PLAYER]["PlaybackStatus"] = dbus.String(status)
            changed["PlaybackStatus"] = dbus.String(status)
        self.PropertiesChanged(PLAYER, changed, [])


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    suffix, identity = sys.argv[1], sys.argv[2]
    kde_pid = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    player = Player(bus, identity, kde_pid)
    # Kept until the end: the name goes with it.
    name = dbus.service.BusName(f"org.mpris.MediaPlayer2.{suffix}", bus)
    print(f"fake player {suffix} ready", flush=True)
    GLib.MainLoop().run()
    del player, name


if __name__ == "__main__":
    main()
