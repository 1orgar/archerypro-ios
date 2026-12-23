// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ArcheryCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
        .watchOS(.v10)
    ],
    products: [
        .library(
            name: "ArcheryCore",
            targets: ["ArcheryCore"]
        ),
    ],
    targets: [
        .target(
            name: "ArcheryCore",
            dependencies: [],
            path: "Sources/ArcheryCore",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "ArcheryCoreTests",
            dependencies: ["ArcheryCore"],
            path: "Tests/ArcheryCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
    ]
)
