// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LumaMeterCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "LumaMeterCore",
            targets: ["LumaMeterCore"]
        )
    ],
    targets: [
        .target(
            name: "LumaMeterCore",
            path: "LumaMeter",
            sources: [
                "Models/ExposureModels.swift",
                "Engine/ExposureCalculator.swift"
            ]
        ),
        .testTarget(
            name: "LumaMeterCoreTests",
            dependencies: ["LumaMeterCore"],
            path: "Tests",
            sources: ["ExposureCalculatorTests.swift"]
        )
    ]
)
