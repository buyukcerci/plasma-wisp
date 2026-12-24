# SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
# SPDX-License-Identifier: GPL-2.0-or-later

# Unit tests: run with `ctest --test-dir build`.

find_package(Qt6 ${QT_MIN_VERSION} CONFIG REQUIRED COMPONENTS Test QuickTest)
include(ECMAddTests)

# The C++ parts, built from their sources (the QML module is a plugin):
# wisp_add_test(<name> SOURCES <files in src/> LIBRARIES <targets>)
function(wisp_add_test name)
    cmake_parse_arguments(ARG "" "" "SOURCES;LIBRARIES" ${ARGN})
    list(TRANSFORM ARG_SOURCES PREPEND ${PROJECT_SOURCE_DIR}/src/)
    ecm_add_test(${name}.cpp ${ARG_SOURCES} TEST_NAME ${name} LINK_LIBRARIES Qt::Test Qt::Qml ${ARG_LIBRARIES})
    target_include_directories(${name} PRIVATE ${PROJECT_SOURCE_DIR}/src)
    set_tests_properties(${name} PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endfunction()

wisp_add_test(launcherentriestest SOURCES launcherentries.cpp LIBRARIES Qt::DBus)
wisp_add_test(browserplayertest SOURCES browserplayer.cpp LIBRARIES Qt::DBus)
wisp_add_test(clockwatchtest SOURCES clockwatch.cpp)
wisp_add_test(inputregiontest SOURCES inputregion.cpp LIBRARIES Qt::Gui)
wisp_add_test(localfilestest SOURCES localfiles.cpp LIBRARIES KF6::KIOCore)
wisp_add_test(mailnotifiersettingstest SOURCES mailnotifiersettings.cpp)
wisp_add_test(windowkeepertest SOURCES windowkeeper.cpp LIBRARIES Qt::Gui)
target_compile_definitions(windowkeepertest PRIVATE WISP_SCREENS="${CMAKE_CURRENT_SOURCE_DIR}/screens.json")

# Those that talk over D-Bus do so on a session bus of their own.
find_program(DBUS_RUN_SESSION dbus-run-session)
if(DBUS_RUN_SESSION)
    foreach(name launcherentriestest browserplayertest)
        set_tests_properties(${name} PROPERTIES DISABLED TRUE)
        add_test(NAME ${name}-bus COMMAND ${DBUS_RUN_SESSION} -- $<TARGET_FILE:${name}>)
    endforeach()
endif()

# The JavaScript helpers (format.js, events.js), in Qt's own JS engine, in
# English, and a little in Turkish, from the catalog as built. And what they
# read in the words of KDE's mail notifier, from stand-ins for its catalogs.
add_executable(qmltests qmltests.cpp)
find_program(MSGFMT msgfmt REQUIRED)
foreach(language tr uk)
    set(directory ${CMAKE_CURRENT_BINARY_DIR}/notifier-locale/${language}/LC_MESSAGES)
    set(catalog ${directory}/akonadi_newmailnotifier_agent.mo)
    add_custom_command(OUTPUT ${catalog}
        COMMAND ${CMAKE_COMMAND} -E make_directory ${directory}
        COMMAND ${MSGFMT} --output-file=${catalog} ${CMAKE_CURRENT_SOURCE_DIR}/notifier-po/${language}.po
        DEPENDS notifier-po/${language}.po
        VERBATIM)
    target_sources(qmltests PRIVATE ${catalog})
endforeach()
target_link_libraries(qmltests PRIVATE Qt::QuickTest Qt::Qml KF6::I18n KF6::I18nQml)
add_test(NAME qmltests COMMAND qmltests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml)
set_tests_properties(qmltests PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;LC_ALL=C.UTF-8;LANGUAGE=en_US")
target_compile_definitions(qmltests PRIVATE WISP_LOCALE_DIR="${PROJECT_BINARY_DIR}/locale"
    NOTIFIER_LOCALE_DIR="${CMAKE_CURRENT_BINARY_DIR}/notifier-locale")
add_test(NAME qmltests-tr COMMAND qmltests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml-tr)
set_tests_properties(qmltests-tr PROPERTIES SKIP_RETURN_CODE 77
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;LC_ALL=tr_TR.UTF-8;LANGUAGE=tr")
add_test(NAME qmltests-uk COMMAND qmltests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml-uk)
set_tests_properties(qmltests-uk PROPERTIES SKIP_RETURN_CODE 77
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;LC_ALL=uk_UA.UTF-8;LANGUAGE=uk")

# In a time zone where daylight saving time starts at midnight.
add_test(NAME qmltests-dst COMMAND qmltests -input ${CMAKE_CURRENT_SOURCE_DIR}/qml-dst)
set_tests_properties(qmltests-dst PROPERTIES SKIP_REGULAR_EXPRESSION "doesn't know Beirut"
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;LC_ALL=C.UTF-8;LANGUAGE=en_US;TZ=Asia/Beirut")

# The settings: every one is declared, read by the plasmoid and offered on
# the settings page. And every text is translated.
find_package(Python3 REQUIRED COMPONENTS Interpreter)
add_test(NAME settings COMMAND Python3::Interpreter ${CMAKE_CURRENT_SOURCE_DIR}/check_settings.py
    WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
add_test(NAME translations COMMAND Python3::Interpreter ${CMAKE_CURRENT_SOURCE_DIR}/check_translations.py
    WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})

# The module must load after a Plasma update without a rebuild.
add_test(NAME links COMMAND sh ${CMAKE_CURRENT_SOURCE_DIR}/check-links.sh ${CMAKE_OBJDUMP} $<TARGET_FILE:plasmawispprivate>)

# The version is written in four places; they must agree.
add_test(NAME version COMMAND sh ${CMAKE_CURRENT_SOURCE_DIR}/check-version.sh
    WORKING_DIRECTORY ${PROJECT_SOURCE_DIR})
