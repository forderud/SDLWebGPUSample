# Based on the "Learn WebGPU for C++" WebGPU-distribution project.
#   https://github.com/eliemichel/WebGPU-distribution
#
# MIT License
# Copyright (c) 2022-2025 Elie Michel and the wgpu-native authors
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.

# Prevent multiple includes
if (TARGET webgpu_dawn)
	return()
endif()

# Dawn release tag. Must match the emdawnwebgpu package used by the Emscripten
# port so that native and web builds share the same webgpu.h revision.
file(STRINGS "${CMAKE_CURRENT_LIST_DIR}/../dawn-git-tag.txt" DAWN_GIT_TAG LIMIT_COUNT 1)
string(STRIP "${DAWN_GIT_TAG}" DAWN_GIT_TAG)

set(DAWN_SOURCE_MIRROR "https://github.com/google/dawn" CACHE STRING
	"The repository where to find Dawn source code.")

include(FetchContent)
find_package(Python3 REQUIRED)
find_package(Git REQUIRED)

# A minimal choice of backends: one per platform.
if (EMSCRIPTEN)
	set(_dawn_d3d12 OFF)
	set(_dawn_vulkan OFF)
	set(_dawn_metal OFF)
elseif (WIN32)
	set(_dawn_d3d12 OFF)
	set(_dawn_vulkan ON)
	set(_dawn_metal OFF)
elseif (APPLE)
	set(_dawn_d3d12 OFF)
	set(_dawn_vulkan OFF)
	set(_dawn_metal ON)
else()
	set(_dawn_d3d12 OFF)
	set(_dawn_vulkan ON)
	set(_dawn_metal OFF)
endif()
option(DAWN_ENABLE_D3D12 "Enable compilation of the D3D12 backend" ${_dawn_d3d12})
option(DAWN_ENABLE_VULKAN "Enable compilation of the Vulkan backend" ${_dawn_vulkan})
option(DAWN_ENABLE_METAL "Enable compilation of the Metal backend" ${_dawn_metal})
option(DAWN_ENABLE_D3D11 "Enable compilation of the D3D11 backend" OFF)
option(DAWN_ENABLE_NULL "Enable compilation of the Null backend" OFF)
option(DAWN_ENABLE_DESKTOP_GL "Enable compilation of the OpenGL backend" OFF)
option(DAWN_ENABLE_OPENGLES "Enable compilation of the OpenGL ES backend" OFF)
if (WIN32)
	set(DAWN_ENABLE_D3D12 OFF CACHE BOOL "Enable compilation of the D3D12 backend" FORCE)
	set(DAWN_ENABLE_VULKAN ON CACHE BOOL "Enable compilation of the Vulkan backend" FORCE)
endif()
option(DAWN_ENABLE_SPIRV_VALIDATION "Enable validation of SPIR-V" OFF)
option(DAWN_USE_GLFW "Enable compilation of the GLFW windowing utils" OFF)
option(DAWN_USE_WINDOWS_UI "Enable support for Windows UI surface" OFF)
option(DAWN_USE_BUILT_DXC "Enable building and using DXC by the D3D12 backend" OFF)
# Load d3dcompiler_47.dll etc. from the system instead of copying them from the SDK.
option(DAWN_FORCE_SYSTEM_COMPONENT_LOAD "Allow system component fallback" ON)

# Disable everything that is not needed to produce the webgpu_dawn library.
option(DAWN_BUILD_SAMPLES "Enables building Dawn's samples" OFF)
option(DAWN_BUILD_TESTS "Enables building Dawn's tests" OFF)
option(DAWN_BUILD_PROTOBUF "Build the protobuf dependencies" OFF)
option(TINT_BUILD_IR_BINARY "Build IR binary format support" OFF)
set(TINT_BUILD_CMD_TOOLS ON CACHE BOOL "Build the Tint command line tools" FORCE)
option(TINT_BUILD_TESTS "Build tests" OFF)
option(TINT_BUILD_GLSL_VALIDATOR "Build the GLSL output validator" OFF)
set(TINT_BUILD_SPV_READER ON CACHE BOOL "Build the SPIR-V input reader" FORCE)
set(TINT_BUILD_SPV_WRITER ON CACHE BOOL "Build the SPIR-V output writer" FORCE)
set(TINT_BUILD_HLSL_WRITER OFF CACHE BOOL "Build the HLSL output writer" FORCE)
set(TINT_BUILD_MSL_WRITER OFF CACHE BOOL "Build the MSL output writer" FORCE)

if (EMSCRIPTEN)
	set(DAWN_BUILD_MONOLITHIC_LIBRARY OFF CACHE STRING "Build monolithic Dawn library" FORCE)
	set(TINT_BUILD_CMD_TOOLS OFF CACHE BOOL "Build the Tint command line tools" FORCE)
	set(TINT_BUILD_SPV_WRITER OFF CACHE BOOL "Build the SPIR-V output writer" FORCE)
	set(TINT_BUILD_WGSL_READER OFF CACHE BOOL "Build the WGSL input reader" FORCE)
	set(TINT_BUILD_WGSL_WRITER ON CACHE BOOL "Build the WGSL output writer" FORCE)
endif()

