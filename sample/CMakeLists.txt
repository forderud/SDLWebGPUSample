# Main executable project
add_executable(hello WIN32 hello.cpp)

# Link to SDL3 & webgpu
target_link_libraries(hello PRIVATE SDL3::SDL3 webgpu)
