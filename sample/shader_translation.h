#pragma once

#include <cstddef>
#include <cstdint>
#include <string>

void InitializeShaderTranslation();
void ShutdownShaderTranslation();
bool SpirvToWgsl(const uint32_t *code, size_t wordCount, std::string &source, std::string &error);
