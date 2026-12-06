// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Squish",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "SquishCore",
            path: "Sources/SquishCore"
        ),
        .executableTarget(
            name: "Squish",
            dependencies: ["SquishCore"],
            path: "Sources/Squish"
        ),
        .testTarget(
            name: "SquishCoreTests",
            dependencies: ["SquishCore"],
            path: "Tests/SquishCoreTests"
        ),
    ]
)
