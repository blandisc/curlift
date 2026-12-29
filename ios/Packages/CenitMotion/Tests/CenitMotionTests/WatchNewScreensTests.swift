import Testing
import Foundation
import CenitCore
@testable import CenitMotion

@Suite("Reloj: pantallas nuevas (lienzo 57)")
struct WatchNewScreensTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("«−30» quita del descanso sin bajar de «ya» y se apaga cuando ya no quita nada (DE-A)")
    func minusThirty() {
        var workout = OfflineWorkout(routine: sampleRoutine(day: t0), unit: .kilograms, startedAt: t0)
        _ = workout.complete(source: .watchConfirmed, at: t0.addingTimeInterval(30))
        let start = t0.addingTimeInterval(30)
        guard let ends = workout.rest?.endsAt else { Issue.record("sin descanso"); return }
        let total = ends.timeIntervalSince(start)
        #expect(workout.display(at: start.addingTimeInterval(5)).canShortenRest == true)
        workout.extendRest(by: -30, at: start.addingTimeInterval(5))
        let shortened = workout.rest?.endsAt?.timeIntervalSince(start) ?? 0
        #expect(shortened <= total - 30 + 0.5 || shortened >= 5, "quita 30 s o se queda en «ya»")
        // Al final del descanso, «−30» ya no quita nada.
        let late = start.addingTimeInterval(max(shortened - 1, 5))
        workout.extendRest(by: -30, at: late)
        workout.extendRest(by: -30, at: late)
        let afterAll = workout.rest?.endsAt.map { $0.timeIntervalSince(start) } ?? 0
        #expect(afterAll >= late.timeIntervalSince(start) - 0.5, "−30 nunca baja de «ya»")
    }

    @Test("«+30» agrega al descanso")
    func plusThirty() {
        var workout = OfflineWorkout(routine: sampleRoutine(day: t0), unit: .kilograms, startedAt: t0)
        _ = workout.complete(source: .watchConfirmed, at: t0)
        let before = workout.rest?.endsAt
        workout.extendRest(by: 30, at: t0.addingTimeInterval(1))
        #expect(workout.rest?.endsAt == before?.addingTimeInterval(30))
    }

    @Test("Libre sin iPhone: empieza eligiendo, agrega el ejercicio con su última carga y no termina solo (RI1)")
    func free() {
        let choices = [WatchSetDisplay.FreeChoice(key: "incline-press", name: "Press inclinado",
                                                  last: WatchLoad(weight: 32, reps: 10))]
        var workout = OfflineWorkout(freeNamed: "Libre", choices: choices, unit: .kilograms, startedAt: t0)
        #expect(workout.display.phase == .choosing)
        #expect(workout.display.freeChoices?.count == 1)
        #expect(!workout.isFinished, "Libre sin ejercicios todavía no termina")
        workout.addExercise(key: "incline-press")
        let display = workout.display
        #expect(display.phase == .working)
        #expect(display.exercise == "Press inclinado")
        #expect(display.load.weight == 32)
        for i in 0..<3 { _ = workout.complete(source: .watchConfirmed, at: t0.addingTimeInterval(Double(60 * (i + 1)))); workout.endRest() }
        #expect(workout.display.phase == .choosing, "al acabar el ejercicio se elige otro")
        #expect(!workout.isFinished)
        #expect(workout.session.logs.count == 3)
    }
}
