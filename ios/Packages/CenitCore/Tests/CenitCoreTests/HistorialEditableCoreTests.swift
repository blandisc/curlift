import Foundation
import Testing
@testable import CenitCore

/// En una sesión pasada se agregan series y ejercicios ya hechos.
@Suite("Sesión pasada: agregar series y ejercicios hechos (G8)")
struct PastSessionAddCoreTests {
    private let start = Date(timeIntervalSince1970: 0)

    private func finished() -> WorkoutSession {
        let exercises = [SessionExercise(exerciseID: "bench", name: "Press banca", sets: [.work(80, reps: 8), .work(80, reps: 8)])]
        let logs = [SetLog(ref: SetRef(slot: "bench", index: 0), exerciseID: "bench", kind: .normal, side: .both,
                           performance: SetPerformance(weight: 80, reps: 8), completedAt: start.addingTimeInterval(60))]
        return .completed(routineID: "push", routineName: "Empuje", exercises: exercises, logs: logs, history: RecordBook(),
                          startedAt: start, endedAt: start.addingTimeInterval(3600))
    }

    @Test("La serie nueva va al final, hecha, con su plan igual a lo hecho")
    func addSet() throws {
        var s = finished()
        let added = s.addDoneSet(to: "bench", spec: .work(82.5, reps: 6), completedAt: start.addingTimeInterval(120))
        let ref = try #require(added)
        #expect(ref == SetRef(slot: "bench", index: 2))
        #expect(s.log(ref)?.performance == SetPerformance(weight: 82.5, reps: 6))
        #expect(s.spec(ref)?.weight == 82.5)
        #expect(s.status(of: ref) == .done)
        // La que faltaba sigue sin hacer; la sesión sigue terminada.
        #expect(s.status(of: SetRef(slot: "bench", index: 1)) != .done)
        #expect(s.endedAt != nil)
        let missing = s.addDoneSet(to: "nada", spec: .work(1, reps: 1), completedAt: start)
        #expect(missing == nil)
    }

    @Test("Un ejercicio nuevo con su primera serie; un drop llega como serie normal y una por tiempo sin reps")
    func addExercise() throws {
        var s = finished()
        let slot = s.addExercise(SessionExercise(exerciseID: "dips", name: "Fondos", sets: []))
        var drop = SetSpec.work(20, reps: 10)
        drop.kind = .drop
        drop.dropWeights = [10]
        let added = s.addDoneSet(to: slot, spec: drop, completedAt: start.addingTimeInterval(200))
        let ref = try #require(added)
        #expect(s.log(ref)?.kind == .normal && s.spec(ref)?.dropWeights == [])
        let plank = s.addExercise(SessionExercise(exerciseID: "plank", name: "Plancha", sets: []))
        let addedTimed = s.addDoneSet(to: plank, spec: .timed(seconds: 45), completedAt: start.addingTimeInterval(300))
        let timed = try #require(addedTimed)
        #expect(s.log(timed)?.seconds == 45 && s.spec(timed)?.reps == nil)
        #expect(s.exercises.map(\.exerciseID) == ["bench", "dips", "plank"])
    }
}
