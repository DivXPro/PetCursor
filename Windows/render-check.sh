set -eu
cd "$(dirname "$0")/.."
export ZIG_GLOBAL_CACHE_DIR="$PWD/.build/win/cache"
export ZIG_LOCAL_CACHE_DIR="$PWD/.build/win/local"
${ZIG:-.build/win/ziglang/zig} c++ -target x86_64-windows-gnu -std=c++17 -O2 -fno-exceptions -fno-rtti -I.build/win Windows/render-check.cpp -ld3d11 -ld3dcompiler_47 -lwinmm -lgdiplus -lgdi32 -luser32 -lshell32 -lole32 -ladvapi32 -lcomdlg32 -o .build/Windows/PetCursor/render-check.exe
