// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SiriCRouteCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "SiriCRouteCore", targets: ["SiriCRouteCore"]),
    ],
    targets: [
        .target(name: "SiriCRouteCore"),
        .testTarget(
            name: "SiriCRouteCoreTests",
            dependencies: ["SiriCRouteCore"]),
    ]
)
