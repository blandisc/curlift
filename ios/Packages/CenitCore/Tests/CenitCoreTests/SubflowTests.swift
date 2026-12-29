import Foundation
import Testing
@testable import CenitCore

/// Lo que piden los subflujos de la sesión: ordenar bloques, agregar un ejercicio, borrar una serie hecha,
/// apagar el calentamiento y sumar 30 s al descanso.
@Suite("Sesión: subflujos")
struct SubflowTests {
    @Test("Mover un bloque (la superserie entera) no cambia la serie actual")
    func moveBlock() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 7)
        let current = session.current
        session.moveBlock(at: 2, to: 4)
        #expect(session.blocks.map { $0.first! } == ["bench", "incline-db", "dips", "triceps", "lateral"])
        #expect(session.blocks.last == ["lateral", "face-pull"])
        #expect(session.current == current)
        #expect(session.progress == SessionProgress(done: 7, total: 21))
        // Al terminar el press inclinado se pasa a fondos, que ahora va antes.
        Fixture.complete(&session, count: 2)
        #expect(session.current?.slot == "dips")
    }

    @Test("Agregar un ejercicio va al final, con lugar único y sin superserie")
    func addExercise() {
        var session = Fixture.session()
        let slot = session.addExercise(SessionExercise(exerciseID: "dips", name: "Fondos", sets: [.work(0, reps: 10)], supersetGroup: 1))
        #expect(slot == "dips-2")
        #expect(session.exercises.last?.id == "dips-2")
        #expect(session.exercises.last?.supersetGroup == nil)
        #expect(session.progress.total == 22)
    }

    @Test("Borrar una serie hecha la vuelve pendiente y se retoma después")
    func removeLog() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 7)
        let first = SetRef(slot: "incline-db", index: 0)
        session.removeLog(first)
        #expect(session.status(of: first) == .pending)
        #expect(session.progress.done == 6)
        #expect(session.current == SetRef(slot: "incline-db", index: 1))
    }

    @Test("Calentamiento sugerido apagado salta los calentamientos pendientes; encendido vuelven")
    func warmups() {
        var session = Fixture.session()
        session.setWarmupsSkipped(true)
        #expect(session.current == SetRef(slot: "bench", index: 2))
        #expect(session.progress.total == 19)
        session.setWarmupsSkipped(false)
        #expect(session.current == SetRef(slot: "bench", index: 0))
        #expect(session.progress.total == 21)
    }

    @Test("+30 s alarga el temporizador y, con FC, el mínimo y el máximo")
    func extendRest() {
        #expect(RestPlan.timer(seconds: 120, category: .work).extended(by: 30) == .timer(seconds: 150, category: .work))
        let plan = RestPlan.heartRate(target: .recovery(drop: 0.3), minimumSeconds: 120, maximumSeconds: 240,
                                      fallbackSeconds: 120, category: .work)
        #expect(plan.extended(by: 30) == .heartRate(target: .recovery(drop: 0.3), minimumSeconds: 150, maximumSeconds: 270,
                                                    fallbackSeconds: 150, category: .work))
        #expect(RestPlan.open.extended(by: 30) == .open)
    }
}
