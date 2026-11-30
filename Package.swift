// swift-tools-version: 5.7
import PackageDescription

let package = Package(
    name: "Backdrop",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .library(
            name: "BackdropCore",
            targets: ["BackdropCore"]
        ),
        .executable(
            name: "Backdrop",
            targets: ["Backdrop"]
        )
    ],
    targets: [
        .target(
            name: "BackdropCore",
            dependencies: [],
            path: "Sources/BackdropCore"
        ),
        .executableTarget(
            name: "Backdrop",
            dependencies: ["BackdropCore"],
            path: "Sources/Backdrop"
        ),
        .testTarget(
            name: "BackdropTests",
            dependencies: ["BackdropCore"],
            path: "Sources/BackdropTests"
        )
    ]
)
