// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CenitCore",
    platforms: [.iOS(.v26), .watchOS(.v26), .macOS(.v26)],
    products: [.library(name: "CenitCore", targets: ["CenitCore"])],
    targets: [
        .target(name: "CenitCore", swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "CenitCoreTests", dependencies: ["CenitCore"], swiftSettings: [.swiftLanguageMode(.v6)]),
        // Banco de pruebas del motor (docs/motor/banco.md): atletas simulados con datos publicados. No entra a la app.
        .testTarget(name: "BancoMotorTests", dependencies: ["CenitCore"], swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
