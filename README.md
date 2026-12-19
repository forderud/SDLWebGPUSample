Cross-platform [SDL](https://libsdl.org/) sample with [WebGPU](https://webgpu.org/) graphics.

Tested on both Windows and WebAssembly.

## SDL version requirement
The preoject require a recent version of SDL with https://github.com/libsdl-org/SDL/pull/16971 , https://github.com/libsdl-org/SDL/pull/16970 and https://github.com/libsdl-org/SDL/commit/cca130efe1988c8b6d7bf61609ff5b524566df4b merged.  

This means SDL >= 3.5.2.

## Building
* `build_desktop.bat`. Requires CMake, a C++ compiler, Git and Python 3. [Dawn](https://github.com/google/dawn) is downloaded and compiled from source on first configure (slow). The Dawn revision is pinned in `vendor/webgpu/dawn-git-tag.txt`.
* `build_wasm.bat`. Builds in an `emscripten/emsdk` Docker container using Emscripten's `emdawnwebgpu` port.

The build compiles `sample/shader.wgsl` to embedded SPIR-V using Tint. Browser
WebGPU only accepts WGSL, so the Emscripten build includes Tint to translate the
embedded SPIR-V back to WGSL at startup. This increases build time and download
size compared with embedding WGSL directly.

## Links
* [`webgpu.h`](https://github.com/webgpu-native/webgpu-headers/blob/main/webgpu.h), [`webgpu.hpp`](https://github.com/eliemichel/WebGPU-Cpp/blob/main/dawn/webgpu.hpp)
* Goodle Dawn [Tint Architecture](https://github.com/google/dawn/blob/main/docs/tint/arch.md) - enable usage of `SPIR-V` shader input instead of `WGSL` (if `TINT_BUILD_SPV_READER` is defined)
* W3C [WebGPU](https://www.w3.org/TR/webgpu/) specification draft (mentions `GPUCompilationInfo`)
