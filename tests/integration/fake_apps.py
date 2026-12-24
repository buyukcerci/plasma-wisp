#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""Pretend apps on the session bus, for realkde.py: they send notifications,
run jobs and report progress, as real ones do.

Takes one command a line, a JSON list, and answers each with "done" (after
what it has to say):

    ["notify", app name, title, text, actions, hints]
    ["job", desktop entry, title]       starts a job (one at a time)
    ["update", values]                  of the job: percent, destUrl, ...
    ["end", error code]                 0: finished
    ["progress", desktop entry, fraction, shown]
                                        Unity LauncherEntry, on the app's
                                        button in the task manager
    ["quit"]                            without a last word

and tells what it hears:

    invoked ACTION                      a notification's action was invoked
    kwin TEXT                           a KWin script called
                                        org.wisptest.Apps.Tell(TEXT)

(realkde.py can't do this itself: it is the notification server.)
"""

import json
import os
import sys

import dbus
import dbus.lowlevel
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

NOTIFICATIONS = "org.freedesktop.Notifications"
JOBS = "org.kde.JobViewServer"


def say(text):
    print(text, flush=True)


def hint(value):
    return dbus.Byte(value) if isinstance(value, int) and not isinstance(value, bool) else value


class Apps(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, "/Apps")
        self.bus = bus
        self.view = None
        bus.add_signal_receiver(lambda number, action: say(f"invoked {action}"), "ActionInvoked", NOTIFICATIONS)

    @dbus.service.method("org.wisptest.Apps", in_signature="s")
    def Tell(self, text):
        say(f"kwin {text}")

    def notify(self, app, title, text, actions, hints):
        server = dbus.Interface(self.bus.get_object(NOTIFICATIONS, "/org/freedesktop/Notifications"), NOTIFICATIONS)
        server.Notify(app, dbus.UInt32(0), "", title, text, dbus.Array(actions, signature="s"),
                      dbus.Dictionary({name: hint(value) for name, value in hints.items()}, signature="sv"), -1)

    def job(self, entry, title):
        server = dbus.Interface(self.bus.get_object(JOBS, "/JobViewServer"), "org.kde.JobViewServerV2")
        # 3: it can be cancelled and paused.
        path = server.requestView(entry, 3, dbus.Dictionary({"title": title}, signature="sv"))
        self.view = dbus.Interface(self.bus.get_object(JOBS, path), "org.kde.JobViewV3")

    def update(self, values):
        kinds = {"percent": dbus.UInt32, "totalBytes": dbus.UInt64, "processedBytes": dbus.UInt64,
                 "totalFiles": dbus.UInt64}
        self.view.update(dbus.Dictionary({name: kinds.get(name, str)(value) for name, value in values.items()},
                                         signature="sv"))

    def end(self, error):
        self.view.terminate(dbus.UInt32(error), "", dbus.Dictionary({}, signature="sv"))

    def progress(self, entry, fraction, shown):
        message = dbus.lowlevel.SignalMessage("/com/canonical/unity/launcherentry/1",
                                              "com.canonical.Unity.LauncherEntry", "Update")
        message.append(f"application://{entry}.desktop",
                       {"progress": dbus.Double(fraction), "progress-visible": dbus.Boolean(shown)},
                       signature="sa{sv}")
        self.bus.send_message(message)
        self.bus.flush()

    def quit(self):
        os._exit(0)


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    apps = Apps(bus)
    # Kept until the end: the name goes with it.
    name = dbus.service.BusName("org.wisptest.Apps", bus)
    loop = GLib.MainLoop()

    def command(source, condition):
        line = sys.stdin.readline()
        if not line:
            loop.quit()
            return False
        what, *values = json.loads(line)
        try:
            getattr(apps, what)(*values)
        except dbus.DBusException as error:
            say(f"error {error}")
        say("done")
        return True

    GLib.io_add_watch(sys.stdin.fileno(), GLib.PRIORITY_DEFAULT, GLib.IOCondition.IN | GLib.IOCondition.HUP, command)
    say("ready")
    loop.run()
    del name


if __name__ == "__main__":
    main()
