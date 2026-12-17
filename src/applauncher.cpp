/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "applauncher.h"

#include <KIO/ApplicationLauncherJob>
#include <KService>

bool AppLauncher::start(const QString &desktopEntry) const
{
    if (desktopEntry.isEmpty() || desktopEntry.contains(QLatin1Char('/'))) {
        return false;
    }
    const KService::Ptr service = KService::serviceByDesktopName(desktopEntry);
    if (!service) {
        return false;
    }
    // KIO reads the Exec line as the desktop entry spec says and starts the
    // app in a systemd scope of its own, as Plasma's launchers do. Started
    // with QProcess, the app would stay in plasmashell's unit and close
    // whenever plasmashell restarts or crashes.
    auto *job = new KIO::ApplicationLauncherJob(service);
    job->start();
    return true;
}
