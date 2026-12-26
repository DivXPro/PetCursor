set -eu
cd "$(dirname "$0")/.."
mkdir -p .build/Windows/PetCursor
python3 Windows/shapes.py
python3 Windows/sounds.py
{ echo 'R"HLSL('; cat Windows/pet.hlsl; echo ')HLSL"'; } > .build/win/shader.inc
export ZIG_GLOBAL_CACHE_DIR="$PWD/.build/win/cache"
export ZIG_LOCAL_CACHE_DIR="$PWD/.build/win/local"
${ZIG:-.build/win/ziglang/zig} c++ -target x86_64-windows-gnu -std=c++17 -O2 -fno-exceptions -fno-rtti -municode -Wl,--subsystem,windows -I.build/win Windows/main.cpp Artwork/Cat.res -ld3d11 -ld3dcompiler_47 -lwinmm -lgdiplus -lgdi32 -luser32 -lshell32 -lole32 -ladvapi32 -lcomdlg32 -o .build/Windows/PetCursor/PetCursor.exe
python3 Windows/package.py
