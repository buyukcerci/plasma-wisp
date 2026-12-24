/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "windowkeeper.h"

#include <QGuiApplication>
#include <QMetaMethod>
#include <QScopedValueRollback>
#include <QScreen>

#include <algorithm>
#include <array>

namespace
{
// Screens come and go in several steps; look when they have been quiet for
// this long (ms).
constexpr int s_settleTime = 300;
// A window the compositor closes again right after it was shown is tried
// again less and less often, up to this (ms).
constexpr int s_maxRetryDelay = 30000;
// The signals of Plasma::Corona after which screen 0 may be another one, or
// be told of for the first time. Which types they carry differs between
// Plasma's versions.
constexpr std::array s_coronaSignals{
    "containmentAdded",
    "screenAdded",
    "screenGeometryChanged",
    "screenOwnerChanged",
    "screenRemoved",
    "startupCompleted",
};
}

WindowKeeper::WindowKeeper(QObject *parent)
    : QObject(parent)
{
    m_settle.setSingleShot(true);
    connect(&m_settle, &QTimer::timeout, this, &WindowKeeper::update);

    connect(qGuiApp, &QGuiApplication::screenAdded, this, [this](QScreen *screen) {
        watchScreen(screen);
        screensChanged();
    });
    connect(qGuiApp, &QGuiApplication::screenRemoved, this, &WindowKeeper::screensChanged);
    connect(qGuiApp, &QGuiApplication::primaryScreenChanged, this, &WindowKeeper::screensChanged);
    const QList<QScreen *> screens = QGuiApplication::screens();
    for (QScreen *screen : screens) {
        watchScreen(screen);
    }
}

void WindowKeeper::watchScreen(QScreen *screen)
{
    connect(screen, &QScreen::geometryChanged, this, &WindowKeeper::screensChanged);
}

QWindow *WindowKeeper::window() const
{
    return m_window;
}

void WindowKeeper::setWindow(QWindow *window)
{
    if (m_window == window) {
        return;
    }
    if (m_window) {
        disconnect(m_window, nullptr, this, nullptr);
    }
    m_window = window;
    if (m_window) {
        connect(m_window, &QWindow::visibleChanged, this, &WindowKeeper::onVisibleChanged);
    }
    update();
    Q_EMIT windowChanged();
}

QObject *WindowKeeper::corona() const
{
    return m_corona;
}

void WindowKeeper::setCorona(QObject *corona)
{
    if (m_corona == corona) {
        return;
    }
    if (m_corona) {
        disconnect(m_corona, nullptr, this, nullptr);
    }
    m_corona = corona;
    if (m_corona) {
        const QMetaObject *type = m_corona->metaObject();
        const QMetaMethod changed = staticMetaObject.method(staticMetaObject.indexOfSlot("screensChanged()"));
        for (int i = 0; i < type->methodCount(); ++i) {
            const QMetaMethod method = type->method(i);
            const bool wanted = std::find(s_coronaSignals.begin(), s_coronaSignals.end(), method.name()) != s_coronaSignals.end();
            if (wanted && method.methodType() == QMetaMethod::Signal) {
                connect(m_corona, method, this, changed);
            }
        }
    }
    screensChanged();
    Q_EMIT coronaChanged();
}

bool WindowKeeper::isShown() const
{
    return m_shown;
}

void WindowKeeper::setShown(bool shown)
{
    if (m_shown == shown) {
        return;
    }
    m_shown = shown;
    update();
    Q_EMIT shownChanged();
}

QRect WindowKeeper::plasmasPrimaryScreen() const
{
    if (!m_corona) {
        return {};
    }
    const QObjectList children = m_corona->children();
    for (const QObject *child : children) {
        if (!child->inherits("Plasma::Containment")) {
            continue;
        }
        bool known = false;
        const int screen = child->property("screen").toInt(&known);
        if (!known || screen != 0) {
            continue;
        }
        // Only asked of this one: another's screen may be gone, and Plasma
        // then has nothing to tell but a warning.
        const QRect geometry = child->property("screenGeometry").toRectF().toRect();
        if (!geometry.isEmpty()) {
            return geometry;
        }
    }
    return {};
}

QScreen *WindowKeeper::targetScreen() const
{
    if (const QRect geometry = plasmasPrimaryScreen(); !geometry.isEmpty()) {
        const QList<QScreen *> screens = QGuiApplication::screens();
        for (QScreen *screen : screens) {
            if (screen->geometry() == geometry) {
                return screen;
            }
        }
    }
    // With every monitor gone, Qt keeps a placeholder of no size.
    QScreen *primary = QGuiApplication::primaryScreen();
    return primary && !primary->geometry().isEmpty() ? primary : nullptr;
}

void WindowKeeper::screensChanged()
{
    m_retryDelay = 0;
    m_settle.start(s_settleTime);
}

void WindowKeeper::onVisibleChanged(bool visible)
{
    if (visible || m_updating || !m_shown) {
        return;
    }
    // Closed by the compositor. That comes with a change of screens, which
    // also gets here; if it keeps coming without one, don't fight it.
    const bool atOnce = m_sinceShown.isValid() && m_sinceShown.elapsed() < 5000;
    m_retryDelay = atOnce ? qBound(s_settleTime, m_retryDelay * 2, s_maxRetryDelay) : s_settleTime;
    m_settle.start(m_retryDelay);
}

void WindowKeeper::update()
{
    if (!m_window) {
        return;
    }
    const QScopedValueRollback updating(m_updating, true);
    if (!m_shown) {
        m_window->hide();
        return;
    }
    QScreen *screen = targetScreen();
    if (!screen || (m_window->isVisible() && m_window->screen() == screen)) {
        return;
    }
    m_window->hide();
    // Qt puts a window on the screen its position is on when it makes it, and
    // a wisp's position is 0,0 whatever its screen: that comes first.
    m_window->create();
    m_window->setScreen(screen);
    m_window->show();
    m_sinceShown.start();
}
