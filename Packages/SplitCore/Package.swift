// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SplitCore",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SplitCore", targets: ["SplitCore"])
    ],
    targets: [
        .target(name: "SplitCore"),
        .testTarget(name: "SplitCoreTests", dependencies: ["SplitCore"])
    ]
)
