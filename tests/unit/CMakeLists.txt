# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later

# Unit tests: run with `ctest --test-dir build`.

find_package(Qt6 ${QT_MIN_VERSION} CONFIG REQUIRED COMPONENTS Test QuickTest)
include(ECMAddTests)

# The C++ parts, built from their sources (the QML module is a plugin).
ecm_add_test(launcherentriestest.cpp ${PROJECT_SOURCE_DIR}/src/launcherentries.cpp
    TEST_NAME launcherentriestest
    LINK_LIBRARIES Qt::Test Qt::DBus Qt::Qml)
target_include_directories(launcherentriestest PRIVATE ${PROJECT_SOURCE_DIR}/src)

# The browser's own MPRIS player, on a session bus of its own.
ecm_add_test(browserplayertest.cpp ${PROJECT_SOURCE_DIR}/src/browserplayer.cpp
    TEST_NAME browserplayertest
    LINK_LIBRARIES Qt::Test Qt::DBus Qt::Qml)
target_include_directories(browserplayertest PRIVATE ${PROJECT_SOURCE_DIR}/src)
find_program(DBUS_RUN_SESSION dbus-run-session)
if(DBUS_RUN_SESSION)
    set_tests_properties(browserplayertest PROPERTIES DISABLED TRUE)
    add_test(NAME browserplayertest-bus COMMAND ${DBUS_RUN_SESSION} -- $<TARGET_FILE:browserplayertest>)
endif()

# The JavaScript helpers (format.js, events.js), in Qt's own JS engine.
add_executable(qmltests qmltests.cpp)
target_compile_definitions(qmltests PRIVATE QUICK_TEST_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/qml")
target_link_libraries(qmltests PRIVATE Qt::QuickTest)
add_test(NAME qmltests COMMAND qmltests)
set_tests_properties(qmltests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

# The version is written in four places; they must agree.
add_test(NAME version COMMAND sh ${CMAKE_CURRENT_SOURCE_DIR}/check-version.sh
    WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
