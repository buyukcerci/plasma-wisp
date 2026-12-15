/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QPointer>
#include <QRectF>
#include <QWindow>
#include <qqmlregistration.h>

/*!
 * Limits where a window accepts pointer input.
 *
 * The wisp's surface is larger than what it draws, so it has room to grow
 * without resizing the surface. Everything outside rect must let clicks
 * through to the windows below. QML's Window has no mask property, so this
 * sets QWindow::setMask(), which QtWayland turns into the surface's input
 * region (wl_surface.set_input_region).
 *
 * Usage:
 * \code
 * InputRegion {
 *     window: myWindow
 *     rect: Qt.rect(x, y, width, height) // in window coordinates
 * }
 * \endcode
 */
class InputRegion : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    Q_PROPERTY(QRectF rect READ rect WRITE setRect NOTIFY rectChanged)

public:
    using QObject::QObject;

    QWindow *window() const;
    void setWindow(QWindow *window);

    QRectF rect() const;
    void setRect(const QRectF &rect);

Q_SIGNALS:
    void windowChanged();
    void rectChanged();

private:
    void apply();

    QPointer<QWindow> m_window;
    QRectF m_rect;
};
