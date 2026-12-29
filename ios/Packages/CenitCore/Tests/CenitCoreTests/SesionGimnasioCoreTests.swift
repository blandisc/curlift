import Foundation
import Testing
@testable import CenitCore

/// El tipo de una serie se cambia a media sesión, antes de hacerla y ya hecha.
@Suite("Sesión: tipo de serie a media sesión (G3)")
struct SetKindInSessionTests {
    private func session() -> WorkoutSession {
        WorkoutSession(routineName: "Pierna", exercises: [
            SessionExercise(exerciseID: "squat", name: "Sentadilla", sets: [.work(100, reps: 5), .work(100, reps: 5), .work(100, reps: 5)]),
        ], startedAt: Date(timeIntervalSince1970: 0))
    }

    @Test("La actual y una pendiente cambian; lo planeado se acomoda al tipo")
    func pending() throws {
        var s = session()
        let first = SetRef(slot: "squat", index: 0), last = SetRef(slot: "squat", index: 2)
        do { let changed = s.setKind(.failure, for: first); #expect(changed) }
        #expect(s.spec(first)?.kind == .failure && s.spec(first)?.reps == 5)
        do { let changed = s.setKind(.timed, for: last, seconds: 30); #expect(changed) }
        #expect(s.spec(last)?.kind == .timed && s.spec(last)?.seconds == 30 && s.spec(last)?.reps == nil)
        // De vuelta a reps: las que se pasan.
        do { let changed = s.setKind(.normal, for: last, reps: 8); #expect(changed) }
        #expect(s.spec(last)?.reps == 8)
        do { let changed = s.setKind(.drop, for: last, dropWeights: [60]); #expect(changed) }
        #expect(s.spec(last)?.dropWeights == [60])
        do { let changed = s.setKind(.unilateral, for: last); #expect(changed) }
        #expect(s.spec(last)?.dropWeights == [] && s.spec(last)?.kind == .unilateral)
        // El mismo tipo no cambia nada.
        do { let changed = s.setKind(.unilateral, for: last); #expect(!changed) }
    }

    @Test("Una hecha no cambia por aquí; se cambia con editLog entre los que se miden igual")
    func done() throws {
        var s = session()
        let first = SetRef(slot: "squat", index: 0)
        s.logCurrent(SetEntry(weight: 100, reps: 5), at: Date(timeIntervalSince1970: 60))
        do { let changed = s.setKind(.warmup, for: first); #expect(!changed) }
        s.editLog(first, kind: .warmup)
        #expect(s.log(first)?.kind == .warmup)
        s.editLog(first, side: .left, kind: .unilateral)
        #expect(s.log(first)?.kind == .unilateral && s.log(first)?.side == .left)
        // Fuera de por lado, de los dos lados.
        s.editLog(first, kind: .normal)
        #expect(s.log(first)?.side == .both)
        // A por tiempo no: no hay segundos que inventar.
        s.editLog(first, kind: .timed)
        #expect(s.log(first)?.kind == .normal)
        #expect(WorkoutSession.doneKinds(from: .timed).isEmpty && WorkoutSession.doneKinds(from: .drop).isEmpty)
    }
}

/// El cronómetro guarda la hora de inicio y sobrevive a guardar y leer la sesión.
@Suite("Sesión: cronómetro de una serie por tiempo (G4)")
struct StopwatchTests {
    private let start = Date(timeIntervalSince1970: 1_000)

    private func plank() -> WorkoutSession {
        WorkoutSession(routineName: "Core", exercises: [
            SessionExercise(exerciseID: "plank", name: "Plancha", sets: [.timed(seconds: 45), .timed(seconds: 45)]),
        ], startedAt: start)
    }

    @Test("Cuenta hacia arriba desde la hora de inicio, también después de codificar la sesión")
    func survives() throws {
        var s = plank()
        let started = s.startStopwatch(at: start.addingTimeInterval(10))
        #expect(started)
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(WorkoutSession.self, from: data)
        #expect(back.stopwatchSeconds(at: start.addingTimeInterval(42.7)) == 32)
        var copy = back
        let counted = copy.stopStopwatch(at: start.addingTimeInterval(60))
        #expect(counted == 50)
        #expect(copy.runningStopwatch == nil)
    }

    @Test("La pausa no cuenta y marcar la serie lo apaga")
    func pauseAndLog() {
        var s = plank()
        s.startStopwatch(at: start)
        s.pause(at: start.addingTimeInterval(20))
        #expect(s.stopwatchSeconds(at: start.addingTimeInterval(100)) == 20)
        s.resume(at: start.addingTimeInterval(100))
        #expect(s.stopwatchSeconds(at: start.addingTimeInterval(110)) == 30)
        s.logCurrent(SetEntry(weight: 0, reps: 0, seconds: 30), at: start.addingTimeInterval(110))
        #expect(s.runningStopwatch == nil && s.stopwatch == nil)
    }

    @Test("Solo en una serie por tiempo; una sesión de antes, sin cronómetro, se sigue leyendo")
    func onlyTimed() throws {
        var s = WorkoutSession(routineName: "Pecho", exercises: [
            SessionExercise(exerciseID: "bench", name: "Press banca", sets: [.work(100, reps: 5)]),
        ], startedAt: start)
        let started = s.startStopwatch(at: start)
        #expect(!started)
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(plank())) as? [String: Any])
        json.removeValue(forKey: "stopwatch")
        let old = try JSONDecoder().decode(WorkoutSession.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.stopwatch == nil)
    }
}
