// swift-tools-version: 6.2
import PackageDescription

// Importar plan: el formato cenit-1, los CSV de otras apps, el mapeo de nombres a la biblioteca y los lectores de texto
// (determinista, Foundation Models y el punto de extensión de un modelo externo). Sin UI ni persistencia: la app convierte
// `ImportedPlan` en rutinas de SwiftData.
let package = Package(
    name: "CenitImport",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "CenitImport", targets: ["CenitImport"])],
    dependencies: [.package(path: "../CenitCore")],
    targets: [
        .target(name: "CenitImport", dependencies: ["CenitCore"], swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "CenitImportTests", dependencies: ["CenitImport", "CenitCore"],
                    swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
