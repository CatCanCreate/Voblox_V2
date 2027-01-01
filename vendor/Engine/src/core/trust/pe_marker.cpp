#include "core/trust/pe_marker.hpp"

#include "core/build_watermark.generated.hpp"

#pragma section(".voblox", read)
extern "C" __declspec(allocate(".voblox")) const char kVobloxSectionMarker[] =
    "VOBLOX|brand=" VOBLOX_BRAND_ID_STR "|build=" VOBLOX_BUILD_ID_STR "|commit=" VOBLOX_COMMIT_STR
    "|src=" VOBLOX_SOURCE_HASH_STR;

namespace PeMarker
{
void Touch()
{
    volatile char sink = kVobloxSectionMarker[0];
    (void)sink;
}

const char* MarkerData()
{
    return kVobloxSectionMarker;
}
} // namespace PeMarker
