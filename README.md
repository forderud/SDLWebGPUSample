Cross-platform [SDL](https://libsdl.org/) sample with [WebGPU](https://webgpu.org/) graphics.

Tested on both Windows and WebAssembly.

## Building

* **Desktop**: `build_desktop.bat`. Requires CMake, a C++ compiler, Git and Python 3. [Dawn](https://dawn.googlesource.com/dawn) is downloaded and compiled from source on first configure (slow). The Dawn revision is pinned in `vendored/webgpu/dawn-git-tag.txt`.
* **WebAssembly**: `build_wasm.bat`. Builds in an `emscripten/emsdk` Docker container using Emscripten's `emdawnwebgpu` port, which is the same Dawn revision as the desktop build.

`patches/SDL-webgpu-windows.patch` contains fixes for SDL's experimental native WebGPU support that are applied automatically when configuring on Windows.
