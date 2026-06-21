# Build the version.dll redirect proxy (64-bit; Rec Room is a 64-bit client).
#
#   cmake -B build -A x64
#   cmake --build build --config Release
#
# Output: build/Release/version.dll
#
# Or, with the MSVC "x64 Native Tools" command prompt, skip CMake entirely:
#   cl /LD /O2 /EHsc src/dllmain.cpp src/hooks.cpp /Fe:version.dll ^
#      /link /DEF:version.def ws2_32.lib

cmake_minimum_required(VERSION 3.15)
project(coldcathode_redirect CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

add_library(version SHARED
    src/dllmain.cpp
    src/hooks.cpp
    version.def
)

# Name the output exactly "version.dll" and link the def file for forwarders.
set_target_properties(version PROPERTIES OUTPUT_NAME "version" PREFIX "")
target_link_libraries(version PRIVATE ws2_32)
if (MSVC)
    target_link_options(version PRIVATE "/DEF:${CMAKE_CURRENT_SOURCE_DIR}/version.def")
endif()
