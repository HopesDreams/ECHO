cmake_minimum_required(VERSION 3.16)

project(ECHO VERSION 0.1 LANGUAGES CXX)

set(CMAKE_AUTOUIC ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(QT NAMES Qt6)
find_package(Qt${QT_VERSION_MAJOR} REQUIRED COMPONENTS Core Quick Network LinguistTools Xml Sql Widgets Gui)

include_directories(${PROJECT_SOURCE_DIR}/include)
link_directories(${PROJECT_SOURCE_DIR}/lib)

file(MAKE_DIRECTORY
    ${CMAKE_BINARY_DIR}/databases
    ${CMAKE_BINARY_DIR}/themePackages
)

set(PROJECT_SOURCES
    src/main.cpp
        qml.qrc
)

set(TS_FILES
    ${CMAKE_SOURCE_DIR}/languages/ECHO_zh_CN.ts
    ${CMAKE_SOURCE_DIR}/languages/ECHO_zh_TW.ts
)

qt_add_translations(
    ECHO TS_FILES ${TS_FILES}
)

qt_add_executable(ECHO
    MANUAL_FINALIZATION
    ${PROJECT_SOURCES}
    include/TcpClient.h src/TcpClient.cpp
    include/Switchlanguage.h src/Switchlanguage.cpp
    include/XML.h src/XML.cpp
    include/HASH.h src/HASH.cpp
    include/SQLite.h src/SQLite.cpp
    include/SystemTrayIcon.h src/SystemTrayIcon.cpp
    include/JSON.h src/JSON.cpp
    resources.qrc
    components/components.qrc
    dialogWindows/dialogWindows.qrc
    pages/pages.qrc
    windows/windows.qrc
)

if (WIN32)
    set(DLL_LIST
        "${PROJECT_SOURCE_DIR}/bin/argon2.dll"
    )

    foreach(dll ${DLL_LIST})
        add_custom_command(
            TARGET ECHO POST_BUILD
            COMMAND ${CMAKE_COMMAND} -E copy_if_different
                "${dll}"
                $<TARGET_FILE_DIR:ECHO>
        )
    endforeach()
endif()

qt_add_qml_module(ECHO
    URI ECHO
    QML_FILES
        main.qml
        components/AlterItem.qml
        components/ButtonItem.qml
        components/ComboBoxItem.qml
        components/ComboTextInputItem.qml
        components/IconButtonItem.qml
        components/LinkItem.qml
        components/TextInputItem.qml
        dialogWindows/EmailVerify.qml
        pages/languageSelect.qml
        pages/userLogin.qml
        pages/userRegister.qml
        windows/DialogWindowItem.qml
        windows/WindowItem.qml
)

target_link_libraries(ECHO
  PRIVATE Qt${QT_VERSION_MAJOR}::Core Qt${QT_VERSION_MAJOR}::Quick Qt${QT_VERSION_MAJOR}::Network Qt${QT_VERSION_MAJOR}::Xml Qt${QT_VERSION_MAJOR}::Sql Qt${QT_VERSION_MAJOR}::Widgets Qt${QT_VERSION_MAJOR}::Gui argon2)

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