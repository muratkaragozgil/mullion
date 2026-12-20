// swift-tools-version: 6.0
//
// Mullion: keyboard window management for macOS, written from scratch.
// It depends on nothing but Apple's own frameworks: this file declares no package dependencies,
// and scripts/audit.sh fails the build if one ever appears.

import PackageDescription

let package = Package(
    name: "Mullion",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Mullion", targets: ["Mullion"]),
    ],
    targets: [
        // Everything that can be tested without a running app: actions, layouts, cycling, memory.
        .target(name: "MullionCore", path: "Sources/MullionCore"),
        // The app itself: Accessibility, shortcuts, menu bar item, settings.
        .executableTarget(name: "Mullion", dependencies: ["MullionCore"], path: "Sources/Mullion"),
        .testTarget(name: "MullionCoreTests", dependencies: ["MullionCore"], path: "Tests/MullionCoreTests"),
    ]
)
