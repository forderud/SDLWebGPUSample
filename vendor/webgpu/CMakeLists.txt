cmake_minimum_required(VERSION 3.22)
project(webgpu-backend-dawn VERSION 1.1.0)

# Provides a "webgpu" target exposing the standard <webgpu/webgpu.h> C API.
#
# * Native builds compile Dawn from source (see cmake/FetchDawn.cmake).
# * Emscripten builds use the "emdawnwebgpu" port, which is Dawn's own
#   implementation of webgpu.h on top of the browser's WebGPU JS API.
#
# Native builds and the Tint translator use the pinned Dawn revision.

add_library(webgpu INTERFACE)

if (EMSCRIPTEN)

	message(STATUS "Using Emdawnwebgpu (Emscripten port) backend for WebGPU")

	# This is used to advertise the flavor of WebGPU that this distribution provides
	target_compile_definitions(webgpu INTERFACE WEBGPU_BACKEND_EMSCRIPTEN)

	# The port replaces the deprecated -sUSE_WEBGPU and requires Emscripten >= 4.0.10.
	target_compile_options(webgpu INTERFACE --use-port=emdawnwebgpu)
	target_link_options(webgpu INTERFACE --use-port=emdawnwebgpu)

	# Tint translates embedded SPIR-V to WGSL for the browser at runtime.
	include(cmake/FetchDawn.cmake)
	set(HELLO_DAWN_SOURCE_DIR "${dawn_SOURCE_DIR}" PARENT_SCOPE)

else (EMSCRIPTEN)

	message(STATUS "Using Dawn backend for WebGPU")

	include(cmake/FetchDawn.cmake)

	# webgpu_dawn carries the include path of the generated <webgpu/webgpu.h>
	target_link_libraries(webgpu INTERFACE webgpu_dawn)

	# This is used to advertise the flavor of WebGPU that this distribution provides
	target_compile_definitions(webgpu INTERFACE WEBGPU_BACKEND_DAWN)

endif (EMSCRIPTEN)

# Copies the Dawn shared library next to the target when Dawn is built as a
# shared library. Does nothing for the (default) static monolithic build.
function(target_copy_webgpu_binaries Target)
	if (TARGET webgpu_dawn)
		get_target_property(_type webgpu_dawn TYPE)
		if (_type STREQUAL "SHARED_LIBRARY")
			add_custom_command(
				TARGET ${Target} POST_BUILD
				COMMAND "${CMAKE_COMMAND}" -E copy_if_different
					"$<TARGET_FILE:webgpu_dawn>" "$<TARGET_FILE_DIR:${Target}>"
				COMMENT "Copying $<TARGET_FILE_NAME:webgpu_dawn> next to ${Target}"
			)
		endif()
	endif()
endfunction()
