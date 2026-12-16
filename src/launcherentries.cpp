/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "launcherentries.h"

#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QDebug>

#include <cmath>
#include <limits>

using namespace Qt::StringLiterals;

LauncherEntries::LauncherEntries(QObject *parent)
    : QAbstractListModel(parent)
    , m_watcher(new QDBusServiceWatcher(this))
{
    auto bus = QDBusConnection::sessionBus();
    m_watcher->setConnection(bus);
    m_watcher->setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
    connect(m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, &LauncherEntries::onServiceUnregistered);

    // Any sender, any path.
    if (!bus.connect(QString(),
                     QString(),
                     u"com.canonical.Unity.LauncherEntry"_s,
                     u"Update"_s,
                     this,
                     SLOT(update(QString, QVariantMap, QDBusMessage)))) {
        qWarning() << "plasma-wisp: can't listen to com.canonical.Unity.LauncherEntry.Update:" << bus.lastError().message();
    }
}

LauncherEntries::~LauncherEntries() = default;

int LauncherEntries::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_entries.size();
}

QVariant LauncherEntries::data(const QModelIndex &index, int role) const
{
    if (!checkIndex(index, CheckIndexOption::IndexIsValid | CheckIndexOption::ParentIsInvalid)) {
        return {};
    }
    const Entry &entry = m_entries.at(index.row());
    switch (role) {
    case Qt::DisplayRole:
    case DesktopEntryRole:
        return desktopEntryFromUri(entry.appUri);
    case AppUriRole:
        return entry.appUri;
    case ProgressRole:
        return entry.progress;
    case ProgressVisibleRole:
        return entry.progressVisible;
    case CountRole:
        return entry.count;
    case CountVisibleRole:
        return entry.countVisible;
    case UrgentRole:
        return entry.urgent;
    }
    return {};
}

QHash<int, QByteArray> LauncherEntries::roleNames() const
{
    return {
        {Qt::DisplayRole, "display"},
        {AppUriRole, "appUri"},
        {DesktopEntryRole, "desktopEntry"},
        {ProgressRole, "progress"},
        {ProgressVisibleRole, "progressVisible"},
        {CountRole, "count"},
        {CountVisibleRole, "countVisible"},
        {UrgentRole, "urgent"},
    };
}

QString LauncherEntries::desktopEntryFromUri(const QString &appUri)
{
    QString entry = appUri;
    if (entry.startsWith("application://"_L1)) {
        entry = entry.mid(14);
    }
    if (entry.endsWith(".desktop"_L1)) {
        entry.chop(8);
    }
    return entry;
}

void LauncherEntries::apply(Entry &entry, const QVariantMap &properties, QList<int> *changedRoles) const
{
    auto take = [&](const QString &key, auto *field, int role, auto convert) {
        const auto found = properties.constFind(key);
        if (found == properties.constEnd()) {
            return;
        }
        const auto value = convert(*found);
        if (value != *field) {
            *field = value;
            changedRoles->append(role);
        }
    };

    // Sent as 0..1; kept as a percentage so tiny steps don't cause updates.
    take(u"progress"_s, &entry.progress, ProgressRole, [](const QVariant &v) {
        const double fraction = v.toDouble();
        return std::isfinite(fraction) ? qBound(0, qRound(fraction * 100), 100) : 0;
    });
    take(u"progress-visible"_s, &entry.progressVisible, ProgressVisibleRole, [](const QVariant &v) {
        return v.toBool();
    });
    take(u"count"_s, &entry.count, CountRole, [](const QVariant &v) {
        return static_cast<int>(qBound<qint64>(0, v.toLongLong(), qint64(std::numeric_limits<int>::max())));
    });
    take(u"count-visible"_s, &entry.countVisible, CountVisibleRole, [](const QVariant &v) {
        return v.toBool();
    });
    take(u"urgent"_s, &entry.urgent, UrgentRole, [](const QVariant &v) {
        return v.toBool();
    });
}

void LauncherEntries::update(const QString &appUri, const QVariantMap &properties, const QDBusMessage &message)
{
    if (appUri.isEmpty()) {
        return;
    }

    for (int row = 0; row < m_entries.size(); ++row) {
        Entry &entry = m_entries[row];
        if (entry.appUri != appUri) {
            continue;
        }
        QList<int> changedRoles;
        apply(entry, properties, &changedRoles);
        if (entry.service != message.service()) {
            const QString oldService = entry.service;
            entry.service = message.service();
            m_watcher->addWatchedService(entry.service);
            unwatchIfUnused(oldService);
        }
        if (!changedRoles.isEmpty()) {
            const QModelIndex idx = index(row, 0);
            Q_EMIT dataChanged(idx, idx, changedRoles);
        }
        return;
    }

    Entry entry;
    entry.appUri = appUri;
    entry.service = message.service();
    QList<int> changedRoles;
    apply(entry, properties, &changedRoles);

    beginInsertRows(QModelIndex(), m_entries.size(), m_entries.size());
    m_entries.append(entry);
    endInsertRows();
    m_watcher->addWatchedService(entry.service);
    Q_EMIT countChanged();
}

void LauncherEntries::onServiceUnregistered(const QString &service)
{
    m_watcher->removeWatchedService(service);
    for (int row = m_entries.size() - 1; row >= 0; --row) {
        if (m_entries.at(row).service == service) {
            beginRemoveRows(QModelIndex(), row, row);
            m_entries.removeAt(row);
            endRemoveRows();
            Q_EMIT countChanged();
        }
    }
}

void LauncherEntries::unwatchIfUnused(const QString &service)
{
    if (service.isEmpty()) {
        return;
    }
    for (const Entry &entry : std::as_const(m_entries)) {
        if (entry.service == service) {
            return;
        }
    }
    m_watcher->removeWatchedService(service);
}
