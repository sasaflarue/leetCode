// swift-tools-version:5.9
// Final onsite coding labs. Open this folder in Xcode (File → Open → Package.swift) and press ⌘U.
import PackageDescription

let package = Package(
    name: "FinalOnsiteLabs",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "AdEventPipeline", targets: ["AdEventPipeline"]),
        .library(name: "AdsCoding", targets: ["AdsCoding"]),
        .library(name: "RetryWarmup", targets: ["RetryWarmup"]),
    ],
    targets: [
        .target(name: "AdEventPipeline"),
        .target(name: "AdsCoding"),
        .target(name: "RetryWarmup"),
        .testTarget(name: "AdEventPipelineTests", dependencies: ["AdEventPipeline"]),
        .testTarget(name: "AdsCodingTests", dependencies: ["AdsCoding"]),
        .testTarget(name: "RetryWarmupTests", dependencies: ["RetryWarmup"]),
    ]
)
