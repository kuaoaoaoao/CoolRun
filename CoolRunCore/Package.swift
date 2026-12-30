// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CoolRunCore",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
        .watchOS(.v10),
    ],
    products: [
        .library(name: "CoolRunCore", targets: ["CoolRunCore"]),
    ],
    targets: [
        .target(
            name: "CoolRunCore",
            resources: [
                .process("Resources"),
            ]
        ),
        .testTarget(
            name: "CoolRunCoreTests",
            dependencies: ["CoolRunCore"]
        ),
    ]
)
