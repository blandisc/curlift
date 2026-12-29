import Testing
import Foundation
@testable import CenitCore

/// La corrida del flujo de entrenar: lo que el dominio tiene que cuidar.
@Suite("Corrida de entrenar: el dominio")
struct CorridaEntrenarCoreTests {
    private static func incline() -> WorkoutSession {
        WorkoutSession(routineName: "Prueba", exercises: [
            SessionExercise(exerciseID: "incline", name: "Press inclinado", sets: Array(repeating: .work(70, reps: 10), count: 3)),
        ], startedAt: Fixture.start)
    }

    private static func weights(_ session: WorkoutSession) -> [Double] {
        session.exercises[0].sets.map(\.weight)
    }

    @Test("E3: marcar 80 por error y deshacer regresa las siguientes a 70")
    func undoRestoresCarriedWeight() {
        var session = Self.incline()
        session.logCurrent(SetEntry(weight: 80, reps: 10), at: Fixture.at(1))
        session.carryWeight(from: SetRef(slot: "incline", index: 0))
        #expect(Self.weights(session) == [70, 80, 80])
        session.undoLast()
        #expect(Self.weights(session) == [70, 70, 70])
        #expect(session.carriedWeights == nil)
    }

    @Test("E3: borrar la serie hecha también regresa el peso de las que faltan")
    func removeRestoresCarriedWeight() {
        var session = Self.incline()
        let first = SetRef(slot: "incline", index: 0)
        session.logCurrent(SetEntry(weight: 80, reps: 10), at: Fixture.at(1))
        session.carryWeight(from: first)
        session.removeLog(first)
        #expect(Self.weights(session) == [70, 70, 70])
    }

    @Test("E3: corregir la serie de 80 a 70 deja las siguientes en 70")
    func editBackRestores() {
        var session = Self.incline()
        let first = SetRef(slot: "incline", index: 0)
        session.logCurrent(SetEntry(weight: 80, reps: 10), at: Fixture.at(1))
        session.carryWeight(from: first)
        session.editLog(first, performance: SetPerformance(weight: 70, reps: 10))
        session.carryWeight(from: first)
        #expect(Self.weights(session) == [70, 70, 70])
    }

    @Test("E3: una pendiente que ya se cambió a mano no se regresa")
    func changedLaterStays() {
        var session = Self.incline()
        session.logCurrent(SetEntry(weight: 80, reps: 10), at: Fixture.at(1))
        session.carryWeight(from: SetRef(slot: "incline", index: 0))
        session.logCurrent(SetEntry(weight: 90, reps: 10), at: Fixture.at(3))
        session.carryWeight(from: SetRef(slot: "incline", index: 1))
        #expect(Self.weights(session) == [70, 80, 90])
        session.removeLog(SetRef(slot: "incline", index: 0))
        // La 3 ya recibió el 90 de la serie 2: se queda.
        #expect(Self.weights(session)[2] == 90)
    }

    @Test("E12: el calentamiento no empuja la numeración de las series de trabajo")
    func numbering() {
        let session = Fixture.session()
        #expect(session.number(of: SetRef(slot: "bench", index: 0)) == SetNumbering(number: 1, count: 2, isWarmup: true))
        #expect(session.number(of: SetRef(slot: "bench", index: 2)) == SetNumbering(number: 1, count: 4, isWarmup: false))
        #expect(session.number(of: SetRef(slot: "bench", index: 5)) == SetNumbering(number: 4, count: 4, isWarmup: false))
    }

    @Test("E13: las pausas viajan en la foto de la sesión")
    func pausesTravel() throws {
        var session = Self.incline()
        session.pause(at: Fixture.at(5))
        session.resume(at: Fixture.at(8))
        let copy = try JSONDecoder().decode(WorkoutSession.self, from: JSONEncoder().encode(session))
        #expect(copy.pauseIntervals == [DateInterval(start: Fixture.at(5), end: Fixture.at(8))])
    }

    @Test("E5: el descanso en curso viaja en la foto; al terminar se quita")
    func openRestTravels() throws {
        var session = Self.incline()
        session.logCurrent(SetEntry(weight: 70, reps: 10), at: Fixture.at(1))
        let rest = OpenRest(plan: .timer(seconds: 180, category: .work), startedAt: Fixture.at(1),
                            after: SetRef(slot: "incline", index: 0),
                            then: .set(SetRef(slot: "incline", index: 1), number: 2, count: 3, kind: .normal))
        session.openRest = rest
        let copy = try JSONDecoder().decode(WorkoutSession.self, from: JSONEncoder().encode(session))
        #expect(copy.openRest == rest)
        session.finish(at: Fixture.at(2))
        #expect(session.openRest == nil)
    }

    @Test("E16: el resumen usa el tipo corregido de una serie hecha")
    func summaryUsesCorrectedKind() {
        var session = Self.incline()
        let first = SetRef(slot: "incline", index: 0)
        session.logCurrent(SetEntry(weight: 70, reps: 10), at: Fixture.at(1))
        session.editLog(first, kind: .failure)
        let summary = session.summary(now: Fixture.at(5))
        #expect(summary.exercises[0].sets[0].kind == .failure)
    }

    @Test("SG1: reabrir el Fin deja la sesión abierta con lo hecho, y deshacer la última regresa a su tarjeta")
    func reopenAfterFinish() {
        var session = Self.incline()
        for i in 0..<3 { session.logCurrent(SetEntry(weight: 70, reps: 10), at: Fixture.at(Double(i + 1))) }
        session.finish(at: Fixture.at(5))
        #expect(session.endedAt != nil)
        session.reopen()
        #expect(session.endedAt == nil && !session.endedEarly)
        #expect(session.logs.count == 3)
        #expect(session.current == nil)
        let last = session.undoLast()
        #expect(last == SetRef(slot: "incline", index: 2))
        #expect(session.current == last)
    }
}
