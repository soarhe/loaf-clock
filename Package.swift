// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LoafClock",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "LoafClockCore", targets: ["LoafClockCore"]),
        .library(name: "LoafClockLiveActivity", targets: ["LoafClockLiveActivity"]),
        .library(name: "LoafClockUI", targets: ["LoafClockUI"]),
    ],
    targets: [
        .target(
            name: "LoafClockCore",
            path: "Sources/LoafClockCore"
        ),
        .target(
            name: "LoafClockLiveActivity",
            path: "Sources/LoafClockLiveActivity"
        ),
        .target(
            name: "LoafClockUI",
            dependencies: ["LoafClockCore", "LoafClockLiveActivity"],
            path: "Sources/LoafClockApp"
        ),
        .testTarget(
            name: "LoafClockCoreTests",
            dependencies: ["LoafClockCore"],
            path: "Tests/LoafClockCoreTests"
        ),
        .testTarget(
            name: "LoafClockAppTests",
            dependencies: ["LoafClockCore", "LoafClockUI"],
            path: "Tests/LoafClockAppTests"
        ),
    ]
)
