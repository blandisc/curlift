// swift-tools-version: 6.2
import PackageDescription

// El motor de movimiento del reloj: fin de serie primero y reps v1 (DSP) después.
//
// Sin UI y sin Core Motion: recibe muestras (`MotionSample`) y devuelve series detectadas (`DetectedSet`). Así corre igual
// en el reloj, en el iPhone y en la Mac (`swift test`), y se prueba con señales sintéticas y grabaciones reales.
// También trae el formato de grabación (`MotionRecording`) y los mensajes entre el reloj y el iPhone (`WatchMessage`).
let package = Package(
    name: "CenitMotion",
    platforms: [.iOS(.v26), .watchOS(.v26), .macOS(.v26)],
    products: [.library(name: "CenitMotion", targets: ["CenitMotion"])],
    dependencies: [.package(path: "../CenitCore")],
    targets: [
        // `Resources/set-model.json`: el modelo de series, entrenado con `ios/Tools/DatosReales/entrenar.py`.
        .target(name: "CenitMotion", dependencies: ["CenitCore"], resources: [.process("Resources")],
                swiftSettings: [.swiftLanguageMode(.v6)]),
        // `Fixtures/`: grabaciones (`*.cenitmotion.json`) que se prueban solas. Ahí se suman las del dataset real.
        .testTarget(name: "CenitMotionTests", dependencies: ["CenitMotion", "CenitCore"], resources: [.copy("Fixtures")],
                    swiftSettings: [.swiftLanguageMode(.v6)]),
    ]
)
