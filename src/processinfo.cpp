/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "processinfo.h"

#include <QFile>

namespace
{
QByteArray readProc(quint32 pid, const char *entry)
{
    if (pid == 0) {
        return {};
    }
    QFile file(QStringLiteral("/proc/%1/%2").arg(pid).arg(QLatin1String(entry)));
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return file.read(4096);
}
}

quint32 ProcessInfo::parentPid(quint32 pid) const
{
    // "pid (comm) state ppid ...", where comm may itself hold spaces and
    // parentheses, so read on from the last ')'.
    const QByteArray stat = readProc(pid, "stat");
    const qsizetype end = stat.lastIndexOf(')');
    if (end < 0) {
        return 0;
    }
    const QList<QByteArray> fields = stat.mid(end + 2).split(' ');
    if (fields.size() < 2) {
        return 0;
    }
    bool ok = false;
    const quint32 ppid = fields.at(1).toUInt(&ok);
    return ok ? ppid : 0;
}

QString ProcessInfo::name(quint32 pid) const
{
    return QString::fromUtf8(readProc(pid, "comm")).trimmed();
}
