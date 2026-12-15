@echo off

:: clean up any previous builds
rmdir build /s /q

mkdir build

:: Input sources must be found in "." subfolder
:: Output binaries will be written to "build" subfolder

:: Valid choices are "Debug", "RelWithDebInfo", "Release" (also default)
set BUILD_TYPE=%1
:: Official Emscripten SDK image. SDL3 links WebGPU through the "emdawnwebgpu"
:: port, which requires Emscripten 4.0.10 or newer.
set DOCKER_IMAGE=emscripten/emsdk:4.0.16
set MOUNT_SOURCE=-v %cd%:/project/source
set MOUNT_BUILD=-v %cd%\build:/project/build

:: The emdawnwebgpu port is downloaded from GitHub during the build. Behind a
:: TLS-inspecting proxy, set WASM_CA_BUNDLE to a PEM file with the proxy's CA
:: certificate(s) so that downloads inside the container are trusted.
set MOUNT_CA=
if defined WASM_CA_BUNDLE set MOUNT_CA=-v "%WASM_CA_BUNDLE%:/tmp/extra-ca.pem:ro"

if "%BUILD_TYPE%"=="" (
  :: Default build settings
  set BUILD_TYPE=Release
  :: Don't expose sources through webserver
  set SERVE_SOURCE=
) else (
  :: Custom build settings (keep sources available for source maps)
  set SERVE_SOURCE=%MOUNT_SOURCE%
)

set TRUST_CA=if [ -f /tmp/extra-ca.pem ]; then cat /etc/ssl/certs/ca-certificates.crt /tmp/extra-ca.pem ^> /tmp/ca-bundle.pem; export SSL_CERT_FILE=/tmp/ca-bundle.pem; fi
set CONFIGURE=emcmake cmake -DCMAKE_BUILD_TYPE=%BUILD_TYPE% /project/source
set BUILD=cmake --build . --parallel

docker run --rm %MOUNT_SOURCE% %MOUNT_BUILD% %MOUNT_CA% -w /project/build %DOCKER_IMAGE% /bin/bash -c "%TRUST_CA% && %CONFIGURE% && %BUILD%" || exit /b 1

echo Opening web browser and starting web server...
start http://localhost:8080/build/%BUILD_TYPE%/hello.html

:: Serve the webpage from the same docker container,
:: so that file paths match build-time paths.
docker run --rm -p 8080:8080 ^
    -v %cd%\WebServer.py:/project/WebServer.py ^
    %SERVE_SOURCE% %MOUNT_BUILD% ^
    -w /project %DOCKER_IMAGE% ^
    python3 WebServer.py 8080
