set(document "${SOURCE_DIR}/src/3rdparty/litehtml/src/document.cpp")
file(READ "${document}" source)
set(old [=[			m_root_render->calc_document_size(m_size);
		}
	}
	return ret;]=])
set(replacement [=[			m_root_render->calc_document_size(m_size);
			// A fixed-width table can paint visible descendants beyond its layout box.
			position painted(0, 0, m_size.width, m_size.height);
			m_root_render->get_redraw_box(painted);
			m_size.width = std::max(m_size.width, painted.right());
		}
	}
	return ret;]=])
string(FIND "${source}" "${old}" old_position)
if(NOT old_position EQUAL -1)
    string(REPLACE "${old}" "${replacement}" source "${source}")
    file(WRITE "${document}" "${source}")
else()
    string(FIND "${source}" "${replacement}" new_position)
    if(new_position EQUAL -1)
        message(FATAL_ERROR "litehtml document layout changed upstream. Review the visible width patch.")
    endif()
endif()
