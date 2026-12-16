#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later
"""A plain window for realkde.py to move around in the nested KWin.

    test_window.py TITLE APP_ID
"""

import sys

from PySide6.QtGui import QColor, QGuiApplication, QPainter, QRasterWindow


class Window(QRasterWindow):
    def paintEvent(self, event):
        painter = QPainter(self)
        painter.fillRect(0, 0, self.width(), self.height(), QColor("#556677"))
        painter.end()


def main():
    app = QGuiApplication(sys.argv)
    app.setDesktopFileName(sys.argv[2])
    window = Window()
    window.setTitle(sys.argv[1])
    window.resize(800, 500)
    window.show()
    print(f"window {sys.argv[1]} shown", flush=True)
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
