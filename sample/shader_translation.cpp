#include "shader_translation.h"

#include <tint/tint.h>
#include <vector>

void InitializeShaderTranslation()
{
    tint::Initialize();
}

void ShutdownShaderTranslation()
{
    tint::Shutdown();
}

bool SpirvToWgsl(const uint32_t *code, size_t wordCount, std::string &source, std::string &error)
{
    auto result = tint::SpirvToWgsl(std::vector<uint32_t>(code, code + wordCount));
    if (result != tint::Success) {
        error = result.Failure().reason;
        return false;
    }
    source = result.Move();
    return true;
}
