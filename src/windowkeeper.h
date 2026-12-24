/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <QWindow>
#include <qqmlregistration.h>

/*!
 * Keeps the wisp's window up, on Plasma's primary screen.
 *
 * - Qt's own primary screen is just the first one the compositor announced.
 *   The one marked primary in the display settings is Plasma's screen 0,
 *   which its containments (the desktops and panels) tell of.
 * - A layer-shell surface belongs to one screen. When that goes (a monitor
 *   unplugged or switched off), the compositor closes the surface and Qt
 *   hides the window for good, so it has to be shown again, once there is a
 *   screen to show it on.
 * - A surface can't move to another screen either; it is made anew there.
 *
 * Shows the window itself: leave its visible property alone.
 *
 * Plasma's objects are only asked by the names of their properties and
 * signals. Using their classes would link the module to libPlasma, whose
 * version number changes with some Plasma releases, and from then on the
 * wisp would not load until it is rebuilt.
 */
class WindowKeeper : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    //! The Plasma::Corona the widget lives in, or null (then Qt's primary
    //! screen is used).
    Q_PROPERTY(QObject *corona READ corona WRITE setCorona NOTIFY coronaChanged)
    //! Whether the window should be up. Off until set, so that the window's
    //! other properties are in place when it first shows.
    Q_PROPERTY(bool shown READ isShown WRITE setShown NOTIFY shownChanged)

public:
    explicit WindowKeeper(QObject *parent = nullptr);

    QWindow *window() const;
    void setWindow(QWindow *window);

    QObject *corona() const;
    void setCorona(QObject *corona);

    bool isShown() const;
    void setShown(bool shown);

    //! The screen the window belongs on, or null while there is none.
    QScreen *targetScreen() const;

Q_SIGNALS:
    void windowChanged();
    void coronaChanged();
    void shownChanged();

private Q_SLOTS:
    //! The screens changed: look again once they have settled.
    void screensChanged();

private:
    void watchScreen(QScreen *screen);
    //! Where Plasma's screen 0 is, or empty when it doesn't tell.
    QRect plasmasPrimaryScreen() const;
    void onVisibleChanged(bool visible);
    void update();

    QPointer<QWindow> m_window;
    QPointer<QObject> m_corona;
    bool m_shown = false;
    //! Set while this hides or shows the window itself.
    bool m_updating = false;
    QTimer m_settle;
    QElapsedTimer m_sinceShown;
    int m_retryDelay = 0;
};
