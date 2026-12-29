import Foundation
import Testing
import CenitCore
@testable import CenitMotion

/// Ningún peso se pierde ni se inventa en el reloj (rondas).
@Suite("El peso que eliges en el reloj es el que se guarda")
struct WatchWeightTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func workout(_ weight: Double, sets: Int = 3) -> OfflineWorkout {
        let exercise = SessionExercise(id: "a", exerciseID: "bench-press", name: "Press banca",
                                       sets: Array(repeating: SetSpec(weight: weight, reps: 8), count: sets))
        let session = WorkoutSession(routineID: "r", routineName: "Empuje", exercises: [exercise],
                                     restPreferences: RestPreferences(always: .automatic), startedAt: start)
        return OfflineWorkout(routine: WatchPlannedRoutine(key: "r", name: "Empuje", trainingType: "empuje", day: start,
                                                           session: session, lastTimes: [:]), unit: .kilograms, startedAt: start)
    }

    @Test("Sin iPhone, el peso que subes en la primera serie sigue en las que faltan")
    func chosenWeightCarries() {
        var w = workout(80)
        w.setWeight(82.5)
        w.complete(source: .manual, at: start.addingTimeInterval(60))
        #expect(w.display.load.weight == 82.5)
        w.undoLast()
        #expect(w.display.load.weight == 80, "Al deshacer, lo planeado")
    }

    @Test("Sin iPhone, corregir el peso de la serie hecha corrige las que faltan")
    func correctionCarries() {
        var w = workout(80)
        w.complete(source: .manual, at: start.addingTimeInterval(60))
        w.review(SetRef(slot: "a", index: 0), .correctedLoad(weight: 75, reps: 8))
        #expect(w.display.load.weight == 75)
    }

    @Test("Con ayuda de la máquina, la corona la cambia sin quitarla")
    func assistanceStays() {
        #expect(CrownWeight.value(start: -25, notches: 1, step: 2.5) == -22.5)
        #expect(CrownWeight.value(start: -25, notches: -1, step: 2.5) == -27.5)
        #expect(CrownWeight.value(start: -25, notches: 40, step: 2.5) == 0, "Sin ayuda: tu peso, nunca lastre")
        var w = workout(-25)
        w.setWeight(-22.5)
        let log = w.complete(source: .manual, at: start.addingTimeInterval(60))
        #expect(log?.performance.weight == -22.5)
    }
}
