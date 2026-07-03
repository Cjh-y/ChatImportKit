// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ChatImportKit",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(
            name: "ChatImportKit",
            targets: ["ChatImportKit"]
        ),
    ],
    targets: [
        .target(
            name: "ChatImportKit",
            path: "Sources"
        ),
        .testTarget(
            name: "ChatImportKitTests",
            dependencies: ["ChatImportKit"],
            path: "Tests"
        ),
    ]
)
