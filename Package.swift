// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "PetCursor",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "PetCursor", targets: ["PetCursor"])],
    targets: [
        .target(name: "PetMotion"),
        .executableTarget(name: "PetCursor", dependencies: ["PetMotion"], resources: [.copy("Sprites")]),
        .testTarget(name: "PetMotionTests", dependencies: ["PetMotion"])
    ]
)

