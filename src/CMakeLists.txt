# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later

# Private QML module with the few things QML can't do on its own.
ecm_add_qml_module(plasmawispprivate
    URI "io.github.buyukcerci.plasmawisp.private"
    GENERATE_PLUGIN_SOURCE
    DEPENDENCIES QtQuick
)

target_sources(plasmawispprivate PRIVATE
    applauncher.cpp
    applauncher.h
    browserplayer.cpp
    browserplayer.h
    clockwatch.cpp
    clockwatch.h
    inputregion.cpp
    inputregion.h
    launcherentries.cpp
    launcherentries.h
    localfiles.cpp
    localfiles.h
    mailnotifiersettings.cpp
    mailnotifiersettings.h
    processinfo.cpp
    processinfo.h
    windowkeeper.cpp
    windowkeeper.h
)

target_link_libraries(plasmawispprivate PRIVATE
    Qt::DBus
    Qt::Gui
    Qt::Qml
    KF6::KIOCore
    KF6::KIOGui
    KF6::Service
)

ecm_finalize_qml_module(plasmawispprivate DESTINATION ${KDE_INSTALL_QMLDIR})
