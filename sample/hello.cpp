#define SDL_MAIN_USE_CALLBACKS 1  /* use the callbacks instead of main() */
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#include <SDL3/SDL_wgpu.h>
#include <webgpu/webgpu.h>

#include "shader_spirv.h"
#ifdef __EMSCRIPTEN__
#include <tint/tint.h>
#include <vector>
#endif

/* Minimal rotating triangle drawn with the WebGPU C API.
 * SDL provides the window, the event loop and the WGPUSurface; everything else
 * is plain webgpu.h, so the same code runs natively (Dawn) and in the browser. */

struct Uniforms {
    float angle;
    float aspect;
    float padding[2];
};

struct AppState {
    SDL_Window *window = nullptr;
    WGPUInstance instance = nullptr;
    WGPUSurface surface = nullptr;
    WGPUAdapter adapter = nullptr;
    WGPUDevice device = nullptr;
    WGPUQueue queue = nullptr;
    WGPUTextureFormat format = WGPUTextureFormat_Undefined;
    WGPURenderPipeline pipeline = nullptr;
    WGPUBuffer uniformBuffer = nullptr;
    WGPUBindGroup bindGroup = nullptr;
    int width = 0;
    int height = 0;
    bool ready = false;
    bool failed = false;
};

static WGPUStringView StringView(const char *str)
{
    return WGPUStringView{ str, WGPU_STRLEN };
}

static void ConfigureSurface(AppState *app)
{
    SDL_GetWindowSizeInPixels(app->window, &app->width, &app->height);
    if (app->width == 0 || app->height == 0) {
        return;
    }
    WGPUSurfaceConfiguration config = WGPU_SURFACE_CONFIGURATION_INIT;
    config.device = app->device;
    config.format = app->format;
    config.usage = WGPUTextureUsage_RenderAttachment;
    config.width = (uint32_t)app->width;
    config.height = (uint32_t)app->height;
    config.presentMode = WGPUPresentMode_Fifo;
    config.alphaMode = WGPUCompositeAlphaMode_Auto;
    wgpuSurfaceConfigure(app->surface, &config);
}

static WGPUShaderModule CreateShaderModule(WGPUDevice device, const uint32_t *code, size_t wordCount)
{
#ifndef __EMSCRIPTEN__
    WGPUShaderSourceSPIRV spirv = WGPU_SHADER_SOURCE_SPIRV_INIT;
    spirv.codeSize = (uint32_t)wordCount;
    spirv.code = code;
    WGPUShaderModuleDescriptor desc = WGPU_SHADER_MODULE_DESCRIPTOR_INIT;
    desc.nextInChain = &spirv.chain;
#else
    auto result = tint::SpirvToWgsl(std::vector<uint32_t>(code, code + wordCount));
    if (result != tint::Success) {
        SDL_Log("Couldn't translate SPIR-V to WGSL: %s", result.Failure().reason.c_str());
        return nullptr;
    }
    WGPUShaderSourceWGSL wgsl = WGPU_SHADER_SOURCE_WGSL_INIT;
    wgsl.code = StringView(result->c_str());
    WGPUShaderModuleDescriptor desc = WGPU_SHADER_MODULE_DESCRIPTOR_INIT;
    desc.nextInChain = &wgsl.chain;
#endif
    return wgpuDeviceCreateShaderModule(device, &desc);
}

