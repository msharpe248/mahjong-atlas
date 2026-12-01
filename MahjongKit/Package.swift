// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MahjongKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MahjongCore", targets: ["MahjongCore"]),
        .library(name: "MahjongUI", targets: ["MahjongUI"]),
    ],
    targets: [
        // Pure game logic: no UI, no platform frameworks beyond Foundation.
        .target(name: "MahjongCore"),
        // Shared SwiftUI interface used by both the iOS/iPadOS app and the macOS app.
        .target(name: "MahjongUI", dependencies: ["MahjongCore"], resources: [.process("Resources")]),
        // Developer tool (macOS): renders screens to PNG files for visual checks.
        .executableTarget(name: "Snapshots", dependencies: ["MahjongUI"]),
        .testTarget(name: "MahjongCoreTests", dependencies: ["MahjongCore"]),
        .testTarget(name: "MahjongUITests", dependencies: ["MahjongUI"]),
    ]
)
