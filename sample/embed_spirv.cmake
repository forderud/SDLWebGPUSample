cmake_minimum_required(VERSION 3.22)

function(EncodeSpirv INPUT_ARRAY OUTPUT_ARRAY)
	file(READ "${INPUT_ARRAY}" SPIRV_HEX HEX)
	string(REGEX MATCHALL ".." SPIRV_BYTES "${SPIRV_HEX}")
	list(LENGTH SPIRV_BYTES SPIRV_SIZE)
	math(EXPR WORD_COUNT "${SPIRV_SIZE} / 4")
	math(EXPR REMAINDER "${SPIRV_SIZE} % 4")
	if(NOT REMAINDER EQUAL 0)
		message(FATAL_ERROR "SPIR-V size must be a multiple of 4 bytes")
	endif()

	set(SPIRV_ITEMS "")
	foreach(WORD_INDEX RANGE 0 ${WORD_COUNT})
		if(WORD_INDEX EQUAL WORD_COUNT)
			break()
		endif()
		math(EXPR BYTE_OFFSET "${WORD_INDEX} * 4")
		list(GET SPIRV_BYTES ${BYTE_OFFSET} BYTE0)
		math(EXPR BYTE_OFFSET "${BYTE_OFFSET} + 1")
		list(GET SPIRV_BYTES ${BYTE_OFFSET} BYTE1)
		math(EXPR BYTE_OFFSET "${BYTE_OFFSET} + 1")
		list(GET SPIRV_BYTES ${BYTE_OFFSET} BYTE2)
		math(EXPR BYTE_OFFSET "${BYTE_OFFSET} + 1")
		list(GET SPIRV_BYTES ${BYTE_OFFSET} BYTE3)
		string(APPEND SPIRV_ITEMS "    0x${BYTE3}${BYTE2}${BYTE1}${BYTE0}u,\n")
	endforeach()
	set(${OUTPUT_ARRAY} "${SPIRV_ITEMS}" PARENT_SCOPE)
endfunction()

EncodeSpirv(${VERTEX_INPUT} VERTEX_ITEMS)
EncodeSpirv(${FRAGMENT_INPUT} FRAGMENT_ITEMS)

file(WRITE "${OUTPUT}"
"#pragma once\n"
"#include <cstdint>\n\n"
"static const uint32_t kVertexSpirv[] = {\n"
"${VERTEX_ITEMS}"
"};\n\n"
"static const uint32_t kFragmentSpirv[] = {\n"
"${FRAGMENT_ITEMS}"
"};\n")
