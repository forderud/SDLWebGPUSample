# Find-module shim so that SDL's `find_package(Dawn)` resolves to the Dawn
# that vendored/webgpu builds from source in this tree.
#
# SDL only enables its native WebGPU surface support (SDL_WGPU_CreateSurface)
# when Dawn_FOUND is set and the dawn::webgpu_dawn target exists.

if (TARGET dawn::webgpu_dawn)
	set(Dawn_FOUND TRUE)
else()
	set(Dawn_FOUND FALSE)
	if (Dawn_FIND_REQUIRED)
		message(FATAL_ERROR "Dawn target not available; add_subdirectory(vendored/webgpu) must come first")
	endif()
endif()
