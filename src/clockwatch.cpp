/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "clockwatch.h"

#include <QDebug>
#include <QSocketNotifier>

#include <cerrno>
#include <cstdint>
#include <cstring>
#include <ctime>
#include <limits>

#include <sys/timerfd.h>
#include <unistd.h>

ClockWatch::ClockWatch(QObject *parent)
    : QObject(parent)
{
}

ClockWatch::~ClockWatch()
{
    stop();
}

bool ClockWatch::isEnabled() const
{
    return m_enabled;
}

void ClockWatch::setEnabled(bool enabled)
{
    if (m_enabled == enabled) {
        return;
    }
    m_enabled = enabled;
    if (enabled) {
        start();
    } else {
        stop();
    }
    Q_EMIT enabledChanged();
}

bool ClockWatch::isWatching() const
{
    return m_notifier != nullptr;
}

void ClockWatch::start()
{
    m_fd = timerfd_create(CLOCK_REALTIME, TFD_NONBLOCK | TFD_CLOEXEC);
    if (m_fd < 0 || !arm()) {
        qWarning() << "plasma-wisp: can't watch the clock:" << strerror(errno);
        stop();
        return;
    }
    m_notifier = new QSocketNotifier(m_fd, QSocketNotifier::Read, this);
    connect(m_notifier, &QSocketNotifier::activated, this, &ClockWatch::read);
}

void ClockWatch::stop()
{
    delete m_notifier;
    m_notifier = nullptr;
    if (m_fd >= 0) {
        close(m_fd);
        m_fd = -1;
    }
}

bool ClockWatch::arm()
{
    // A timer that never fires by itself; the kernel cancels it when the
    // clock jumps.
    itimerspec never{};
    never.it_value.tv_sec = std::numeric_limits<time_t>::max();
    for (int attempt = 0; attempt < 5; ++attempt) {
        if (timerfd_settime(m_fd, TFD_TIMER_ABSTIME | TFD_TIMER_CANCEL_ON_SET, &never, nullptr) == 0) {
            return true;
        }
        if (errno != ECANCELED) {
            return false;
        }
        // The clock jumped just now; once more.
    }
    return false;
}

void ClockWatch::read()
{
    uint64_t expirations = 0;
    const ssize_t size = ::read(m_fd, &expirations, sizeof(expirations));
    const bool canceled = size < 0 && errno == ECANCELED;
    if (size < 0 && !canceled) {
        return;
    }
    if (!arm()) {
        stop();
    }
    if (canceled) {
        Q_EMIT jumped();
    }
}
