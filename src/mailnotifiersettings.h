/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QVariantMap>
#include <qqmlregistration.h>

/*!
 * Reads, never writes, a setting of KDE's new-mail notifier (the agent that
 * sends KMail's new-mail notifications), for the settings page: a click on
 * the wisp opens the mail itself only when the notifier shows its action
 * buttons.
 */
class MailNotifierSettings : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    //! {kmail: KMail is installed, showButtons: "Show Action Buttons" is on}.
    //! A setting never changed reads as KMail's default (off).
    Q_INVOKABLE QVariantMap read() const;
};
