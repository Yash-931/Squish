// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "MacEverything",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "MacEverythingCore",
            path: "Sources/MacEverythingCore"
        ),
        .executableTarget(
            name: "MacEverything",
            dependencies: ["MacEverythingCore"],
            path: "Sources/MacEverything"
        ),
        .testTarget(
            name: "MacEverythingCoreTests",
            dependencies: ["MacEverythingCore"],
            path: "Tests/MacEverythingCoreTests"
        ),
    ]
)
