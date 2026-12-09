// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "AgentMeter",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "AgentMeter", targets: ["AgentMeter"])
    ],
    targets: [
        .executableTarget(name: "AgentMeter"),
        .testTarget(
            name: "AgentMeterTests",
            dependencies: ["AgentMeter"]
        )
    ]
)
