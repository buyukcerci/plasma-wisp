/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QAbstractListModel>
#include <QDBusMessage>
#include <QList>
#include <QString>
#include <QVariantMap>
#include <qqmlregistration.h>

class QDBusServiceWatcher;

/*!
 * What apps report over the Unity Launcher API: progress (a browser's
 * downloads, say), a count and urgency, one row per app.
 *
 * Apps broadcast com.canonical.Unity.LauncherEntry.Update(app_uri, properties)
 * on the session bus; Plasma's task manager shows the same data on its
 * buttons. This model only listens to the broadcast. It does not register
 * the com.canonical.Unity service, which stays the task manager's.
 *
 * An app's row goes away when the app leaves the bus.
 */
class LauncherEntries : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT

    //! The number of rows.
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)

public:
    enum Roles {
        AppUriRole = Qt::UserRole + 1, //!< As the app sent it, e.g. "application://brave-browser.desktop"
        DesktopEntryRole, //!< The desktop file name without ".desktop", e.g. "brave-browser"
        ProgressRole, //!< 0 to 100
        ProgressVisibleRole,
        CountRole,
        CountVisibleRole,
        UrgentRole,
    };
    Q_ENUM(Roles)

    explicit LauncherEntries(QObject *parent = nullptr);
    ~LauncherEntries() override;

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    //! "application://foo.desktop" and "foo.desktop" become "foo".
    static QString desktopEntryFromUri(const QString &appUri);

Q_SIGNALS:
    void countChanged();

private Q_SLOTS:
    void update(const QString &appUri, const QVariantMap &properties, const QDBusMessage &message);
    void onServiceUnregistered(const QString &service);

private:
    struct Entry {
        QString appUri;
        QString service;
        int progress = 0;
        bool progressVisible = false;
        int count = 0;
        bool countVisible = false;
        bool urgent = false;
    };

    void apply(Entry &entry, const QVariantMap &properties, QList<int> *changedRoles) const;
    //! Stops watching service when no row comes from it any more.
    void unwatchIfUnused(const QString &service);

    QList<Entry> m_entries;
    QDBusServiceWatcher *m_watcher;
};
