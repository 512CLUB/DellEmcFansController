// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DellEmcFansController",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "DellFansCore",
            targets: ["DellFansCore"]
        ),
        .executable(
            name: "DellEmcFansController",
            targets: ["DellEmcFansController"]
        )
    ],
    targets: [
        .target(
            name: "DellFansCore",
            path: "Sources/DellFansCore"
        ),
        .executableTarget(
            name: "DellEmcFansController",
            dependencies: ["DellFansCore"],
            path: "Sources/DellEmcFansController"
        ),
        .testTarget(
            name: "DellFansCoreTests",
            dependencies: ["DellFansCore"],
            path: "Tests/DellFansCoreTests"
        )
    ]
)
