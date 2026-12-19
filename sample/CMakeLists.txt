# Main executable project
file(READ "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl" SHADER_SOURCE)
configure_file("${CMAKE_CURRENT_SOURCE_DIR}/shader.h.in" "${CMAKE_CURRENT_BINARY_DIR}/shader.h" @ONLY)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shader.wgsl")

add_executable(hello WIN32 hello.cpp)
target_include_directories(hello PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")

# Link to SDL3 & webgpu
target_link_libraries(hello PRIVATE SDL3::SDL3 webgpu)
