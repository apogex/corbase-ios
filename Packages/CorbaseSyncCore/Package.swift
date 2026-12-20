// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "CorbaseSyncCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "CorbaseSyncCore",
            targets: ["CorbaseSyncCore"]
        ),
    ],
    targets: [
        .target(
            name: "CorbaseSyncCore",
            linkerSettings: [
                .linkedLibrary("z"),
            ]
        ),
        .testTarget(
            name: "CorbaseSyncCoreTests",
            dependencies: ["CorbaseSyncCore"]
        ),
    ]
)
