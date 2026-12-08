// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "ClaudeMeter",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "ClaudeMeter", targets: ["ClaudeMeter"])
    ],
    targets: [
        .executableTarget(name: "ClaudeMeter"),
        .testTarget(
            name: "ClaudeMeterTests",
            dependencies: ["ClaudeMeter"]
        )
    ]
)