static bool CreatePipeline(AppState *app)
{
#ifdef __EMSCRIPTEN__
    tint::Initialize();
#endif
    WGPUShaderModule vertexShader = CreateShaderModule(app->device, kVertexSpirv, sizeof(kVertexSpirv) / sizeof(kVertexSpirv[0]));
    WGPUShaderModule fragmentShader = CreateShaderModule(app->device, kFragmentSpirv, sizeof(kFragmentSpirv) / sizeof(kFragmentSpirv[0]));
#ifdef __EMSCRIPTEN__
    tint::Shutdown();
#endif
    if (!vertexShader || !fragmentShader) {
        if (vertexShader) wgpuShaderModuleRelease(vertexShader);
        if (fragmentShader) wgpuShaderModuleRelease(fragmentShader);
        return false;
    }

    WGPUColorTargetState colorTarget = WGPU_COLOR_TARGET_STATE_INIT;
    colorTarget.format = app->format;

    WGPUFragmentState fragment = WGPU_FRAGMENT_STATE_INIT;
    fragment.module = fragmentShader;
    fragment.entryPoint = StringView("fs_main");
    fragment.targetCount = 1;
    fragment.targets = &colorTarget;

    WGPURenderPipelineDescriptor pipelineDesc = WGPU_RENDER_PIPELINE_DESCRIPTOR_INIT;
    pipelineDesc.vertex.module = vertexShader;
    pipelineDesc.vertex.entryPoint = StringView("vs_main");
    pipelineDesc.fragment = &fragment;
    app->pipeline = wgpuDeviceCreateRenderPipeline(app->device, &pipelineDesc);
    wgpuShaderModuleRelease(vertexShader);
    wgpuShaderModuleRelease(fragmentShader);

    WGPUBufferDescriptor bufferDesc = WGPU_BUFFER_DESCRIPTOR_INIT;
    bufferDesc.usage = WGPUBufferUsage_Uniform | WGPUBufferUsage_CopyDst;
    bufferDesc.size = sizeof(Uniforms);
    app->uniformBuffer = wgpuDeviceCreateBuffer(app->device, &bufferDesc);

    WGPUBindGroupEntry entry = WGPU_BIND_GROUP_ENTRY_INIT;
    entry.binding = 0;
    entry.buffer = app->uniformBuffer;
    entry.size = sizeof(Uniforms);
    WGPUBindGroupDescriptor bindGroupDesc = WGPU_BIND_GROUP_DESCRIPTOR_INIT;
    bindGroupDesc.layout = wgpuRenderPipelineGetBindGroupLayout(app->pipeline, 0);
    bindGroupDesc.entryCount = 1;
    bindGroupDesc.entries = &entry;
    app->bindGroup = wgpuDeviceCreateBindGroup(app->device, &bindGroupDesc);
    wgpuBindGroupLayoutRelease(bindGroupDesc.layout);
    return true;
}

static void OnUncapturedError(WGPUDevice const *, WGPUErrorType type, WGPUStringView message, void *, void *)
{
    SDL_Log("WebGPU error (%d): %.*s", (int)type, (int)message.length, message.data);
}

static void OnDeviceLost(WGPUDevice const *, WGPUDeviceLostReason reason, WGPUStringView message, void *userdata, void *)
{
    AppState *app = (AppState *)userdata;
    if (reason != WGPUDeviceLostReason_Destroyed && reason != WGPUDeviceLostReason_CallbackCancelled) {
        SDL_Log("WebGPU device lost (%d): %.*s", (int)reason, (int)message.length, message.data);
        app->failed = true;
    }
}

static void OnDeviceReady(WGPURequestDeviceStatus status, WGPUDevice device, WGPUStringView message, void *userdata, void *)
{
    AppState *app = (AppState *)userdata;
    if (status != WGPURequestDeviceStatus_Success) {
        SDL_Log("Couldn't get WebGPU device: %.*s", (int)message.length, message.data);
        app->failed = true;
        return;
    }
    app->device = device;
    app->queue = wgpuDeviceGetQueue(device);

    WGPUSurfaceCapabilities caps = WGPU_SURFACE_CAPABILITIES_INIT;
    wgpuSurfaceGetCapabilities(app->surface, app->adapter, &caps);
    app->format = caps.formats[0];
    wgpuSurfaceCapabilitiesFreeMembers(caps);

    ConfigureSurface(app);
    if (!CreatePipeline(app)) {
        app->failed = true;
        return;
    }
    app->ready = true;
}

