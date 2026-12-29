// swift-tools-version: 6.2
import PackageDescription

// Cénit controlable por agentes: la capa de herramientas con esquema estable.
//
// - Cada herramienta tiene nombre estable, descripción en español e inglés, entrada y salida `Codable` con su esquema
//   JSON y una implementación sobre `CenitToolBackend` (la app lo implementa sobre SwiftData).
// - Toda escritura pasa por el registro de agentes (`AgentChange` de CenitCore): se puede deshacer y lo grande queda
//   propuesto hasta que la persona lo confirme.
// - Adaptadores: tool calling compatible con OpenAI y `Tool` de Foundation Models.
// Sin UI ni persistencia: los App Intents de la app y los modelos usan esta misma capa.
let package = Package(
    name: "CenitTools",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "CenitTools", targets: ["CenitTools"])],
    dependencies: [
        .package(path: "../CenitCore"),
        .package(path: "../CenitImport"),
    ],
    targets: [
        .target(name: "CenitTools", dependencies: ["CenitCore", "CenitImport"], swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "CenitToolsTests", dependencies: ["CenitTools", "CenitCore"],
                    exclude: ["__Snapshots__"], swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
