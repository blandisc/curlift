// swift-tools-version: 6.2
import PackageDescription

// La Live Activity y la Dynamic Island de la sesión.
//
// Por qué un paquete y no un target compartido en project.yml:
// - La app y la extensión de widgets necesitan el MISMO tipo `CenitActivityAttributes` (ActivityKit
//   decodifica el estado en la extensión con el tipo que codificó la app). Un paquete lo da una sola vez,
//   sin compartir archivos entre targets.
// - Las vistas viven aquí (CenitActivityUI) y no dentro de la extensión para poder probarlas con
//   snapshots en un test target normal: una extensión de widgets no puede ser host de pruebas.
// - El intent (`LiveActivityIntent`) también vive aquí: la app y la extensión lo ven igual, y el
//   paquete lo registra con `AppIntentsPackage`.
let package = Package(
    name: "CenitActivity",
    defaultLocalization: "es",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "CenitActivity", targets: ["CenitActivity"]),
        .library(name: "CenitActivityUI", targets: ["CenitActivityUI"]),
    ],
    dependencies: [
        .package(path: "../CenitDesign"),
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.19.7"),
    ],
    targets: [
        // Datos y acciones: lo que comparten la app y la extensión. Sin vistas.
        .target(
            name: "CenitActivity",
            dependencies: [.product(name: "CenitDesign", package: "CenitDesign")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        // Las vistas de la pantalla bloqueada y de la isla, con su catálogo de textos (es base, en).
        .target(
            name: "CenitActivityUI",
            dependencies: ["CenitActivity", .product(name: "CenitDesign", package: "CenitDesign")],
            resources: [.process("Resources")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "CenitActivityTests",
            dependencies: [
                "CenitActivity",
                "CenitActivityUI",
                // Solo en las pruebas: el juego chico de figuras de la extensión debe seguir al catálogo completo.
                .product(name: "CenitFigures", package: "CenitDesign"),
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            exclude: ["__Snapshots__"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