static void OnAdapterReady(WGPURequestAdapterStatus status, WGPUAdapter adapter, WGPUStringView message, void *userdata, void *)
{
    AppState *app = (AppState *)userdata;
    if (status != WGPURequestAdapterStatus_Success) {
        SDL_Log("Couldn't get WebGPU adapter: %.*s", (int)message.length, message.data);
        app->failed = true;
        return;
    }
    app->adapter = adapter;

    WGPUDeviceDescriptor deviceDesc = WGPU_DEVICE_DESCRIPTOR_INIT;
    deviceDesc.uncapturedErrorCallbackInfo.callback = OnUncapturedError;
    deviceDesc.deviceLostCallbackInfo.mode = WGPUCallbackMode_AllowProcessEvents;
    deviceDesc.deviceLostCallbackInfo.callback = OnDeviceLost;
    deviceDesc.deviceLostCallbackInfo.userdata1 = app;

    WGPURequestDeviceCallbackInfo callback = WGPU_REQUEST_DEVICE_CALLBACK_INFO_INIT;
    callback.mode = WGPUCallbackMode_AllowProcessEvents;
    callback.callback = OnDeviceReady;
    callback.userdata1 = app;
    wgpuAdapterRequestDevice(adapter, &deviceDesc, callback);
}

/* This function runs once at startup. */
SDL_AppResult SDL_AppInit(void **appstate, int argc, char *argv[])
{
    SDL_SetAppMetadata("Example WebGPU Triangle", "1.0", "com.example.webgpu-triangle");

    if (!SDL_Init(SDL_INIT_VIDEO)) {
        SDL_Log("Couldn't initialize SDL: %s", SDL_GetError());
        return SDL_APP_FAILURE;
    }

    AppState *app = new AppState();
    *appstate = app;

    app->window = SDL_CreateWindow("examples/webgpu/triangle", 640, 480, SDL_WINDOW_RESIZABLE);
    if (!app->window) {
        SDL_Log("Couldn't create window: %s", SDL_GetError());
        return SDL_APP_FAILURE;
    }

#ifndef __EMSCRIPTEN__
    WGPUInstanceFeatureName instanceFeatures[] = {
        WGPUInstanceFeatureName_ShaderSourceSPIRV,
    };
    WGPUInstanceDescriptor instanceDescriptor = WGPU_INSTANCE_DESCRIPTOR_INIT;
    instanceDescriptor.requiredFeatureCount = 1;
    instanceDescriptor.requiredFeatures = instanceFeatures;
    app->instance = wgpuCreateInstance(&instanceDescriptor);
#else
    app->instance = wgpuCreateInstance(nullptr);
#endif
    if (!app->instance) {
        SDL_Log("Couldn't create WebGPU instance");
        return SDL_APP_FAILURE;
    }

    if (!SDL_WGPU_CreateSurface(app->window, app->instance, &app->surface)) {
        SDL_Log("Couldn't create WebGPU surface: %s", SDL_GetError());
        return SDL_APP_FAILURE;
    }

    /* Adapter and device acquisition is asynchronous. The callbacks fire from
     * wgpuInstanceProcessEvents() in SDL_AppIterate(), which keeps this code
     * identical for native builds and the browser. */
    WGPURequestAdapterOptions options = WGPU_REQUEST_ADAPTER_OPTIONS_INIT;
    options.compatibleSurface = app->surface;
    WGPURequestAdapterCallbackInfo callback = WGPU_REQUEST_ADAPTER_CALLBACK_INFO_INIT;
    callback.mode = WGPUCallbackMode_AllowProcessEvents;
    callback.callback = OnAdapterReady;
    callback.userdata1 = app;
    wgpuInstanceRequestAdapter(app->instance, &options, callback);

    return SDL_APP_CONTINUE;  /* carry on with the program! */
}

/* This function runs when a new event (mouse input, keypresses, etc) occurs. */
SDL_AppResult SDL_AppEvent(void *appstate, SDL_Event *event)
{
    AppState *app = (AppState *)appstate;
    if (event->type == SDL_EVENT_QUIT) {
        return SDL_APP_SUCCESS;  /* end the program, reporting success to the OS. */
    }
    if (event->type == SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED && app->ready) {
        ConfigureSurface(app);
    }
    return SDL_APP_CONTINUE;  /* carry on with the program! */
}

