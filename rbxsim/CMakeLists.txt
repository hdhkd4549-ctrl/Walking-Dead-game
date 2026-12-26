cmake_minimum_required(VERSION 3.16)
project(rbxsim LANGUAGES C CXX)

# Luau sources, cloned next to this file by build.sh:
#   git clone --depth 1 --branch 0.751 https://github.com/luau-lang/luau.git luau
set(LUAU_DIR "${CMAKE_CURRENT_SOURCE_DIR}/luau" CACHE PATH "Luau source tree (tag 0.751)")
if(NOT EXISTS "${LUAU_DIR}/CMakeLists.txt")
    message(FATAL_ERROR "Luau sources not found in ${LUAU_DIR}: git clone --depth 1 --branch 0.751 https://github.com/luau-lang/luau.git luau")
endif()
set(LUAU_BUILD_TESTS OFF CACHE BOOL "" FORCE)
add_subdirectory("${LUAU_DIR}" luau EXCLUDE_FROM_ALL)

add_executable(rbxsim host/rbxsim.cpp)
target_compile_features(rbxsim PRIVATE cxx_std_17)
target_link_libraries(rbxsim PRIVATE Luau.Compiler Luau.VM)
if(MSVC)
    # compiling the 14k-line hub and the simulator's nested metamethod calls need a deep C stack
    # (on Linux and macOS run.sh raises the stack limit instead)
    target_link_options(rbxsim PRIVATE /STACK:536870912)
endif()
