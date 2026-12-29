import Testing
import Foundation
import CenitCore
@testable import CenitMotion

/// «Vamos con todo»: lo que el reloj cambia de la rutina sin iPhone llega al iPhone, y ninguna serie se pierde aunque los
/// dos hayan cambiado el plan.
struct WatchPlanChangesTests {
    let day = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func session() -> WorkoutSession {
        WorkoutSession(routineID: "r", routineName: "R", exercises: [
            SessionExercise(exerciseID: "bench", name: "Press banca", sets: [.work(80, reps: 8), .work(80, reps: 8), .work(80, reps: 8)]),
            SessionExercise(exerciseID: "row", name: "Remo", sets: [.work(60, reps: 10), .work(60, reps: 10)]),
        ], restPreferences: RestPreferences(always: .automatic), startedAt: day)
    }

    func copy(of phone: WorkoutSession) -> OfflineWorkout {
        OfflineWorkout(snapshot: WatchSessionSnapshot(routineKey: "r", trainingType: "empuje", unit: .kilograms, session: phone,
                                                      lastTimes: [:], rest: nil, zones: nil))
    }

    /// Lo que hace el iPhone con una serie de la cola.
    func receive(_ item: WatchOfflineItem, on phone: inout WorkoutSession) throws {
        guard case .set(let sent, _) = item.kind else { Issue.record("no es una serie"); return }
        if let plan = item.plan { phone.adoptPlan(plan, skipped: item.skipped ?? []) }
        let log = phone.makeRoom(for: sent, name: sent.exerciseID)
        if phone.log(log.ref) == nil {
            let added = phone.addLateLog(log)
            #expect(added)
        }
    }

    let press = WatchSwap(key: "db-press", name: "Press con mancuernas", weight: 30, reps: 10, last: WatchLoad(weight: 30, reps: 10))

    @Test("Sin cambios en el plan, la serie viaja como antes")
    func unchangedPlanStaysHome() throws {
        var watch = copy(of: session())
        let r1 = watch.complete(source: .manual, at: day)
        let done = try #require(r1)
        let item = try #require(watch.item(for: done.ref))
        #expect(item.plan == nil)
        #expect(!watch.changedPlan)
    }

