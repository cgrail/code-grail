// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "WorkspaceCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "WorkspaceCore", targets: ["WorkspaceCore"])
    ],
    targets: [
        .target(name: "WorkspaceCore"),
        .testTarget(name: "WorkspaceCoreTests", dependencies: ["WorkspaceCore"])
    ]
)
