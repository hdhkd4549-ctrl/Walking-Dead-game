#!/usr/bin/env bash
# Builds rbxsim and luau-analyze (for linting) on Linux or macOS. Needs git, cmake 3.16+ and a C++17 compiler.
set -euo pipefail
cd "$(dirname "$0")"
if [ ! -f luau/CMakeLists.txt ]; then
    git clone --depth 1 --branch 0.751 https://github.com/luau-lang/luau.git luau
fi
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --target rbxsim Luau.Analyze.CLI -j "$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"
echo "built: build/rbxsim and build/luau/luau-analyze"
