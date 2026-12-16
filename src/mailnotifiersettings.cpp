/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "mailnotifiersettings.h"

#include <QSettings>
#include <QStandardPaths>

QVariantMap MailNotifierSettings::read() const
{
    const bool kmail = !QStandardPaths::locate(QStandardPaths::ApplicationsLocation, QStringLiteral("org.kde.kmail2.desktop")).isEmpty();

    // The agent keeps its settings in its own rc file, group [General],
    // which QSettings reads as its top level.
    const QString path = QStandardPaths::locate(QStandardPaths::GenericConfigLocation, QStringLiteral("akonadi_newmailnotifier_agentrc"));
    bool showButtons = false;
    bool keepNotification = false;
    if (!path.isEmpty()) {
        QSettings settings(path, QSettings::IniFormat);
        showButtons = settings.value(QStringLiteral("showButtonToDisplayMail"), false).toBool();
        keepNotification = settings.value(QStringLiteral("keepPersistentNotification"), false).toBool();
    }

    return {
        {QStringLiteral("kmail"), kmail},
        {QStringLiteral("showButtons"), showButtons},
        {QStringLiteral("keepNotification"), keepNotification},
    };
}
