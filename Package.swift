// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DockSitter",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "DockSitterCore"),
        .executableTarget(name: "DockSitter", dependencies: ["DockSitterCore"]),
        .testTarget(name: "DockSitterCoreTests", dependencies: ["DockSitterCore"]),
    ]
)
