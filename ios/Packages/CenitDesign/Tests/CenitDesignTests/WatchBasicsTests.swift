import Testing
import Foundation
@testable import CenitDesign

/// Los básicos de Libre en el reloj salen del catálogo del iPhone, nada inventado. Cada clave existe en `Seed.Catalog`
/// (ios/Cenit/Data/Seed.swift) con el mismo nombre en español y en inglés: así el iPhone reconoce el ejercicio que eligió el
/// reloj (`WatchAction.addExercise`, o la cola sin iPhone).
@Suite struct WatchBasicsTests {
    @Test func losBasicosSonDelCatalogo() throws {
        // Tests/CenitDesignTests/Este.swift → ios/
        let ios = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let seed = try String(contentsOf: ios.appending(path: "Cenit/Data/Seed.swift"), encoding: .utf8)
        let basics = WatchText.basicExercises
        #expect(basics.count >= 10 && basics.count <= 14, "Unos doce básicos")
        #expect(Set(basics.map(\.key)).count == basics.count, "Sin repetir")
        for (language, field) in [("es", "name"), ("en", "nameEN")] {
            let names = WatchText.$language.withValue(WatchText.catalog(language)) { WatchText.basicExercises }
            for basic in names {
                let entry = "Exercise(key: \"\(basic.key)\", name: "
                let line = try #require(seed.components(separatedBy: "\n").first { $0.contains(entry) },
                                        "\(basic.key) no está en el catálogo del iPhone")
                #expect(line.contains("\(field): \"\(basic.name)\""), "\(basic.key) se llama distinto (\(language)): \(basic.name)")
            }
        }
    }
}

/// Auditoría del reloj: lo que falta (los tramos del riel, el esfuerzo sin marcar, los puntos que esperan) se ve a la
/// distancia del brazo: nunca por debajo del 30 % de blanco, y el esfuerzo usa el mismo blanco del riel.
@Suite struct WatchPendingVisibleTests {
    @Test func loQueFaltaSeVe() throws {
        #expect(WatchMetrics.railPending.opacity >= 0.30, "los tramos que faltan del riel casi no se ven")
        #expect(WatchMetrics.pendingDot.opacity >= 0.30, "los puntos que esperan casi no se ven")
        let ios = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let lists = try String(contentsOf: ios.appending(path: "Sources/CenitDesign/Watch/WatchLists.swift"), encoding: .utf8)
        let bars = try #require(lists.components(separatedBy: "private var effortBars").last?.prefix(700))
        #expect(bars.contains("WatchMetrics.railPending"), "el esfuerzo sin marcar no usa el blanco del riel")
    }
}
