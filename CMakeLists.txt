cmake_minimum_required(VERSION 3.16)

project(ECHO VERSION 0.1 LANGUAGES CXX)

set(CMAKE_AUTOUIC ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(QT NAMES Qt6 Qt5 REQUIRED COMPONENTS Core Quick Network LinguistTools Xml)
find_package(Qt${QT_VERSION_MAJOR} REQUIRED COMPONENTS Core Quick Network LinguistTools Xml)

set(PROJECT_SOURCES
    main.cpp
        qml.qrc
)

set(TS_FILES
    ${CMAKE_SOURCE_DIR}/translations/ECHO_zh_CN.ts
    ${CMAKE_SOURCE_DIR}/translations/ECHO_zh_TW.ts
)

qt_add_translations(
    ECHO TS_FILES ${TS_FILES}
)

if(${QT_VERSION_MAJOR} GREATER_EQUAL 6)
    qt_add_executable(ECHO
        MANUAL_FINALIZATION
        ${PROJECT_SOURCES}
        TcpSocket.h TcpSocket.cpp
        SHA256.h SHA256.cpp
        SHA256.h SHA256.cpp
        Switchlanguage.h Switchlanguage.cpp
        resources.qrc
        XML.h XML.cpp
        pages/pages.qrc
        components/components.qrc
        dialogWindows/dialogWindows.qrc
        windows/windows.qrc

    )

else()
    if(ANDROID)
        add_library(ECHO SHARED
            ${PROJECT_SOURCES}
        )

    else()
        add_executable(ECHO
          ${PROJECT_SOURCES}
        )
    endif()
endif()

target_link_libraries(ECHO
  PRIVATE Qt${QT_VERSION_MAJOR}::Core Qt${QT_VERSION_MAJOR}::Quick Qt${QT_VERSION_MAJOR}::Network Qt${QT_VERSION_MAJOR}::Xml)

if(${QT_VERSION} VERSION_LESS 6.1.0)
  set(BUNDLE_ID_OPTION MACOSX_BUNDLE_GUI_IDENTIFIER com.example.ECHO)
endif()
set_target_properties(ECHO PROPERTIES
    ${BUNDLE_ID_OPTION}
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
)

include(GNUInstallDirs)
install(TARGETS ECHO
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR})

if(QT_VERSION_MAJOR EQUAL 6)
    qt_import_qml_plugins(ECHO)
    qt_finalize_executable(ECHO)
endif()