// swift-tools-version: 6.2
import PackageDescription

// El conector a modelos externos: DeepSeek, OpenAI u otro con API tipo OpenAI, con la clave de la persona.
//
// - La llamada va del teléfono al proveedor (`URLSession`), sin servidor de Cénit.
// - La clave vive en el Llavero (`KeychainStore`): solo en este dispositivo, sin sincronizar, nunca en SwiftData,
//   UserDefaults ni bitácoras.
// - Nada sale sin permiso: `ConsentLedger` guarda qué aceptó la persona por proveedor y tipo de dato (rutinas y planes,
//   historial, salud aparte); `DataRedactor` quita lo que no tiene permiso y `ConsentedChat` revisa cada mensaje antes
//   de mandarlo.
// - Se conecta con Importar (`ExternalModelReader`), con los textos de ayuda (`ExternalInsights`) y con las herramientas
//   de Cénit (`ExternalToolRunner`, con el actor `externalModel`).
// - Sin pantalla: `ConnectorSettings` tiene todo lo que la pantalla "Modelos y conectores" de Ajustes va a necesitar.
//
// `CenitConnectTesting` es el servidor falso (`URLProtocol`) para las pruebas: ninguna prueba sale a la red.
let package = Package(
    name: "CenitConnect",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "CenitConnect", targets: ["CenitConnect"]),
        .library(name: "CenitConnectTesting", targets: ["CenitConnectTesting"]),
    ],
    dependencies: [
        .package(path: "../CenitCore"),
        .package(path: "../CenitImport"),
        .package(path: "../CenitTools"),
        .package(path: "../CenitInsights"),
    ],
    targets: [
        .target(name: "CenitConnect",
                dependencies: ["CenitCore", "CenitImport", "CenitTools", "CenitInsights"],
                swiftSettings: [.swiftLanguageMode(.v6)]),
        .target(name: "CenitConnectTesting", swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "CenitConnectTests",
                    dependencies: ["CenitConnect", "CenitConnectTesting", "CenitCore", "CenitImport", "CenitTools", "CenitInsights"],
                    swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
