/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QString>
#include <qqmlregistration.h>

/*!
 * Reads a little about running processes from /proc.
 *
 * A media player's D-Bus connection is not always made by the process that
 * owns its window: plasma-browser-integration's host is a child of the
 * browser, for one. Walking up from the player's process finds the window's.
 */
class ProcessInfo : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    //! The parent of process pid, or 0 if it can't be read.
    Q_INVOKABLE quint32 parentPid(quint32 pid) const;

    //! The short name of process pid (its comm), or an empty string.
    Q_INVOKABLE QString name(quint32 pid) const;
};
