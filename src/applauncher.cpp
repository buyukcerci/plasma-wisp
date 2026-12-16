/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "applauncher.h"

#include <QFile>
#include <QProcess>
#include <QStandardPaths>
#include <QStringList>

namespace
{
// The Name and Exec keys of the [Desktop Entry] group of a desktop file.
struct Entry {
    QString name;
    QString exec;
};

Entry readEntry(const QString &path)
{
    Entry entry;
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return entry;
    }
    bool inGroup = false;
    while (!file.atEnd()) {
        const QString line = QString::fromUtf8(file.readLine()).trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            if (inGroup) {
                break;
            }
            inGroup = line == QLatin1String("[Desktop Entry]");
            continue;
        }
        if (!inGroup) {
            continue;
        }
        if (line.startsWith(QLatin1String("Exec="))) {
            entry.exec = line.mid(5);
        } else if (line.startsWith(QLatin1String("Name="))) {
            entry.name = line.mid(5);
        }
    }
    return entry;
}
}

bool AppLauncher::start(const QString &desktopEntry) const
{
    if (desktopEntry.isEmpty() || desktopEntry.contains(QLatin1Char('/'))) {
        return false;
    }
    const QString path =
        QStandardPaths::locate(QStandardPaths::ApplicationsLocation, desktopEntry + QLatin1String(".desktop"));
    if (path.isEmpty()) {
        return false;
    }
    const Entry entry = readEntry(path);

    // The Exec line without its field codes: no files or URLs are passed,
    // and %c (the app's name) is the only one with a value here.
    QStringList arguments;
    const QStringList parts = QProcess::splitCommand(entry.exec);
    for (const QString &part : parts) {
        if (part == QLatin1String("%c")) {
            arguments.append(entry.name);
        } else if (part.size() == 2 && part.startsWith(QLatin1Char('%')) && part != QLatin1String("%%")) {
            continue;
        } else {
            arguments.append(part == QLatin1String("%%") ? QStringLiteral("%") : part);
        }
    }
    if (arguments.isEmpty()) {
        return false;
    }
    const QString program = arguments.takeFirst();
    return QProcess::startDetached(program, arguments);
}
