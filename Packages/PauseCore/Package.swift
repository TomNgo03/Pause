// swift-tools-version: 5.9
// Pure focus-model and scheduling logic for Pause. Foundation only, so it builds and tests on macOS and Linux.
import PackageDescription

let package = Package(
    name: "PauseCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "PauseCore", targets: ["PauseCore"])],
    targets: [
        .target(name: "PauseCore"),
        .testTarget(name: "PauseCoreTests", dependencies: ["PauseCore"])
    ]
)
