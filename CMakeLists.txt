cmake_minimum_required(VERSION 3.22)
project(hello)

# Set the output directory to ensure that dynamic libs. end up with executables
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/$<CONFIGURATION>")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/$<CONFIGURATION>")

# Lets SDL find the Dawn built by vendored/webgpu (see cmake/FindDawn.cmake)
list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
# SDL only enables WebGPU by default for Emscripten
set(SDL_WEBGPU ON CACHE BOOL "Enable experimental WebGPU support")

# Pull in WebGPU and SDL dependencies. WebGPU must come first so that SDL's
# native WebGPU surface support can link against Dawn.
add_subdirectory(vendored/webgpu)
add_subdirectory(vendored/SDL EXCLUDE_FROM_ALL)

if(EMSCRIPTEN)
  # Emit a ready-to-open .html page (the Emscripten toolchain defaults to .js)
  set(CMAKE_EXECUTABLE_SUFFIX ".html")
endif()

# Main executable project
add_subdirectory(sample)
