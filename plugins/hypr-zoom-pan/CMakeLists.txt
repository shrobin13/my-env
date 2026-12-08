cmake_minimum_required(VERSION 3.20)
project(hypr-zoom-pan LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(PkgConfig REQUIRED)
pkg_check_modules(HYPRLAND REQUIRED hyprland)

add_library(hypr-zoom-pan SHARED
    src/main.cpp
)

target_include_directories(hypr-zoom-pan PRIVATE
    ${HYPRLAND_INCLUDE_DIRS}
)

target_compile_options(hypr-zoom-pan PRIVATE
    ${HYPRLAND_CFLAGS_OTHER}
    -O2
    -Wall
    -Wextra
    -Wno-unused-parameter
    -fno-gnu-unique
)

set_target_properties(hypr-zoom-pan PROPERTIES
    PREFIX ""
    OUTPUT_NAME "hypr-zoom-pan"
)

# Extract running/installed Hyprland commit & ABI metadata at build time
execute_process(
    COMMAND bash -c "grep -E '^#define GIT_COMMIT_HASH' /usr/include/hyprland/src/version.h | awk -F'\"' '{print \$2}'"
    OUTPUT_VARIABLE HYPR_HEADER_COMMIT
    OUTPUT_STRIP_TRAILING_WHITESPACE
)

file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/commit_hash.txt" "${HYPR_HEADER_COMMIT}\n")

install(TARGETS hypr-zoom-pan
    LIBRARY DESTINATION "$ENV{HOME}/.local/lib/hypr-zoom-pan"
)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/commit_hash.txt"
    DESTINATION "$ENV{HOME}/.local/lib/hypr-zoom-pan"
)
