# Main executable project
if(NOT EMSCRIPTEN)
	set(VERTEX_SPIRV "${CMAKE_CURRENT_BINARY_DIR}/vertex.spv")
	set(FRAGMENT_SPIRV "${CMAKE_CURRENT_BINARY_DIR}/fragment.spv")
	set(SHADER_HEADER "${CMAKE_CURRENT_BINARY_DIR}/shader_spirv.h")

	add_custom_command(
		OUTPUT "${VERTEX_SPIRV}"
		COMMAND tint -f spirv --ep vs_main -o "${VERTEX_SPIRV}" "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl"
		DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl" tint
		VERBATIM
	)
	add_custom_command(
		OUTPUT "${FRAGMENT_SPIRV}"
		COMMAND tint -f spirv --ep fs_main -o "${FRAGMENT_SPIRV}" "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl"
		DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl" tint
		VERBATIM
	)
	add_custom_command(
		OUTPUT "${SHADER_HEADER}"
		COMMAND "${CMAKE_COMMAND}"
			-DVERTEX_INPUT=${VERTEX_SPIRV}
			-DFRAGMENT_INPUT=${FRAGMENT_SPIRV}
			-DOUTPUT=${SHADER_HEADER}
			-P "${CMAKE_CURRENT_SOURCE_DIR}/embed_spirv.cmake"
		DEPENDS "${VERTEX_SPIRV}" "${FRAGMENT_SPIRV}" "${CMAKE_CURRENT_SOURCE_DIR}/embed_spirv.cmake"
		VERBATIM
	)
else()
	file(READ "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl" SHADER_SOURCE)
	configure_file("${CMAKE_CURRENT_SOURCE_DIR}/shader.h.in" "${CMAKE_CURRENT_BINARY_DIR}/shader.h" @ONLY)
	set(SHADER_HEADER "${CMAKE_CURRENT_BINARY_DIR}/shader.h")
endif()

add_executable(hello WIN32 hello.cpp)
target_include_directories(hello PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")
if(NOT EMSCRIPTEN)
	target_sources(hello PRIVATE "${SHADER_HEADER}")
endif()

# Link to SDL3 & webgpu
target_link_libraries(hello PRIVATE SDL3::SDL3 webgpu)
