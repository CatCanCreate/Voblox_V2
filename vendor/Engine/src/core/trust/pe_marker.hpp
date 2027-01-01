#pragma once

namespace PeMarker
{
// Keeps the .voblox PE section referenced so the linker retains the embedded
// build marker string in the final Module.dll.
void Touch();

const char* MarkerData();
} // namespace PeMarker