/* This function runs once per frame, and is the heart of the program. */
SDL_AppResult SDL_AppIterate(void *appstate)
{
    AppState *app = (AppState *)appstate;

    wgpuInstanceProcessEvents(app->instance);
    if (app->failed) {
        return SDL_APP_FAILURE;
    }
    if (!app->ready || app->width == 0 || app->height == 0) {
        return SDL_APP_CONTINUE;  /* still waiting for the device, or minimized. */
    }

    Uniforms uniforms = {};
    uniforms.angle = (float)(SDL_GetTicks() / 1000.0);  /* one radian per second. */
    uniforms.aspect = (float)app->width / (float)app->height;
    wgpuQueueWriteBuffer(app->queue, app->uniformBuffer, 0, &uniforms, sizeof(uniforms));

    WGPUSurfaceTexture surfaceTexture = WGPU_SURFACE_TEXTURE_INIT;
    wgpuSurfaceGetCurrentTexture(app->surface, &surfaceTexture);
    if (surfaceTexture.status != WGPUSurfaceGetCurrentTextureStatus_SuccessOptimal &&
        surfaceTexture.status != WGPUSurfaceGetCurrentTextureStatus_SuccessSuboptimal) {
        if (surfaceTexture.texture) {
            wgpuTextureRelease(surfaceTexture.texture);
        }
        ConfigureSurface(app);  /* e.g. the surface was outdated; retry next frame. */
        return SDL_APP_CONTINUE;
    }
    WGPUTextureView view = wgpuTextureCreateView(surfaceTexture.texture, nullptr);

    WGPURenderPassColorAttachment colorAttachment = WGPU_RENDER_PASS_COLOR_ATTACHMENT_INIT;
    colorAttachment.view = view;
    colorAttachment.loadOp = WGPULoadOp_Clear;
    colorAttachment.storeOp = WGPUStoreOp_Store;
    colorAttachment.clearValue = WGPUColor{ 0.1, 0.1, 0.15, 1.0 };
    WGPURenderPassDescriptor passDesc = WGPU_RENDER_PASS_DESCRIPTOR_INIT;
    passDesc.colorAttachmentCount = 1;
    passDesc.colorAttachments = &colorAttachment;

    WGPUCommandEncoder encoder = wgpuDeviceCreateCommandEncoder(app->device, nullptr);
    WGPURenderPassEncoder pass = wgpuCommandEncoderBeginRenderPass(encoder, &passDesc);
    wgpuRenderPassEncoderSetPipeline(pass, app->pipeline);
    wgpuRenderPassEncoderSetBindGroup(pass, 0, app->bindGroup, 0, nullptr);
    wgpuRenderPassEncoderDraw(pass, 3, 1, 0, 0);
    wgpuRenderPassEncoderEnd(pass);
    wgpuRenderPassEncoderRelease(pass);

    WGPUCommandBuffer commands = wgpuCommandEncoderFinish(encoder, nullptr);
    wgpuQueueSubmit(app->queue, 1, &commands);
    wgpuCommandBufferRelease(commands);
    wgpuCommandEncoderRelease(encoder);
    wgpuTextureViewRelease(view);
    wgpuTextureRelease(surfaceTexture.texture);

#ifndef __EMSCRIPTEN__
    wgpuSurfacePresent(app->surface);  /* the browser presents automatically */
#endif

    return SDL_APP_CONTINUE;  /* carry on with the program! */
}

/* This function runs once at shutdown. */
void SDL_AppQuit(void *appstate, SDL_AppResult result)
{
    AppState *app = (AppState *)appstate;
    if (!app) {
        return;
    }
    if (app->bindGroup) wgpuBindGroupRelease(app->bindGroup);
    if (app->uniformBuffer) wgpuBufferRelease(app->uniformBuffer);
    if (app->pipeline) wgpuRenderPipelineRelease(app->pipeline);
    if (app->surface && app->device) wgpuSurfaceUnconfigure(app->surface);
    if (app->queue) wgpuQueueRelease(app->queue);
    if (app->device) wgpuDeviceRelease(app->device);
    if (app->adapter) wgpuAdapterRelease(app->adapter);
    if (app->surface) SDL_WGPU_DestroySurface(app->surface);
    if (app->instance) wgpuInstanceRelease(app->instance);
    if (app->window) SDL_DestroyWindow(app->window);
    delete app;
}
