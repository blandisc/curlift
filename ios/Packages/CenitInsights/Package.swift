// swift-tools-version: 6.2
import PackageDescription

// Los modelos del teléfono como ayuda: explicar una subida o un mantener, el resumen del Fin, la
// sugerencia de un estancamiento, elegir sustitutos de la biblioteca y las notas rápidas.
//
// - Un protocolo (`InsightsProvider`) con tres implementaciones: Foundation Models (`FoundationModelsInsights`),
//   plantillas deterministas (`TemplateInsights`) y una de prueba (`ScriptedInsights`).
// - `Insights` junta todo: primero la plantilla (al instante), luego el texto del modelo si pasa la revisión
//   (`InsightGuard`: no inventa números ni ejercicios), con caché por entrada.
// - El modelo nunca decide pesos ni reglas: explica lo que CenitCore ya decidió. Nada sale del teléfono.
let package = Package(
    name: "CenitInsights",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "CenitInsights", targets: ["CenitInsights"])],
    dependencies: [.package(path: "../CenitCore")],
    targets: [
        .target(name: "CenitInsights", dependencies: ["CenitCore"], swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "CenitInsightsTests", dependencies: ["CenitInsights", "CenitCore"],
                    swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
