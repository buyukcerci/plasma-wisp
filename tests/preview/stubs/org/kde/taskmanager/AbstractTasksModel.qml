// SPDX-License-Identifier: GPL-2.0-or-later
// Stand-in for Plasma's task model roles, for the preview only.
import QtQml
QtObject {
    enum AdditionalRoles { AppId = 257, AppName = 258, WinIdList = 262, IsWindow = 265, IsActive = 270,
        IsMinimized = 271, IsFullScreen = 272, ScreenGeometry = 273, Geometry = 274, IsMaximized = 275,
        IsOnAllVirtualDesktops = 285, VirtualDesktops = 286, Activities = 287, AppPid = 280, LastActivated = 290 }
}
