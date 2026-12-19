// swift-tools-version:5.10
import PackageDescription

// libghostty, the terminal of Ghostty. Run scripts/build-ghostty.sh to build GhosttyKit.xcframework.
let package = Package(
    name: "GhosttyKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GhosttyKit", targets: ["GhosttyKit", "GhosttyLinks"])
    ],
    targets: [
        .binaryTarget(name: "GhosttyKit", path: "GhosttyKit.xcframework"),
        // The static library does not name the system libraries that it needs.
        .target(name: "GhosttyLinks", dependencies: ["GhosttyKit"], linkerSettings: [
            .linkedFramework("AppKit"),
            .linkedFramework("Carbon"),
            .linkedFramework("CoreGraphics"),
            .linkedFramework("CoreText"),
            .linkedFramework("CoreVideo"),
            .linkedFramework("IOSurface"),
            .linkedFramework("Metal"),
            .linkedFramework("QuartzCore"),
            .linkedFramework("UniformTypeIdentifiers"),
            .linkedLibrary("c++")
        ])
    ]
)
