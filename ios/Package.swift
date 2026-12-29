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
            exclude: [
                "Audio",
                "Engine/CameraMeteringEngine.swift",
                "Engine/CameraSoundEngine.swift",
                "Engine/ContactSheetExporter.swift",
                "Engine/DarkroomLibraryStore.swift",
                "Engine/ExposureLogStore.swift",
                "Engine/FilmBorderCompositor.swift",
                "Engine/HapticsEngine.swift",
                "Engine/HardwareButtonHandler.swift",
                "Engine/SpektraFilmEngine.swift",
                "Engine/StudioProfileStore.swift",
                "Info.plist",
                "Models/DarkroomModels.swift",
                "Models/ThemeModels.swift",
                "Views",
                "Assets.xcassets",
                "Spektra"
            ],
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
