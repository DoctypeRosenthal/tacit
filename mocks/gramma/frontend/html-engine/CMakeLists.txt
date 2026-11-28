cmake_minimum_required(VERSION 3.21)
project(GrammaHtmlEngine LANGUAGES CXX)

find_package(Qt6 6.8 REQUIRED COMPONENTS Qml Network WebEngineCore WebEngineQuick)
qt_policy(SET QTP0001 NEW)
set(CMAKE_AUTOMOC ON)

set(GRAMMA_QML_IMPORT_DIR "${CMAKE_BINARY_DIR}/qml" CACHE PATH "gràmma QML module output")
qt_add_qml_module(GrammaHtmlEngine
    URI Gramma.Html
    OUTPUT_DIRECTORY "${GRAMMA_QML_IMPORT_DIR}/Gramma/Html"
    SOURCES webprofile.h
)
set_target_properties(GrammaHtmlEngine PROPERTIES AUTOMOC ON)
target_compile_features(GrammaHtmlEngine PRIVATE cxx_std_17)
target_link_libraries(GrammaHtmlEngine PRIVATE Qt6::Qml Qt6::Network Qt6::WebEngineCore Qt6::WebEngineQuick)
