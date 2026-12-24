/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <qqmlregistration.h>

class QSocketNotifier;

/*!
 * Tells when the clock jumps: the computer woke from sleep, or the time was
 * set.
 *
 * A QML Timer counts the time the computer was awake, so after a sleep it
 * fires late by as long as that took. Whatever waits for a time of day has to
 * look at the clock again then. The kernel tells (timerfd_create(2),
 * TFD_TIMER_CANCEL_ON_SET), so nothing polls and nothing wakes up for it.
 */
class ClockWatch : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    //! Off: nothing is watched.
    Q_PROPERTY(bool enabled READ isEnabled WRITE setEnabled NOTIFY enabledChanged)

public:
    explicit ClockWatch(QObject *parent = nullptr);
    ~ClockWatch() override;

    bool isEnabled() const;
    void setEnabled(bool enabled);

    //! Whether the kernel is watching the clock for this.
    bool isWatching() const;

Q_SIGNALS:
    void enabledChanged();
    void jumped();

private:
    void start();
    void stop();
    bool arm();
    void read();

    bool m_enabled = false;
    int m_fd = -1;
    QSocketNotifier *m_notifier = nullptr;
};
