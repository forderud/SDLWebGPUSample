# Tint must run on the build host, not the Emscripten target.
if(EMSCRIPTEN)
	include(ExternalProject)
	set(HOST_TINT_DIR "${CMAKE_CURRENT_BINARY_DIR}/host-tint")
	if(CMAKE_HOST_WIN32)
		set(HOST_TINT_SUFFIX ".exe")
	else()
		set(HOST_TINT_SUFFIX "")
	endif()
	get_property(IS_MULTI_CONFIG GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
	if(IS_MULTI_CONFIG)
		set(HOST_TINT "${HOST_TINT_DIR}/Release/tint${HOST_TINT_SUFFIX}")
	else()
		set(HOST_TINT "${HOST_TINT_DIR}/tint${HOST_TINT_SUFFIX}")
	endif()
	ExternalProject_Add(host_tint
		SOURCE_DIR "${HELLO_DAWN_SOURCE_DIR}"
		BINARY_DIR "${HOST_TINT_DIR}"
		DOWNLOAD_COMMAND ""
		UPDATE_COMMAND ""
		CMAKE_ARGS
			-DCMAKE_BUILD_TYPE=Release
			-DDAWN_FETCH_DEPENDENCIES=OFF
			-DDAWN_BUILD_MONOLITHIC_LIBRARY=OFF
			-DDAWN_BUILD_SAMPLES=OFF
			-DDAWN_BUILD_TESTS=OFF
			-DDAWN_BUILD_PROTOBUF=OFF
			-DDAWN_USE_GLFW=OFF
			-DDAWN_ENABLE_D3D11=OFF
			-DDAWN_ENABLE_D3D12=OFF
			-DDAWN_ENABLE_METAL=OFF
			-DDAWN_ENABLE_VULKAN=OFF
			-DDAWN_ENABLE_NULL=OFF
			-DDAWN_ENABLE_DESKTOP_GL=OFF
			-DDAWN_ENABLE_OPENGLES=OFF
			-DTINT_BUILD_TESTS=OFF
			-DTINT_BUILD_CMD_TOOLS=ON
			-DTINT_BUILD_IR_BINARY=OFF
			-DTINT_BUILD_SPV_READER=OFF
			-DTINT_BUILD_SPV_WRITER=ON
			-DTINT_BUILD_WGSL_READER=ON
			-DTINT_BUILD_GLSL_WRITER=OFF
			-DTINT_BUILD_GLSL_VALIDATOR=OFF
			-DTINT_BUILD_HLSL_WRITER=OFF
			-DTINT_BUILD_MSL_WRITER=OFF
		BUILD_COMMAND "${CMAKE_COMMAND}" --build <BINARY_DIR> --target tint_cmd_tint_cmd --config Release
		BUILD_BYPRODUCTS "${HOST_TINT}"
		INSTALL_COMMAND ""
	)
	set(TINT_COMMAND "${HOST_TINT}")
	set(TINT_DEPENDENCY host_tint "${HOST_TINT}")
else()
	set(TINT_COMMAND tint)
	set(TINT_DEPENDENCY tint)
endif()

set(VERTEX_SPIRV "${CMAKE_CURRENT_BINARY_DIR}/vertex.spv")
set(FRAGMENT_SPIRV "${CMAKE_CURRENT_BINARY_DIR}/fragment.spv")
set(SHADER_HEADER "${CMAKE_CURRENT_BINARY_DIR}/shader_spirv.h")

add_custom_command(
	OUTPUT "${VERTEX_SPIRV}"
	COMMAND ${TINT_COMMAND} -f spirv --ep vs_main -o "${VERTEX_SPIRV}" "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl"
	DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl" ${TINT_DEPENDENCY}
	VERBATIM
)
add_custom_command(
	OUTPUT "${FRAGMENT_SPIRV}"
	COMMAND ${TINT_COMMAND} -f spirv --ep fs_main -o "${FRAGMENT_SPIRV}" "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl"
	DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl" ${TINT_DEPENDENCY}
	VERBATIM
)
add_custom_command(
	OUTPUT "${SHADER_HEADER}"
	COMMAND "${CMAKE_COMMAND}"
		"-DVERTEX_INPUT=${VERTEX_SPIRV}"
		"-DFRAGMENT_INPUT=${FRAGMENT_SPIRV}"
		"-DOUTPUT=${SHADER_HEADER}"
		-P "${CMAKE_CURRENT_SOURCE_DIR}/embed_spirv.cmake"
	DEPENDS "${VERTEX_SPIRV}" "${FRAGMENT_SPIRV}" "${CMAKE_CURRENT_SOURCE_DIR}/embed_spirv.cmake"
	VERBATIM
)

add_executable(hello WIN32 hello.cpp)
target_include_directories(hello PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")
target_sources(hello PRIVATE "${SHADER_HEADER}")
if(EMSCRIPTEN)
	# Keep Dawn's headers out of hello so the Emscripten WebGPU port takes precedence.
	add_library(shader_translation STATIC shader_translation.cpp)
	target_compile_features(shader_translation PRIVATE cxx_std_20)
	target_link_libraries(shader_translation PRIVATE tint_api dawn_utils_config)
	target_link_libraries(hello PRIVATE shader_translation)
	target_link_options(hello PRIVATE "-sALLOW_MEMORY_GROWTH=1")
endif()

# Link to SDL3 & webgpu
target_link_libraries(hello PRIVATE SDL3::SDL3 webgpu)
