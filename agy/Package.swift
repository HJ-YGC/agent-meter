// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AgyMeter",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "AgyMeter", targets: ["AgyMeter"])
    ],
    targets: [
        .executableTarget(name: "AgyMeter"),
        .testTarget(
            name: "AgyMeterTests",
            dependencies: ["AgyMeter"]
        )
    ]
)
