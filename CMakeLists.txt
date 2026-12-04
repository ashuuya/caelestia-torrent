# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.21)

project(caelestia-torrent VERSION 0.13.0 LANGUAGES CXX)

include(GNUInstallDirs)

find_package(Qt6 REQUIRED COMPONENTS Core DBus)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

add_executable(caelestia-torrent-tray tray/main.cpp)
target_link_libraries(caelestia-torrent-tray PRIVATE Qt6::Core Qt6::DBus)
target_compile_definitions(caelestia-torrent-tray PRIVATE CAELESTIA_TORRENT_VERSION="${PROJECT_VERSION}")
install(TARGETS caelestia-torrent-tray DESTINATION ${CMAKE_INSTALL_LIBEXECDIR})

file(GLOB APP_QML CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/*.qml")
configure_file(Version.qml.in ${CMAKE_CURRENT_BINARY_DIR}/Version.qml @ONLY)
install(FILES ${APP_QML} ${CMAKE_CURRENT_BINARY_DIR}/Version.qml README.md LICENSE DESTINATION share/caelestia-torrent)
install(DIRECTORY js DESTINATION share/caelestia-torrent)
install(DIRECTORY i18n DESTINATION share/caelestia-torrent)
install(FILES
    extern/caelestia-palette/qmldir
    extern/caelestia-palette/CaelestiaPalette.qml
    extern/caelestia-palette/PaletteMath.qml
    DESTINATION share/caelestia-torrent/extern/caelestia-palette)

configure_file(bin/caelestia-torrent.in ${CMAKE_CURRENT_BINARY_DIR}/caelestia-torrent @ONLY)
install(PROGRAMS ${CMAKE_CURRENT_BINARY_DIR}/caelestia-torrent DESTINATION ${CMAKE_INSTALL_BINDIR})

configure_file(data/caelestia-torrent.desktop.in ${CMAKE_CURRENT_BINARY_DIR}/caelestia-torrent.desktop @ONLY)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/caelestia-torrent.desktop DESTINATION share/applications)

install(FILES data/icons/hicolor/scalable/apps/caelestia-torrent.svg
    DESTINATION share/icons/hicolor/scalable/apps)
