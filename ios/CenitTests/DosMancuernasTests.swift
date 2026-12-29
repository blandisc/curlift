import Testing
import Foundation
import CenitCore
import SwiftData
@testable import Cenit

/// Con dos mancuernas el volumen cuenta las dos; con ayuda no se inflan los récords.
@Suite(.serialized)
struct DosMancuernasTests {
    private func log(_ id: String, _ weight: Double, _ reps: Int) -> SetLog {
        SetLog(ref: SetRef(slot: id, index: 0), exerciseID: id, kind: .normal, side: .both,
               performance: SetPerformance(weight: weight, reps: reps), completedAt: .now)
    }

    @Test func dosMancuernasCuentanDoble() {
        PairedLoad.register(["prueba-par"])
        defer { PairedLoad.register([]) } // la app lo vuelve a registrar al arrancar
        #expect(log("prueba-par", 20, 10).volume == 400)
        #expect(log("barbell-curl", 20, 10).volume == 200)
    }

    @MainActor @Test func mejorVolumenDeLaFichaCuentaLasDosUnaVez() throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        let exercise = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.key == "db-curl" })
        PairedLoad.register([exercise.key])
        defer { PairedLoad.register([]) }
        let start = Date.now.addingTimeInterval(-3600)
        let workout = Workout(startedAt: start, routineName: "R", routineKey: "", type: .empuje)
        workout.endedAt = .now
        context.insert(workout)
        let set = WorkoutSet(order: 0, exercise: exercise, log: log(exercise.key, 20, 10), target: nil)
        context.insert(set)
        set.workout = workout
        try context.save()
        #expect(FichaData(exercise: exercise, workouts: [workout], now: .now).marks.bestVolume?.value == 400)
    }

    @Test func quienesSonPar() {
        #expect(PairedDumbbells.isPair(key: "db-curl", loadKind: .dumbbells, isUnilateral: false, equipment: "Mancuernas"))
        #expect(!PairedDumbbells.isPair(key: "goblet-squat", loadKind: .dumbbells, isUnilateral: false, equipment: "Mancuerna"))
        #expect(!PairedDumbbells.isPair(key: "concentration-curl", loadKind: .dumbbells, isUnilateral: true, equipment: "Mancuerna"))
        #expect(!PairedDumbbells.isPair(key: "kb-rdl", loadKind: .dumbbells, isUnilateral: false, equipment: "Pesa rusa"))
        // Por pierna con una mancuerna en cada mano sí es par, también en una serie por lado.
        for key in ["lunge", "split-squat", "walking-lunge", "reverse-lunge", "curtsy-lunge", "step-up",
                    "front-foot-elevated-split-squat", "deficit-reverse-lunge", "lateral-step-up", "b-stance-rdl"] {
            #expect(PairedDumbbells.isPair(key: key, loadKind: .dumbbells, isUnilateral: true, equipment: "Mancuernas"))
            #expect(PairedDumbbells.shows(in: .unilateral, key: key) && !PairedDumbbells.shows(in: .drop, key: key))
        }
        #expect(!PairedDumbbells.shows(in: .unilateral, key: "db-curl"))
        // Un disco es una sola carga (auditoría del 16 dic): press Svend, curl y elevaciones con disco, giros rusos.
        for key in ["plate-press", "plate-curl", "plate-front-raise", "russian-twist"] {
            #expect(!PairedDumbbells.isPair(key: key, loadKind: .dumbbells, isUnilateral: false, equipment: "Disco"))
        }
        #expect(!PairedDumbbells.isPair(key: "bench-press", loadKind: .barbell, isUnilateral: false, equipment: "Barra"))
    }

    @Test func menosAyudaMejoraElPesoSinInflarVolumenNiFuerza() {
        var book = RecordBook()
        _ = book.register(SetPerformance(weight: -25, reps: 8), exerciseID: "pull-up")
        // Regla vigente desde el 15 de diciembre. Menos ayuda implica mover más carga propia.
        let kinds = book.records(for: SetPerformance(weight: -10, reps: 8), exerciseID: "pull-up").map(\.kind)
        #expect(kinds.contains(.heaviestWeight))
        #expect(!kinds.contains(.bestSetVolume) && !kinds.contains(.bestOneRepMax))
        #expect(book.best(.heaviestWeight, exerciseID: "pull-up")?.value == -25)
        #expect(book.records(for: SetPerformance(weight: -35, reps: 8), exerciseID: "pull-up").isEmpty)
    }

    /// La fila «Sigue» decía «15 · 10» sin unidades. Peso y reps siempre dicen qué son.
    @Test func pesoYRepsConUnidades() {
        let kg = MassText.string(15)
        #expect(SessionText.load(weight: 15, reps: 10, pair: false, bodyweight: false).contains(kg))
        #expect(SessionText.load(weight: 15, reps: 10, pair: false, bodyweight: false).hasSuffix("10 reps"))
        #expect(SessionText.load(weight: 15, reps: 10, pair: true, bodyweight: false).hasPrefix("2× \(kg)"))
        #expect(SessionText.load(weight: 0, reps: 12, pair: false, bodyweight: true) == "12 reps")
    }

    /// «2× 34 kg» se escribe igual en el número grande y en «Sigue».
    @Test func dosMancuernasSeEscribeIgualEnTodaLaTarjeta() {
        let big = SessionText.pairPrefix.replacingOccurrences(of: " ×", with: "×")
        #expect(SessionText.pairWeight(20).hasPrefix(big + " "))
    }
}
