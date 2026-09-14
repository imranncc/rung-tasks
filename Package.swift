// swift-tools-version: 6.0
// Lets the engine's tests run in a second without booting a simulator:
//     swift test
import PackageDescription
let package = Package(
    name: "RungCore",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "RungCore", path: "Shared"),
        .testTarget(name: "RungCoreTests", dependencies: ["RungCore"], path: "Tests")
    ]
)
