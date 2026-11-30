// swift-tools-version:5.9
import PackageDescription

// Platform-free logic (scoring, rep planning, choreography, later: clock-sync math and the
// landing detector). No UIKit/AVFoundation here so it can be unit-tested with `swift test`.
let package = Package(
    name: "SplitStepCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SplitStepCore", targets: ["SplitStepCore"]),
    ],
    targets: [
        .target(name: "SplitStepCore"),
        .testTarget(name: "SplitStepCoreTests", dependencies: ["SplitStepCore"]),
    ]
)
