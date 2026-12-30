// swift-tools-version: 5.9
import PackageDescription

// The app compiles these same files directly. This package tests them without iOS.
let package = Package(
    name: "SkiCore",
    platforms: [.macOS(.v13), .iOS(.v17)],
    targets: [
        .target(name: "SkiCore", path: "Core"),
        .testTarget(name: "SkiCoreTests", dependencies: ["SkiCore"], path: "Tests")
    ]
)
