import Testing
import Foundation
import CenitCore
@testable import CenitMotion

/// Lo que viaja entre el iPhone y el reloj siempre se puede armar (la zona más alta de Salud no tiene techo, el estado no se
/// armaba y el reloj se quedaba en «Conectando con tu iPhone»).
struct WatchJSONTests {
    @Test("El estado con zonas sin techo se arma y llega igual")
    func infiniteZoneTravels() throws {
        let zones = HeartRateZones(upperBounds: [110, 130, 150, 170, .infinity])
        let snapshot = WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms,
                                            session: sampleRoutine().session, lastTimes: [:], rest: nil, zones: zones)
        let copy = OfflineWorkout(snapshot: snapshot)
        let state = WatchSessionState(routineName: "Empuje B", current: nil, exerciseKey: nil, exerciseName: nil, mobility: nil,
                                      weight: nil, plannedReps: nil, isTimed: false, isResting: false, isFinished: false,
                                      display: copy.display, snapshot: snapshot)
        let data = try WatchMessage.state(state).encoded()
        #expect(try WatchMessage.decode(data) == .state(state))
        #expect(copy.display.zones != nil, "La pantalla del reloj lleva las zonas (las que no se podían mandar)")
    }

    @Test("Nada de lo que cruza al reloj usa el JSON de siempre (que se calla con un número sin fin)")
    func everyPayloadUsesWatchJSON() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Sources/CenitMotion")
        // Archivos de grabación del modo Debug y el modelo del motor: no cruzan al iPhone como mensaje.
        let exempt: Set<String> = ["WatchJSON.swift", "MotionRecording.swift", "SetModel.swift"]
        let files = try FileManager.default.contentsOfDirectory(at: sources, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && !exempt.contains($0.lastPathComponent) }
        #expect(!files.isEmpty)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("JSONEncoder()") && !text.contains("JSONDecoder()"),
                    "\(file.lastPathComponent) arma JSON por su cuenta: usa WatchJSON")
        }
    }
}
