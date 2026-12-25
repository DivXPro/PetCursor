set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -O -wmo -module-cache-path .build/verify-modules Sources/PetCursor/GPU/{Style,Pose,Rig,Animation,Still,Renderer,Effects}.swift scripts/RigData/main.swift -o .build/rig-data
.build/rig-data
