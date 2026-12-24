/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QJSValue>
#include <QObject>
#include <QSet>
#include <QUrl>
#include <qqmlregistration.h>

/*!
 * Looks at local files, for what QML can't tell from a URL alone.
 *
 * It never waits for the disk: a folder may be on a network share whose
 * server is gone, and looking at that would freeze the whole shell.
 */
class LocalFiles : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    //! Calls callback with the folder to open for a local url: url itself
    //! when it is a folder, else the folder that holds it. For a url that is
    //! not local, or on a share that doesn't answer, it is never called. Nor
    //! while an earlier call for the same url is still looking: a second click
    //! on a slow share doesn't open the folder twice.
    Q_INVOKABLE void findFolder(const QUrl &url, const QJSValue &callback);

private:
    QSet<QUrl> m_looking;
};
