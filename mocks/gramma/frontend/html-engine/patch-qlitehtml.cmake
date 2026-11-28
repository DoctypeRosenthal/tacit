# qlitehtml's QWidget conversion assumes a physical paint device. Gramma lays
# out HTML in CSS pixels and scales the finished tiles for the display.
set(container "${SOURCE_DIR}/src/container_qpainter.cpp")
file(READ "${container}" source)
set(old [=[    // magic factor of 11/12 to account for differences to webengine/webkit
    return m_paintDevice->physicalDpiY() * pt * 11.f / m_paintDevice->logicalDpiY() / 12.f;]=])
set(replacement [=[    // CSS absolute units use 96 pixels per inch and 72 points per inch.
    return pt * (96.f / 72.f);]=])
string(FIND "${source}" "${old}" old_position)
if(NOT old_position EQUAL -1)
    string(REPLACE "${old}" "${replacement}" source "${source}")
    file(WRITE "${container}" "${source}")
else()
    string(FIND "${source}" "${replacement}" new_position)
    if(new_position EQUAL -1)
        message(FATAL_ERROR "qlitehtml point conversion changed upstream. Review the CSS units patch.")
    endif()
endif()

# Gramma passes a QString encoded as UTF-8. MIME decoding has already happened.
set(old [=[createFromString(data.constData(),]=])
set(replacement [=[createFromString(
        litehtml::estring(litehtml::string(data.constData(), data.size()), litehtml::encoding::utf_8),]=])
string(FIND "${source}" "${old}" old_position)
if(NOT old_position EQUAL -1)
    string(REPLACE "${old}" "${replacement}" source "${source}")
    file(WRITE "${container}" "${source}")
else()
    string(FIND "${source}" "${replacement}" new_position)
    if(new_position EQUAL -1)
        message(FATAL_ERROR "qlitehtml document decoding changed upstream. Review the UTF-8 patch.")
    endif()
endif()
