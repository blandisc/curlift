// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CenitDesign",
    defaultLocalization: "es",
    platforms: [.iOS(.v26), .watchOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "CenitDesign", targets: ["CenitDesign"]),
        // Las figuras de los ejercicios (assets): solo la app. El reloj y los widgets no las cargan.
        .library(name: "CenitFigures", targets: ["CenitFigures"]),
    ],
    dependencies: [
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.19.7"),
    ],
    targets: [
        .target(
            name: "CenitDesign",
            resources: [.process("Resources")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "CenitFigures",
            dependencies: ["CenitDesign"],
            resources: [.process("Figuras.xcassets")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "CenitDesignTests",
            dependencies: [
                "CenitDesign",
                "CenitFigures",
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: ["__Snapshots__"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
