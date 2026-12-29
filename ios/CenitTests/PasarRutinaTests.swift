import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitImport
import CenitMotion
@testable import Cenit

/// CR: la rutina que se pasa a otro iPhone. Las claves que el reloj cuenta existen.
@MainActor
@Suite("Pasar una rutina")
struct PasarRutinaTests {
    private func saved() throws -> (ModelContext, Routine) {
        let context = try makeContext()
        let defaults = try #require(UserDefaults(suiteName: "pasar-\(UUID().uuidString)"))
        LibraryCatalog.seedAtLaunch(in: context, defaults: defaults)
        let library = try context.fetch(FetchDescriptor<Exercise>())
        let bench = try #require(library.first { $0.key == "barbell-curl" })
        var draft = RoutineDraft(type: .empuje)
        draft.name = "Empuje de Ana"
        draft.items = [RoutineDraft.DraftItem(exerciseKey: bench.key, name: bench.localizedName, muscle: bench.muscle, loadKind: bench.loadKind,
                                              isBodyweight: false, supersetGroup: nil,
                                              sets: [RoutineDraft.DraftSet(spec: SetSpec(kind: .normal, weight: 42, reps: 9))],
                                              note: "rodilla mala", progression: .linear(increment: 2.5), repRange: nil, restSetting: nil)]
        let routine = draft.save(into: nil, context: context, now: .now)
        try context.save()
        return (context, routine)
    }

    @Test("Ida y vuelta: llega lo que pide la rutina, sin pesos ni notas")
    func idaYVuelta() throws {
        let (context, routine) = try saved()
        let data = try SharedRoutine(routine).data()
        let text = String(decoding: data, as: UTF8.self)
        #expect(!text.contains("42") && !text.contains("rodilla"))
        let review = ImportReview(plan: try SharedRoutine.read(data).plan, library: LibraryExercise.all(in: context))
        #expect(review.canSave, "Lo del catálogo se reconoce sin preguntar")
        #expect(review.days.first?.displayName == "Empuje de Ana")
        #expect(review.days.first?.items.first?.resolution == .library("barbell-curl"))
        #expect(review.days.first?.items.first?.exercise.sets.first?.reps == 9)
        #expect(review.days.first?.items.first?.exercise.sets.first?.weight == nil)
    }

    @Test("Un archivo dañado, enorme o de otra versión se rechaza con su motivo")
    func archivosMalos() throws {
        #expect(throws: SharedRoutine.ReadError.unreadable) { try SharedRoutine.read(Data("hola".utf8)) }
        #expect(throws: SharedRoutine.ReadError.newerVersion) { try SharedRoutine.read(Data(#"{"version":99}"#.utf8)) }
        #expect(throws: SharedRoutine.ReadError.unreadable) { try SharedRoutine.read(Data(count: SharedRoutine.maxBytes + 1)) }
        let wild = SharedRoutine(name: "x", type: .full, items: [.init(key: nil, name: "Curl", sets: [.init(kind: .normal, reps: 100_000)])])
        #expect(throws: SharedRoutine.ReadError.unreadable) { try SharedRoutine.read(wild.data()) }
    }

    @Test("RJ-A: lo que cuenta el reloj existe en el catálogo y no es de un lado a la vez")
    func clavesDelReloj() throws {
        let (context, _) = try saved()
        let library = Dictionary(try context.fetch(FetchDescriptor<Exercise>()).map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let missing = RepCountability.keys.filter { library[$0] == nil }.sorted()
        #expect(missing.isEmpty, "No existen: \(missing)")
        let oneSided = RepCountability.keys.filter { library[$0]?.isUnilateral == true }.sorted()
        #expect(oneSided.isEmpty, "De un lado a la vez: \(oneSided)")
        // En una máquina de pierna la mano va quieta en la agarradera.
        let legMachines = RepCountability.keys.filter { library[$0]?.muscle == .legs && library[$0]?.loadKind == .machine }.sorted()
        #expect(legMachines.isEmpty, "Máquinas de pierna: \(legMachines)")
    }
}
