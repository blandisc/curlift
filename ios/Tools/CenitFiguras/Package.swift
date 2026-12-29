// swift-tools-version: 6.0
// Herramienta de línea de comandos que dibuja las figuras de los ejercicios de Cénit
// con un maniquí 3D hecho de primitivas de SceneKit. Solo macOS, sin dependencias.
import PackageDescription

let package = Package(
    name: "CenitFiguras",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "CenitFiguras",
            path: "Sources/CenitFiguras",
            linkerSettings: [.linkedLibrary("z")]
        )
    ]
)