# We fetch Dawn's third-party dependencies ourselves (see below) with a
# trimmed-down list, instead of letting Dawn run its own script.
set(DAWN_FETCH_DEPENDENCIES OFF CACHE BOOL "" FORCE)

set(_dawn_base_dir "${FETCHCONTENT_BASE_DIR}")
if (NOT _dawn_base_dir)
	set(_dawn_base_dir "${CMAKE_BINARY_DIR}/_deps")
endif()

# Manual download mode, even shallower than GIT_SHALLOW ON
FetchContent_Populate(dawn
	SOURCE_DIR "${_dawn_base_dir}/dawn-src"
	BINARY_DIR "${_dawn_base_dir}/dawn-build"
	SUBBUILD_DIR "${_dawn_base_dir}/dawn-subbuild"
	DOWNLOAD_COMMAND
		"${CMAKE_COMMAND}" -E make_directory "${_dawn_base_dir}/dawn-src" &&
		cd "${_dawn_base_dir}/dawn-src" &&
		"${GIT_EXECUTABLE}" init -q &&
		"${GIT_EXECUTABLE}" fetch --depth=1 "${DAWN_SOURCE_MIRROR}" "${DAWN_GIT_TAG}" &&
		"${GIT_EXECUTABLE}" reset -q --hard FETCH_HEAD
)

# Only the third-party sources required for the backends enabled above.
set(_dawn_deps
	third_party/abseil-cpp
	third_party/jinja2
	third_party/markupsafe
	third_party/spirv-headers/src
)
if (TINT_BUILD_SPV_READER OR TINT_BUILD_SPV_WRITER)
	list(APPEND _dawn_deps
		third_party/spirv-tools/src
	)
endif()
if (DAWN_ENABLE_VULKAN)
	list(APPEND _dawn_deps
		third_party/vulkan-headers/src
		third_party/vulkan-utility-libraries/src
	)
endif()
message(STATUS "Fetching Dawn dependencies:")
execute_process(
	COMMAND "${Python3_EXECUTABLE}"
		"${CMAKE_CURRENT_LIST_DIR}/fetch_dawn_dependencies.py"
		--git "${GIT_EXECUTABLE}"
		--directory "${dawn_SOURCE_DIR}"
		--deps ${_dawn_deps}
	RESULT_VARIABLE _dawn_deps_result
)
if (NOT _dawn_deps_result EQUAL 0)
	message(FATAL_ERROR "Fetching Dawn dependencies failed (${_dawn_deps_result})")
endif()

if (EMSCRIPTEN)
	# Dawn skips these dependencies for Emscripten, but Tint's SPIR-V reader needs them.
	set(SPIRV_HEADERS_SKIP_EXAMPLES ON CACHE BOOL "" FORCE)
	set(SPIRV_HEADERS_SKIP_INSTALL ON CACHE BOOL "" FORCE)
	set(SPIRV_SKIP_TESTS ON CACHE BOOL "" FORCE)
	set(SPIRV_SKIP_EXECUTABLES ON CACHE BOOL "" FORCE)
	set(SKIP_SPIRV_TOOLS_INSTALL ON CACHE BOOL "" FORCE)
	set(SPIRV_WERROR OFF CACHE BOOL "" FORCE)
	add_subdirectory("${dawn_SOURCE_DIR}/third_party/spirv-headers/src" "${dawn_BINARY_DIR}/spirv-headers" EXCLUDE_FROM_ALL)
	add_subdirectory("${dawn_SOURCE_DIR}/third_party/spirv-tools/src" "${dawn_BINARY_DIR}/spirv-tools" EXCLUDE_FROM_ALL)
endif()

add_subdirectory(${dawn_SOURCE_DIR} ${dawn_BINARY_DIR} EXCLUDE_FROM_ALL)

# Dawn uses CMAKE_BUILD_TYPE to enable assertions, but multi-config generators
# select Debug at build time instead. Keep its Debug configuration consistent.
get_property(_dawn_multi_config GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if (_dawn_multi_config)
	target_compile_definitions(dawn_utils_config INTERFACE "$<$<CONFIG:Debug>:DAWN_ENABLE_ASSERTS>")
endif()

# Group Dawn's many targets in IDEs
set(_dawn_targets)
get_property(_dawn_dirs DIRECTORY "${dawn_SOURCE_DIR}" PROPERTY SUBDIRECTORIES)
list(APPEND _dawn_dirs "${dawn_SOURCE_DIR}")
while (_dawn_dirs)
	list(POP_FRONT _dawn_dirs _dir)
	get_property(_subdirs DIRECTORY "${_dir}" PROPERTY SUBDIRECTORIES)
	list(APPEND _dawn_dirs ${_subdirs})
	get_property(_targets DIRECTORY "${_dir}" PROPERTY BUILDSYSTEM_TARGETS)
	list(APPEND _dawn_targets ${_targets})
endwhile()
foreach (_target ${_dawn_targets})
	get_property(_aliased TARGET "${_target}" PROPERTY ALIASED_TARGET)
	if ("${_aliased}" STREQUAL "")
		set_property(TARGET "${_target}" PROPERTY FOLDER "Dawn")
	endif()
endforeach()
