cmake_minimum_required(VERSION 3.20)
project(VobloxV2 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

add_executable(VobloxV2 WIN32 src/voblox_v2.cpp)
target_compile_definitions(VobloxV2 PRIVATE UNICODE _UNICODE NOMINMAX WIN32_LEAN_AND_MEAN)
target_compile_options(VobloxV2 PRIVATE /utf-8)
target_link_libraries(VobloxV2 PRIVATE ws2_32 comdlg32 shell32 comctl32 user32 gdi32 advapi32)
target_link_options(VobloxV2 PRIVATE "/MANIFESTUAC:level='requireAdministrator' uiAccess='false'")
