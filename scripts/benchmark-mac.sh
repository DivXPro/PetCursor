set -eu
cd "$(dirname "$0")/.."
build=.build/benchmark
swift build --scratch-path "$build" -c release
bin=$(swift build --scratch-path "$build" -c release --show-bin-path)
accessor=$(find "$build" -name resource_bundle_accessor.swift -print -quit)
swiftc -O -module-cache-path "$build/modules" -o "$bin/Benchmark" \
    Sources/PetCursor/PreviewAssets.swift Sources/PetCursor/GPU/*.swift \
    "$accessor" scripts/Benchmark/main.swift
"$bin/Benchmark"
