import Testing
import Foundation
import CenitCore
@testable import CenitMotion

/// Lote 2 del reloj (cacería de estados): lo que el reloj apunta sin iPhone dice la verdad, el mensaje nuevo no truena con
/// un iPhone de antes y la rutina de otro día se reconoce.
struct WatchStatesTests {
    let day = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func routine(_ sets: [SetSpec], key: String = "r", day: Date? = nil) -> WatchPlannedRoutine {
        let exercises = [SessionExercise(exerciseID: "plank", name: "Plancha", sets: sets)]
        let session = WorkoutSession(routineID: key, routineName: "R", exercises: exercises,
                                     restPreferences: RestPreferences(always: .automatic), startedAt: day ?? self.day)
        return WatchPlannedRoutine(key: key, name: "R", trainingType: "full", day: day ?? self.day, session: session, lastTimes: [:])
    }

    @Test("Libre sin iPhone conserva el tiempo y la ficha al reabrir, sin llevarse la nota de la rutina")
    func freeTimedCard() throws {
        var plan = routine([.timed(seconds: 45)])
        let card = WatchExerciseDetail(technique: ["Mantén el cuerpo recto"], muscle: "Abdomen", equipment: "Tapete",
                                       last: "40 s", best: "60 s", note: "Solo en esta rutina", hasVideo: false)
        plan.exerciseDetails = ["plank": card]
        let exercise = try #require(plan.session.exercises.first)
        let choice = plan.freeChoice(for: exercise)
        #expect(choice.last == nil)
        #expect(choice.target?.seconds == 45)
        #expect(choice.exerciseDetail?.note == nil)
        #expect(plan.exerciseDetails?["plank"]?.note == card.note)
        let free = OfflineWorkout(freeNamed: "Libre", choices: [choice], unit: .kilograms, startedAt: day)
        let data = try WatchJSON.encoder().encode(free)
        var resumed = try WatchJSON.decoder().decode(OfflineWorkout.self, from: data)
        resumed.addExercise(key: "plank")
        #expect(resumed.display.seconds == 45)
        #expect(resumed.display.needsWeight == nil)
        #expect(resumed.display.exerciseDetail?.technique == card.technique)
        #expect(resumed.display.exerciseDetail?.note == nil)
        #expect(resumed.session.exercises.first?.sets == Array(repeating: SetSpec.timed(seconds: 45), count: 3))
        let log = resumed.complete(source: .manual, at: day.addingTimeInterval(37), seconds: 37)
        #expect(log?.seconds == 37)
    }

    @Test("Libre conserva la carga y los segundos de una serie por tiempo aunque exista un registro viejo de repeticiones")
    func freeTimedWithLoad() throws {
        var plan = routine([.timed(seconds: 55, weight: 15)])
        plan.lastTimes["plank"] = WatchLoad(weight: 12, reps: 10)
        let exercise = try #require(plan.session.exercises.first)
        let choice = plan.freeChoice(for: exercise)
        var free = OfflineWorkout(freeNamed: "Libre", choices: [choice], unit: .kilograms, startedAt: day)
        free.addExercise(key: exercise.exerciseID)
        #expect(free.display.seconds == 55)
        #expect(free.display.load.weight == 15)
        #expect(free.display.load.reps == 0)
    }

    @Test("Libre propone la carga de la rutina sin presentarla como historial")
    func freeSuggestionIsNotHistory() throws {
        var plan = routine([])
        let exercise = SessionExercise(exerciseID: "row", name: "Remo", sets: [.work(25, reps: 8)])
        let choice = plan.freeChoice(for: exercise)
        #expect(choice.last == nil)
        var first = OfflineWorkout(freeNamed: "Libre", choices: [choice], unit: .kilograms, startedAt: day)
        first.addExercise(key: "row")
        #expect(first.display.load == WatchLoad(weight: 25, reps: 8))
        #expect(first.display.lastTime == nil)
        #expect(first.lastTimes.isEmpty)
        let actual = WatchLoad(weight: 20, reps: 9)
        plan.lastTimes["row"] = actual
        let known = plan.freeChoice(for: exercise)
        var next = OfflineWorkout(freeNamed: "Libre", choices: [known], unit: .kilograms, startedAt: day)
        next.addExercise(key: "row")
        #expect(next.display.lastTime == actual)
        #expect(next.display.load == actual)
    }

    @Test("Libre empieza cada serie unilateral por ambos lados, aunque la rutina empiece con la izquierda")
    func freeUnilateralIsBalanced() throws {
        let plan = routine([])
        let exercise = SessionExercise(exerciseID: "row", name: "Remo", sets: [
            SetSpec(kind: .unilateral, weight: 25, reps: 8, side: .left)
        ])
        var free = OfflineWorkout(freeNamed: "Libre", choices: [plan.freeChoice(for: exercise)], unit: .kilograms, startedAt: day)
        free.addExercise(key: "row")
        for i in 1...3 {
            #expect(free.display.side == SetSide.both.rawValue)
            let completed = free.complete(source: .manual, at: day.addingTimeInterval(Double(i * 60)))
            let log = try #require(completed)
            #expect(log.kind == .unilateral)
            #expect(log.side == .both)
            free.endRest()
        }
        #expect(free.session.logs.count == 3)
    }

    @Test("S10: «Parar» antes en una serie por tiempo guarda los segundos que duró, no los planeados")
    func timedKeepsRealSeconds() {
        let spec = SetSpec(kind: .timed, weight: 0, reps: nil, seconds: 45)
        var workout = OfflineWorkout(routine: routine([spec, spec]), unit: .kilograms, startedAt: day)
        let log = workout.complete(source: .manual, at: day.addingTimeInterval(30), seconds: 22)
        #expect(log?.seconds == 22)
        let planned = workout.complete(source: .manual, at: day.addingTimeInterval(120))
        #expect(planned?.seconds == 45, "Sin segundos, lo planeado")
    }

