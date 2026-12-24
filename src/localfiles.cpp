/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "localfiles.h"

#include <KIO/StatJob>

void LocalFiles::findFolder(const QUrl &url, const QJSValue &callback)
{
    if (!url.isLocalFile() || !callback.isCallable() || m_looking.contains(url)) {
        return;
    }
    m_looking.insert(url);
    // Resolving links: without that, a link to a folder is no folder.
    KIO::StatJob *job = KIO::stat(url, KIO::StatJob::DestinationSide, KIO::StatBasic | KIO::StatResolveSymlink, KIO::HideProgressInfo);
    connect(job, &KJob::result, this, [this, url, callback, job] {
        m_looking.remove(url);
        const bool folder = !job->error() && job->statResult().isDir();
        const QUrl found = folder ? url : url.adjusted(QUrl::StripTrailingSlash).adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash);
        callback.call({QJSValue(found.toString())});
    });
}
