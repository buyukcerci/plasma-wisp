/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QVariantMap>
#include <qqmlregistration.h>

/*!
 * Reads, never writes, two settings of KDE's new-mail notifier (the agent
 * that sends KMail's new-mail notifications), for the settings page: a click
 * on the wisp opens the mail itself only when the notifier shows its action
 * buttons and keeps its notification until it is used.
 */
class MailNotifierSettings : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    //! {kmail: KMail is installed, showButtons: "Show Action Buttons" is on,
    //! keepNotification: "Keep Persistent Notification" is on}. Settings
    //! never changed read as KMail's defaults (off).
    Q_INVOKABLE QVariantMap read() const;
};
