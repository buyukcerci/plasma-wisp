/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QDBusServiceWatcher>
#include <QObject>
#include <QString>
#include <QVariantMap>
#include <qqmlregistration.h>

/*!
 * A browser's own MPRIS player, read straight from D-Bus.
 *
 * With Plasma Browser Integration a browser has two players: its own and the
 * integration's, whose kde:pid names the browser. Plasma's model hides the
 * browser's own then. But the integration follows whatever video last
 * started in a tab, even a muted preview under the mouse on YouTube's home
 * page, while the browser's own player stays on what is heard. To tell the
 * two apart the wisp needs the browser's own player too, so this finds the
 * MPRIS player that browserPid owns and mirrors the parts of Plasma's
 * PlayerContainer that the wisp uses. player is this object once found,
 * otherwise null.
 */
class BrowserPlayer : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(quint32 browserPid READ browserPid WRITE setBrowserPid NOTIFY browserPidChanged)
    Q_PROPERTY(QObject *player READ player NOTIFY playerChanged)

    Q_PROPERTY(QString track READ track NOTIFY trackChanged)
    Q_PROPERTY(QString artist READ artist NOTIFY changed)
    Q_PROPERTY(QString artUrl READ artUrl NOTIFY changed)
    Q_PROPERTY(QString identity READ identity NOTIFY changed)
    Q_PROPERTY(QString desktopEntry READ desktopEntry NOTIFY changed)
    Q_PROPERTY(quint32 instancePid READ instancePid NOTIFY changed)
    Q_PROPERTY(quint32 kdePid READ kdePid CONSTANT)
    Q_PROPERTY(int playbackStatus READ playbackStatus NOTIFY changed)
    Q_PROPERTY(double length READ length NOTIFY changed)
    Q_PROPERTY(qlonglong position READ position NOTIFY positionChanged)
    Q_PROPERTY(double rate READ rate NOTIFY changed)
    Q_PROPERTY(double volume READ volume NOTIFY changed)
    Q_PROPERTY(bool canControl READ canControl NOTIFY changed)
    Q_PROPERTY(bool canPlay READ canPlay NOTIFY changed)
    Q_PROPERTY(bool canPause READ canPause NOTIFY changed)
    Q_PROPERTY(bool canGoNext READ canGoNext NOTIFY changed)
    Q_PROPERTY(bool canGoPrevious READ canGoPrevious NOTIFY changed)
    Q_PROPERTY(bool canRaise READ canRaise NOTIFY changed)

public:
    explicit BrowserPlayer(QObject *parent = nullptr);

    quint32 browserPid() const;
    void setBrowserPid(quint32 pid);
    QObject *player();

    QString track() const;
    QString artist() const;
    QString artUrl() const;
    QString identity() const;
    QString desktopEntry() const;
    quint32 instancePid() const;
    quint32 kdePid() const;
    //! As Plasma's PlaybackStatus: 0 unknown, 1 stopped, 2 playing, 3 paused.
    int playbackStatus() const;
    double length() const;
    qlonglong position() const;
    double rate() const;
    double volume() const;
    bool canControl() const;
    bool canPlay() const;
    bool canPause() const;
    bool canGoNext() const;
    bool canGoPrevious() const;
    bool canRaise() const;

    Q_INVOKABLE void Play();
    Q_INVOKABLE void Pause();
    Q_INVOKABLE void Next();
    Q_INVOKABLE void Previous();
    Q_INVOKABLE void Raise();
    Q_INVOKABLE void updatePosition();

    //! The values of a D-Bus a{sv} as it arrives, nested in a QDBusArgument
    //! or not; empty when it is anything else.
    static QVariantMap toMap(const QVariant &value);

Q_SIGNALS:
    void browserPidChanged();
    void playerChanged();
    void changed();
    void trackChanged();
    void positionChanged();

private Q_SLOTS:
    void onPropertiesChanged(const QString &interface, const QVariantMap &changed, const QStringList &invalidated);
    void onSeeked(qlonglong position);

private:
    void rescan();
    void follow(const QString &service);
    void fetchAll();
    void apply(const QVariantMap &values);
    void call(const QString &method);

    quint32 m_browserPid = 0;
    QString m_service;
    quint32 m_instancePid = 0;
    QDBusServiceWatcher m_watcher;
    QVariantMap m_root;
    QVariantMap m_player;
    QVariantMap m_metadata;
    qlonglong m_position = 0;
};
