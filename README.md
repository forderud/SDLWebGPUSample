Cross-platform [SDL](https://libsdl.org/) sample with [WebGPU](https://webgpu.org/) graphics.

Tested on both Windows and WebAssembly.

## SDL version requirement
The preoject require a recent version of SDL with https://github.com/libsdl-org/SDL/pull/16971 , https://github.com/libsdl-org/SDL/pull/16970 and https://github.com/libsdl-org/SDL/commit/cca130efe1988c8b6d7bf61609ff5b524566df4b merged. This means SDL > 3.4.22.

## Building

* **Desktop**: `build_desktop.bat`. Requires CMake, a C++ compiler, Git and Python 3. [Dawn](https://dawn.googlesource.com/dawn) is downloaded and compiled from source on first configure (slow). The Dawn revision is pinned in `vendored/webgpu/dawn-git-tag.txt`.
* **WebAssembly**: `build_wasm.bat`. Builds in an `emscripten/emsdk` Docker container using Emscripten's `emdawnwebgpu` port, which is the same Dawn revision as the desktop build.

`patches/SDL-webgpu-windows.patch` contains fixes for SDL's experimental native WebGPU support that are applied automatically when configuring on Windows.
