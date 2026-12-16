/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QUrl>
#include <qqmlregistration.h>

/*!
 * Looks at local files, for what QML can't tell from a URL alone.
 */
class LocalFiles : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    //! Whether url is a local folder that exists.
    Q_INVOKABLE bool isFolder(const QUrl &url) const;
};
