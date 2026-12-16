/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QString>
#include <qqmlregistration.h>

/*!
 * Starts an installed app from its desktop entry, for when the wisp is asked
 * to bring an app forward that has no window yet (KMail, when a mail
 * notification is clicked and KMail is not running).
 */
class AppLauncher : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    //! Starts the app of desktop entry desktopEntry (such as
    //! "org.kde.kmail2"), as its Exec line says, without arguments. Returns
    //! false if there is no such app or it could not be started.
    Q_INVOKABLE bool start(const QString &desktopEntry) const;
};
