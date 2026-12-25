set -eu
source_dir="$(cd "${1:?Provide a local brocketdesign/cat-cursor checkout}/Sources" && pwd)"
cd "$(dirname "$0")/.."
out="${PET_FRAMES:-.build/export}"
mkdir -p "$out" .build/ExportPets
sed -n '/^func overlayWindow(/,/^}/p' "$source_dir/Overlay.swift" > .build/ExportPets/Overlay.swift
sed -i '' '1i\
import AppKit
' .build/ExportPets/Overlay.swift
swiftc -O -wmo -o .build/ExportPets/render "$source_dir"/{Style,Pose,Rig,Renderer,Effects,Still,Follower,Powers}.swift \
    .build/ExportPets/Overlay.swift scripts/ExportPets/main.swift
.build/ExportPets/render "$out"
