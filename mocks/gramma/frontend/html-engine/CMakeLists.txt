cmake_minimum_required(VERSION 3.21)
project(GrammaHtmlEngine LANGUAGES CXX)

find_package(Qt6 6.8 REQUIRED COMPONENTS Qml Quick Network Widgets)
qt_policy(SET QTP0001 NEW)
set(CMAKE_AUTOMOC ON)

include(FetchContent)
set(QLITEHTML_LIBRARY_TYPE STATIC)
FetchContent_Declare(qlitehtml
    GIT_REPOSITORY https://code.qt.io/playground/qlitehtml.git
    GIT_TAG dcab056bcf28fee0b7098f3ba4b4d9ee995e6ce6
    PATCH_COMMAND "${CMAKE_COMMAND}" -DSOURCE_DIR=<SOURCE_DIR> -P "${CMAKE_CURRENT_SOURCE_DIR}/patch-qlitehtml.cmake"
        COMMAND "${CMAKE_COMMAND}" -DSOURCE_DIR=<SOURCE_DIR> -P "${CMAKE_CURRENT_SOURCE_DIR}/fix-litehtml-visible-width.cmake"
)
function(load_qlitehtml)
    # Apply the compatibility floor only to this pinned dependency.
    if(NOT CMAKE_POLICY_VERSION_MINIMUM OR CMAKE_POLICY_VERSION_MINIMUM VERSION_LESS 3.11)
        set(CMAKE_POLICY_VERSION_MINIMUM 3.11)
    endif()
    FetchContent_MakeAvailable(qlitehtml)
endfunction()
load_qlitehtml()
FetchContent_GetProperties(qlitehtml)
set_property(DIRECTORY "${qlitehtml_SOURCE_DIR}/tests/manual/browser" PROPERTY EXCLUDE_FROM_ALL TRUE)

set(GRAMMA_QML_IMPORT_DIR "${CMAKE_BINARY_DIR}/qml" CACHE PATH "gràmma QML module output")
qt_add_qml_module(GrammaHtmlEngine
    URI Gramma.Html
    OUTPUT_DIRECTORY "${GRAMMA_QML_IMPORT_DIR}/Gramma/Html"
    SOURCES litehtmlitem.h litehtmlitem.cpp
)
target_compile_features(GrammaHtmlEngine PRIVATE cxx_std_17)
target_link_libraries(GrammaHtmlEngine PRIVATE Qt6::Qml Qt6::Quick Qt6::Network qlitehtml litehtml)
