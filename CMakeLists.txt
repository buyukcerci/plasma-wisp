# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later

cmake_minimum_required(VERSION 3.22)

project(plasma-wisp VERSION 0.1.0)

set(QT_MIN_VERSION "6.6.0")
set(KF6_MIN_VERSION "6.8.0")
# The settings page uses what Plasma 6.6 brought (config.qml). Also in
# package/metadata.json.
set(PLASMA_MIN_VERSION "6.6.0")

find_package(ECM ${KF6_MIN_VERSION} REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
include(ECMQmlModule)
include(ECMFindQmlModule)
include(FeatureSummary)

find_package(Qt6 ${QT_MIN_VERSION} CONFIG REQUIRED COMPONENTS DBus Gui Qml Quick)
find_package(Plasma ${PLASMA_MIN_VERSION} REQUIRED)
find_package(KF6 ${KF6_MIN_VERSION} REQUIRED COMPONENTS I18n KIO Service)

# Needed at runtime only; checked here so a missing package shows up early.
ecm_find_qmlmodule(org.kde.layershell 1.0)
ecm_find_qmlmodule(org.kde.kirigami)
ecm_find_qmlmodule(org.kde.kwindowsystem)
# The settings page.
ecm_find_qmlmodule(org.kde.kcmutils)
ecm_find_qmlmodule(org.kde.kquickcontrols)
# From plasma-workspace: Plasma's MPRIS, task, notification and calendar
# models.
ecm_find_qmlmodule(org.kde.plasma.private.mpris)
ecm_find_qmlmodule(org.kde.taskmanager)
ecm_find_qmlmodule(org.kde.notificationmanager)
ecm_find_qmlmodule(org.kde.plasma.workspace.calendar)

add_subdirectory(src)

if(BUILD_TESTING)
    add_subdirectory(tests/unit)
endif()

plasma_install_package(package io.github.buyukcerci.plasmawisp)

# The translations, one file for each language: po/<language>/*.po.
ki18n_install(po)

install(FILES icons/io.github.buyukcerci.plasmawisp.svg
    DESTINATION ${KDE_INSTALL_ICONDIR}/hicolor/scalable/apps)

feature_summary(WHAT ALL INCLUDE_QUIET_PACKAGES FATAL_ON_MISSING_REQUIRED_PACKAGES)