    @Test("S10: «Hecha» con sus segundos viaja a un iPhone de antes sin tronar, y un reloj de antes llega igual")
    func completeStaysCompatible() throws {
        // Un iPhone de antes solo conoce `complete(ref:)`.
        enum OldAction: Codable, Equatable { case complete(ref: SetRef?) }
        let ref = SetRef(slot: "a", index: 1)
        let new = try WatchJSON.encoder().encode(WatchAction.complete(ref: ref, seconds: 22))
        #expect(try WatchJSON.decoder().decode(OldAction.self, from: new) == .complete(ref: ref))
        // Un reloj de antes manda `complete(ref:)` sin segundos: el iPhone nuevo lo lee con segundos nil.
        let old = try WatchJSON.encoder().encode(OldAction.complete(ref: ref))
        #expect(try WatchJSON.decoder().decode(WatchAction.self, from: old) == .complete(ref: ref, seconds: nil))
    }

    @Test("S11: sin iPhone, en los tramos 2 y siguientes del drop vale el peso de la corona")
    func dropTakesCrownWeight() {
        let drop = SetSpec(kind: .drop, weight: 34, reps: 10, dropWeights: [26, 18])
        var workout = OfflineWorkout(routine: routine([drop]), unit: .kilograms, startedAt: day)
        #expect(workout.complete(source: .manual, at: day, wholeDrop: false) == nil)
        workout.setWeight(24)
        #expect(workout.complete(source: .manual, at: day.addingTimeInterval(20), wholeDrop: false) == nil)
        let log = workout.complete(source: .manual, at: day.addingTimeInterval(40), wholeDrop: false)
        #expect(log?.dropSegments.map(\.weight).contains(24) == true, "El tramo que eligió la corona: \(String(describing: log))")
    }

    @Test("S21: un básico de Libre sin carga previa pide elegir peso (no «0 kg»); con la corona ya no")
    func basicWithoutLoadAsksWeight() {
        let choices = [WatchSetDisplay.FreeChoice(key: "bench-press", name: "Press banca"),
                       WatchSetDisplay.FreeChoice(key: "pull-up", name: "Dominadas")]
        var workout = OfflineWorkout(freeNamed: "Libre", choices: choices, unit: .kilograms, startedAt: day)
        workout.addExercise(key: "bench-press")
        #expect(workout.display(at: day).needsWeight == true)
        workout.setWeight(40)
        #expect(workout.display(at: day).needsWeight == nil)
        var bodyweight = OfflineWorkout(freeNamed: "Libre", choices: choices, unit: .kilograms, startedAt: day)
        bodyweight.addExercise(key: "pull-up")
        #expect(bodyweight.display(at: day).needsWeight == nil, "Con el peso del cuerpo, 0 kg sí es el dato")
    }

    @Test("H18: sin iPhone, un descanso por pulso va por su tiempo y la pantalla lo sabe")
    func pulseRestFallsBackToTime() {
        let spec = SetSpec(weight: 34, reps: 10)
        let exercises = [SessionExercise(exerciseID: "bench-press", name: "Press banca", sets: [spec, spec])]
        let session = WorkoutSession(routineID: "p", routineName: "P", exercises: exercises,
                                     restPreferences: RestPreferences(always: .heartRateBelow(bpm: 110)), startedAt: day)
        let planned = WatchPlannedRoutine(key: "p", name: "P", trainingType: "empuje", day: day, session: session, lastTimes: [:])
        var workout = OfflineWorkout(routine: planned, unit: .kilograms, startedAt: day)
        workout.complete(source: .manual, at: day)
        let display = workout.display(at: day.addingTimeInterval(5))
        #expect(display.phase == WatchSetDisplay.Phase.resting && display.rest?.endsAt != nil)
        #expect(display.pulseFallback == true)
        workout.endRest()
        #expect(workout.display(at: day).pulseFallback == nil)
    }

    @Test("S14: la rutina de otro día se reconoce; si ya la hiciste en el reloj, sigue la siguiente del plan")
    func staleRoutine() {
        let tuesday = day
        let thursday = day.addingTimeInterval(2 * 86_400)
        let today = routine([SetSpec(weight: 10, reps: 10)], key: "empuje", day: tuesday)
        let plan = WatchPlan(createdAt: tuesday, unit: .kilograms, today: today, next: nil)
        let picked = WatchRoutineList.routine(chosen: nil, plan: plan, catalog: nil, on: thursday)
        #expect(picked?.key == "empuje")
        #expect(WatchRoutineList.isStale(today, on: thursday))
        #expect(!WatchRoutineList.isStale(today, on: tuesday.addingTimeInterval(3600)))
        let done = ["empuje": tuesday.addingTimeInterval(3600)]
        #expect(WatchRoutineList.isDone(today, done: done))
        // Sin siguiente, se queda la misma (y el inicio dice «ya la hiciste»).
        #expect(WatchRoutineList.routine(chosen: nil, plan: plan, catalog: nil, on: thursday, done: done)?.key == "empuje")
        let legs = routine([SetSpec(weight: 10, reps: 10)], key: "pierna", day: thursday.addingTimeInterval(86_400))
        let withNext = WatchPlan(createdAt: tuesday, unit: .kilograms, today: today, next: legs)
        #expect(WatchRoutineList.routine(chosen: nil, plan: withNext, catalog: nil, on: thursday, done: done)?.key == "pierna")
    }
}
