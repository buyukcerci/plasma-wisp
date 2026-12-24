/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QAbstractListModel>
#include <QDBusMessage>
#include <QElapsedTimer>
#include <QList>
#include <QString>
#include <QTimer>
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
 * Plasma's job tracker broadcasts the progress of KDE jobs (file copies) for
 * their app over the same signal, marked "proxied-for". Those are left out:
 * the wisp shows the jobs themselves (JobSource.qml).
 *
 * An app's row goes away when the app leaves the bus. A sender that is gone
 * right after its update, such as a script that runs `gdbus emit` for each
 * step, keeps its row a while longer (see setOrphanTimeout()), so its
 * progress can be seen, and a script that was stopped halfway doesn't leave
 * its row behind for good.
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

    //! How long, in milliseconds, the row of a short-lived sender stays after
    //! its last update.
    void setOrphanTimeout(int milliseconds);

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
        //! When this row was first sent by its service, and when it goes if
        //! that service was a short-lived one (0: it doesn't), in m_clock's ms.
        qint64 serviceSince = 0;
        qint64 expires = 0;
    };

    void apply(Entry &entry, const QVariantMap &properties, QList<int> *changedRoles) const;
    //! Makes entry service's, watched until it leaves the bus.
    void follow(Entry &entry, const QString &service);
    //! Stops watching service when no row comes from it any more.
    void unwatchIfUnused(const QString &service);
    //! service has left the bus: its rows go, now or in a while.
    void drop(const QString &service);
    void removeExpired();
    void removeRowAt(int row);

    QList<Entry> m_entries;
    QTimer m_expiry;
    //! Not the time of day, which can be set back.
    QElapsedTimer m_clock;
    int m_orphanTimeout = 30000;
    QDBusServiceWatcher *m_watcher;
};
