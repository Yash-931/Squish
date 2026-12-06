// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "MacEverything",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MacEverything",
            path: "Sources/MacEverything"
        )
    ]
)
