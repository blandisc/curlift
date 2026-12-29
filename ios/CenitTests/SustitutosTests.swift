import Testing
import Foundation
import CenitCore
@testable import Cenit

/// "Cambiar por…": primero lo del mismo músculo que se puede hacer con el equipo del gimnasio activo, luego el resto del
/// mismo músculo (el catálogo no trae patrón de movimiento).
@MainActor
@Suite("Sustitutos con el equipo del gimnasio (E1)")
struct SustitutosTests {
    private func entry(_ key: String, _ name: String, _ load: LoadKind, muscle: MuscleGroup = .chest, sessions: Int = 0) -> CatalogEntry {
        CatalogEntry(key: key, name: name, equipment: "", muscle: muscle, loadKind: load, isBodyweight: load == .bodyweight,
                     lastSets: [], sessions: sessions)
    }

    private var catalog: [CatalogEntry] {
        [entry("bench", "Press banca", .barbell, sessions: 10),
         entry("incline-bb", "Press inclinado con barra", .barbell, sessions: 4),
         entry("db-press", "Press con mancuernas", .dumbbells, sessions: 2),
         entry("machine-press", "Press en máquina", .machine),
         entry("cable-fly", "Cruce de poleas", .cable),
         entry("pushup", "Lagartijas", .bodyweight),
         entry("row", "Remo con barra", .barbell, muscle: .back)]
    }

    private func ranked(_ reason: ReplaceReason, available: Set<LoadKind>) -> [String] {
        let original = catalog[0]
        let request = AlternativesRequest(original: original, originalWeight: 80, targetReps: 8, reason: reason,
                                          excluded: [], available: available)
        return CatalogAlternatives().ranked(for: request, catalog: catalog).map(\.key)
    }

    @Test("Sin discos ni mancuernas, la barra y las mancuernas van al final, pero siguen ahí (mismo músculo)")
    func availableFirst() {
        let order = ranked(.busy, available: [.machine, .cable, .bodyweight])
        #expect(Set(order.prefix(3)) == ["machine-press", "cable-fly", "pushup"])
        #expect(Set(order.suffix(2)) == ["incline-bb", "db-press"])
        #expect(!order.contains("row"), "Otro músculo no entra")
        #expect(!order.contains("bench"), "El mismo ejercicio no entra")
    }

    @Test("Con todo el equipo, manda el motivo como antes")
    func everythingAvailable() {
        let all = Set(LoadKind.allCases)
        #expect(ranked(.discomfort, available: all).prefix(2).allSatisfy { ["machine-press", "cable-fly"].contains($0) })
        #expect(ranked(.noEquipment, available: all).first == "pushup")
        #expect(ranked(.busy, available: all) == ranked(.busy, available: GymSetup.standard.availableLoads))
    }

    @Test("Lo que dice el gimnasio: barra si hay discos, mancuernas si hay mancuernas")
    func gymLoads() {
        #expect(GymSetup.standard.availableLoads == Set(LoadKind.allCases))
        var bare = GymSetup.standard
        bare.plates = []
        bare.dumbbells = []
        #expect(bare.availableLoads == [.machine, .cable, .bodyweight])
    }
}