    @Test("Cambiar un ejercicio sin series: toma su lugar con el peso propuesto, y el iPhone queda igual")
    func swapBeforeStarting() throws {
        var phone = session()
        var watch = copy(of: phone)
        let r2 = watch.replaceExercise("bench", with: press)
        #expect(r2 != nil)
        #expect(watch.display.exerciseID == "db-press")
        #expect(watch.display.load.weight == 30)
        #expect(watch.display.lastTime?.weight == 30)
        #expect(watch.changedPlan)
        let r3 = watch.complete(source: .manual, at: day.addingTimeInterval(60))
        let done = try #require(r3)
        let sent = try WatchJSON.decoder().decode(WatchOfflineItem.self, from: WatchJSON.encoder().encode(try #require(watch.item(for: done.ref))))
        try receive(sent, on: &phone)
        #expect(phone.exercises.map(\.exerciseID) == ["db-press", "row"])
        #expect(phone.logs.map(\.exerciseID) == ["db-press"])
        #expect(phone.exercises[0].sets.count == 3)
    }

    @Test("La ficha sin iPhone no propone cambiar por algo que ya haces hoy")
    func swapsLeaveOutToday() throws {
        var watch = copy(of: session())
        let row = WatchSwap(key: "row", name: "Remo", weight: 40, reps: 10)
        var card = WatchExerciseDetail(technique: [], muscle: "Pecho", equipment: "Barra", last: nil, best: nil, note: nil, hasVideo: false,
                                       alternatives: [row.name, press.name])
        card.swaps = [row, press]
        watch.exerciseDetails = [try #require(watch.display.exerciseID): card]
        #expect(watch.display.exerciseDetail?.swaps == [press])
        #expect(watch.display.exerciseDetail?.alternatives == [press.name])
    }

    @Test("Cambiar a media rutina: lo hecho se queda en el primero y lo que falta pasa al otro, una sola vez")
    func swapHalfway() throws {
        var phone = session()
        var watch = copy(of: phone)
        let r4 = watch.complete(source: .manual, at: day)
        let first = try #require(r4)
        try receive(try #require(watch.item(for: first.ref)), on: &phone)
        let r5 = watch.replaceExercise("bench", with: press)
        #expect(r5 != nil)
        let r6 = watch.complete(source: .manual, at: day.addingTimeInterval(120))
        let second = try #require(r6)
        let item = try #require(watch.item(for: second.ref))
        try receive(item, on: &phone)
        try receive(item, on: &phone)
        #expect(phone.exercises.map(\.exerciseID) == ["bench", "db-press", "row"])
        #expect(phone.exercises.map(\.sets.count) == [1, 2, 2])
        #expect(phone.logs.count == 2)
    }

    @Test("Sin peso conocido se pide elegirlo")
    func swapWithoutWeight() {
        var watch = copy(of: session())
        let r7 = watch.replaceExercise("bench", with: WatchSwap(key: "machine", name: "Máquina", weight: nil, reps: 10))
        #expect(r7 != nil)
        #expect(watch.display.needsWeight == true)
    }

    @Test("«Otra serie» y «Saltar» sin iPhone llegan con la siguiente serie")
    func addedAndSkipped() throws {
        var phone = session()
        var watch = copy(of: phone)
        let r8 = watch.addSet(to: "row")
        #expect(r8 != nil)
        watch.skipExercise("bench")
        let r9 = watch.complete(source: .manual, at: day)
        let done = try #require(r9)
        try receive(try #require(watch.item(for: done.ref)), on: &phone)
        #expect(phone.exercise("row")?.sets.count == 3)
        #expect(Set(phone.skipped.map(\.slot)) == ["bench"])
    }

    @Test("El iPhone cambió ese ejercicio mientras tanto: la serie del reloj se guarda aparte, con su nombre")
    func bothChanged() throws {
        var phone = session()
        var watch = copy(of: phone)
        let sets = phone.exercises[0].sets
        let r10 = phone.replaceExercise("bench", with: "dips", name: "Fondos", sets: sets, scope: .today, reason: .busy)
        #expect(r10 != nil)
        for minute in 0..<2 {
            let r11 = watch.complete(source: .manual, at: day.addingTimeInterval(Double(minute) * 60))
            let done = try #require(r11)
            watch.endRest()
            try receive(try #require(watch.item(for: done.ref)), on: &phone)
        }
        #expect(phone.exercises.first?.exerciseID == "dips")
        #expect(phone.logs.map(\.exerciseID) == ["bench", "bench"])
        #expect(phone.exercises.count { $0.exerciseID == "bench" } == 1)
    }

    @Test("Pausar detiene el descanso: al seguir falta lo mismo")
    func pausedRest() throws {
        var watch = copy(of: session())
        _ = watch.complete(source: .manual, at: day)
        let end = try #require(watch.rest?.endsAt)
        let paused = day.addingTimeInterval(20), back = day.addingTimeInterval(500)
        let r12 = watch.pause(at: paused)
        #expect(r12)
        let r13 = watch.endRestIfDone(at: back)
        #expect(!r13, "En pausa el descanso no se acaba")
        let r14 = watch.resume(at: back)
        #expect(r14)
        #expect(abs(try #require(watch.rest?.endsAt).timeIntervalSince(back) - end.timeIntervalSince(paused)) < 0.01)
    }

    @Test("Deshacer un ejercicio saltado lo regresa y no quita ninguna serie")
    func unskip() throws {
        var watch = copy(of: session())
        _ = watch.complete(source: .manual, at: day)
        watch.skipExercise("bench")
        #expect(watch.display.exerciseID == "row")
        let r15 = watch.unskipExercise("bench")
        #expect(r15)
        #expect(watch.display.exerciseID == "bench")
        #expect(watch.session.logs.count == 1)
    }

    @Test("En un drop, las reps corregidas son las del último tramo")
    func dropCorrection() {
        let log = SetLog(ref: SetRef(slot: "bench", index: 0), exerciseID: "bench", kind: .drop, side: .both,
                         performance: SetPerformance(weight: 34, reps: 10), source: .manual,
                         dropSegments: [SetPerformance(weight: 26, reps: 8), SetPerformance(weight: 18, reps: 8)], completedAt: day)
        #expect(log.correctingLastDrop(reps: 5)?.map(\.reps) == [8, 5])
    }

    @Test("Un iPhone o un reloj de antes entiende los mensajes con datos nuevos")
    func oldMessages() throws {
        let undo = try JSONEncoder().encode(WatchAction.undo(ref: nil, skippedSlot: "bench"))
        #expect(String(decoding: undo, as: UTF8.self).contains("undo"))
        #expect(try JSONDecoder().decode(WatchAction.self, from: Data(#"{"undo":{}}"#.utf8)) == .undo(ref: nil))
        #expect(try JSONDecoder().decode(WatchAction.self, from: Data(#"{"discard":{}}"#.utf8)) == .discard())
        #expect(try JSONDecoder().decode(WatchAction.self, from: Data(#"{"setWeight":{"_0":20}}"#.utf8)) == .setWeight(20))
    }

    @Test("La carátula: en pausa nada cuenta, y una rutina de otro día no es «Hoy toca»")
    func glance() {
        var watch = copy(of: session())
        _ = watch.complete(source: .manual, at: day)
        _ = watch.pause(at: day.addingTimeInterval(10))
        var glance = WatchGlance(updatedAt: day, session: .init(routineName: "R", display: watch.display, phoneLeads: false))
        let moments = glance.moments(from: day.addingTimeInterval(30))
        #expect(moments.count == 1)
        if case .paused = moments[0].kind {} else { Issue.record("debía decir en pausa") }
        #expect(glance.refresh(after: day) == day.addingTimeInterval(WatchGlance.staleSession))
        glance.session = nil
        let thursday = WatchGlance.Routine(name: "Pierna A", trainingType: "pierna", day: day.addingTimeInterval(2 * 86_400), exerciseCount: 5, setCount: 15)
        #expect(glance.isUpcoming(thursday, on: day))
        #expect(!glance.isUpcoming(thursday, on: day.addingTimeInterval(2 * 86_400)))
    }
}
