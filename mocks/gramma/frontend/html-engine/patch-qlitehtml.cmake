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

# Supply the reader with the nearest computed HTML background for each text run.
function(patch_text_paint path original replacement)
    file(READ "${path}" contents)
    string(FIND "${contents}" "${replacement}" patched)
    if(NOT patched EQUAL -1)
        return()
    endif()
    string(FIND "${contents}" "${original}" position)
    if(position EQUAL -1)
        message(FATAL_ERROR "qlitehtml text painting changed upstream: ${path}")
    endif()
    string(REPLACE "${original}" "${replacement}" contents "${contents}")
    file(WRITE "${path}" "${contents}")
endfunction()

file(READ "${SOURCE_DIR}/src/container_qpainter.h" callback_header)
if(callback_header MATCHES "TextColorCallback = std::function<QColor\\(const QPainter")
    patch_text_paint("${SOURCE_DIR}/src/container_qpainter.h"
        [=[std::function<QColor(const QPainter &, const QRectF &, const QColor &)>]=]
        [=[std::function<QColor(const QColor &, const QColor &)>]=])
endif()
patch_text_paint("${SOURCE_DIR}/src/container_qpainter.h"
    [=[    using PaletteCallback]=]
    [=[    using TextColorCallback = std::function<QColor(const QColor &, const QColor &)>;
    void setTextColorCallback(const TextColorCallback &callback);

    using PaletteCallback]=])
patch_text_paint("${SOURCE_DIR}/src/container_qpainter_p.h"
    [=[    DocumentContainer::PaletteCallback m_paletteCallback;]=]
    [=[    DocumentContainer::TextColorCallback m_textColorCallback;
    DocumentContainer::PaletteCallback m_paletteCallback;]=])
patch_text_paint("${container}"
    [=[void DocumentContainer::setPaletteCallback]=]
    [=[void DocumentContainer::setTextColorCallback(const TextColorCallback &callback)
{
    d->m_textColorCallback = callback;
}

void DocumentContainer::setPaletteCallback]=])

set(litehtml "${SOURCE_DIR}/src/3rdparty/litehtml")
patch_text_paint("${litehtml}/include/litehtml/document_container.h"
    [=[		virtual void				draw_text(litehtml::uint_ptr hdc, const char* text, litehtml::uint_ptr hFont, litehtml::web_color color, const litehtml::position& pos) = 0;]=]
    [=[		virtual void				draw_text(litehtml::uint_ptr hdc, const char* text, litehtml::uint_ptr hFont, litehtml::web_color color, const litehtml::position& pos) = 0;
		virtual void draw_text_on_background(uint_ptr hdc, const char* text, uint_ptr font, web_color color,
											 const position& pos, const background*)
		{
			draw_text(hdc, text, font, color, pos);
		}]=])
patch_text_paint("${litehtml}/src/el_text.cpp"
    [=[				doc->container()->draw_text(hdc, m_use_transformed ? m_transformed_text.c_str() : m_text.c_str(), font,
											color, pos);]=]
    [=[				const background* surface = nullptr;
				for (auto ancestor = el_parent; ancestor && !surface; ancestor = ancestor->parent())
					surface = ancestor->get_background(true);
				doc->container()->draw_text_on_background(hdc,
					m_use_transformed ? m_transformed_text.c_str() : m_text.c_str(), font, color, pos, surface);]=])
patch_text_paint("${SOURCE_DIR}/src/container_qpainter_p.h"
    [=[    litehtml::pixel_t pt_to_px(float pt) const override;]=]
    [=[    void draw_text_on_background(litehtml::uint_ptr hdc, const char *text, litehtml::uint_ptr font,
                                 litehtml::web_color color, const litehtml::position &pos,
                                 const litehtml::background *surface) override;
    litehtml::pixel_t pt_to_px(float pt) const override;]=])
patch_text_paint("${container}"
    [=[    const auto ink = toQColor(color);
    painter->setPen(m_textColorCallback ? m_textColorCallback(*painter, toQRectF(pos), ink) : ink);
    painter->drawText]=]
    [=[    painter->setPen(toQColor(color));
    painter->drawText]=])
patch_text_paint("${container}"
    [=[litehtml::pixel_t DocumentContainerPrivate::pt_to_px]=]
    [=[void DocumentContainerPrivate::draw_text_on_background(litehtml::uint_ptr hdc, const char *text,
    litehtml::uint_ptr font, litehtml::web_color color, const litehtml::position &pos,
    const litehtml::background *surface)
{
    auto *painter = toQPainter(hdc);
    painter->setFont(toQFont(font));
    const auto ink = toQColor(color);
    const auto background = surface ? toQColor(surface->m_color) : QColor();
    painter->setPen(m_textColorCallback ? m_textColorCallback(ink, background) : ink);
    painter->drawText(toQRectF(pos), 0, QString::fromUtf8(text));
}

litehtml::pixel_t DocumentContainerPrivate::pt_to_px]=])
