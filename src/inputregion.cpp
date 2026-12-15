/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "inputregion.h"

#include <QRegion>

QWindow *InputRegion::window() const
{
    return m_window;
}

void InputRegion::setWindow(QWindow *window)
{
    if (m_window == window) {
        return;
    }
    m_window = window;
    apply();
    Q_EMIT windowChanged();
}

QRectF InputRegion::rect() const
{
    return m_rect;
}

void InputRegion::setRect(const QRectF &rect)
{
    if (m_rect == rect) {
        return;
    }
    m_rect = rect;
    apply();
    Q_EMIT rectChanged();
}

void InputRegion::apply()
{
    if (!m_window) {
        return;
    }

    QRect region = m_rect.toAlignedRect();
    if (region.isEmpty()) {
        // An empty mask means "no mask", which would make the whole surface
        // take input. Keep a single pixel in the corner instead, which is
        // always transparent.
        region = QRect(0, 0, 1, 1);
    }
    m_window->setMask(QRegion(region));
}
