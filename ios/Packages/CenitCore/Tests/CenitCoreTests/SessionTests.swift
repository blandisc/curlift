import Foundation
import Testing
@testable import CenitCore

@Suite("Sesión: pasos, siguiente paso y acciones")
struct SessionTests {
    @Test func manualIdentitySurvivesRetimingAndReload() throws {
        let now = Date.now
        var session = WorkoutSession(routineName: "Libre", exercises: [], startedAt: now)
        let old = try JSONEncoder().encode(session)
        #expect(try JSONDecoder().decode(WorkoutSession.self, from: old).manualHealthID == nil)
        let id = UUID()
        session.manualHealthID = id
        let moved = session.retimed(start: now.addingTimeInterval(-3600), end: now)
        let data = try JSONEncoder().encode(moved)
        #expect(try JSONDecoder().decode(WorkoutSession.self, from: data).manualHealthID == id)
    }

    @Test("Cada anuncio coincide con Hecha, incluso al editar las reps o quitar un compañero")
    func supersetPreview() throws {
        for counts in [[2, 2], [3, 1], [1, 3], [3, 2, 1]] {
            for remove in [false, true] {
                let group = counts.enumerated().map { i, n in
                    SessionExercise(exerciseID: "e\(i)", name: "E\(i)",
                                    sets: Array(repeating: .work(20, reps: 12), count: n), supersetGroup: 1)
                }
                let end = SessionExercise(exerciseID: "out", name: "Fondos", sets: [.work(10, reps: 8)])
                var session = WorkoutSession(routineName: "Test", exercises: group + [end], startedAt: .now)
                if remove { session.removeExercise("e1") }
                let order = session.steps
                for (index, ref) in order.enumerated() {
                    #expect(session.current == ref)
                    let entry = SetEntry(weight: 20, reps: 4)
                    let preview = session.nextStep(for: entry)
                    let logged = session.logCurrent(entry, at: .now)
                    let result = try #require(logged)
                    #expect(preview == result.next)
                    let following = order.dropFirst(index + 1).first
                    #expect(session.current == following)
                    switch preview {
                    case .supersetNoRest(let then):
                        #expect(then.ref == following)
                        #expect(then.ref.index == ref.index && then.ref.slot != "out")
                    case .rest(let plan, let then):
                        #expect(then.ref == following)
                        #expect(then.ref.index > ref.index || then.ref.slot == "out")
                        #expect((plan.displaySeconds ?? 0) > 0)
                    case .finish: #expect(following == nil)
                    case .dropNoRest: Issue.record("No hay drops")
                    }
                }
            }
        }
    }

    @Test("Orden con superserie: calentamiento primero y rondas A1, B1, A2…")
    func steps() {
        let session = Fixture.session()
        let steps = session.steps
        #expect(steps.count == 21)
        #expect(steps.prefix(6).allSatisfy { $0.slot == "bench" })
        #expect(steps[9...14].map(\.slot) == ["lateral", "face-pull", "lateral", "face-pull", "lateral", "face-pull"])
        #expect(session.blocks.count == 5)
        #expect(session.progress == SessionProgress(done: 0, total: 21))
    }

    @Test("Posición: ejercicio n de m · serie i de k, y progreso 6 de 21")
    func position() {
        var session = Fixture.session()
        #expect(session.position == SessionPosition(block: 1, blockCount: 5, isSuperset: false, set: 1, setCount: 6,
                                                    workingSet: nil, workingSetCount: 4))
        Fixture.complete(&session, count: 6)
        #expect(session.progress.done == 6)
        #expect(session.progress.total == 21)
        #expect(session.current == SetRef(slot: "incline-db", index: 0))
        #expect(session.position?.block == 2)
        Fixture.complete(&session, count: 4)
        #expect(session.position == SessionPosition(block: 3, blockCount: 5, isSuperset: true, set: 1, setCount: 3,
                                                    workingSet: 1, workingSetCount: 3))
        #expect(session.status(of: SetRef(slot: "bench", index: 0)) == .done)
        #expect(session.status(of: SetRef(slot: "face-pull", index: 0)) == .current)
        #expect(session.status(of: SetRef(slot: "dips", index: 0)) == .pending)
    }

    @Test("Siguiente paso: descansas y haces la serie, o pasas al siguiente ejercicio")
    func nextStepRest() {
        var session = Fixture.session()
        #expect(session.nextStep == .rest(.timer(seconds: 60, category: .warmup),
                                          then: .set(SetRef(slot: "bench", index: 1), number: 2, count: 2, kind: .warmup)))
        Fixture.complete(&session, count: 2)
        #expect(session.nextStep == .rest(.timer(seconds: 120, category: .work),
                                          then: .set(SetRef(slot: "bench", index: 3), number: 2, count: 4, kind: .normal)))
        Fixture.complete(&session, count: 3)
        #expect(session.nextStep == .rest(.timer(seconds: 120, category: .work),
                                          then: .exercise(SetRef(slot: "incline-db", index: 0), exerciseID: "incline-db", name: "Press inclinado")))
    }

    @Test("Superserie: de A a B sin descanso; al cerrar la ronda sí se descansa")
    func superset() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 9)
        #expect(session.current == SetRef(slot: "lateral", index: 0))
        let next = Upcoming.exercise(SetRef(slot: "face-pull", index: 0), exerciseID: "face-pull", name: "Face pull")
        #expect(session.nextStep == .supersetNoRest(next: next))
        let outcome = session.logCurrent(.target(.work(12, reps: 15)), at: Fixture.at(30))
        #expect(outcome?.next == .supersetNoRest(next: next))
        guard case .rest(_, let then) = session.nextStep else { Issue.record("debía descansar"); return }
        #expect(then.ref == SetRef(slot: "lateral", index: 1))
        Fixture.complete(&session, count: 4)
        #expect(session.current == SetRef(slot: "face-pull", index: 2))
        guard case .rest(_, .exercise(_, let id, _)) = session.nextStep else { Issue.record("debía descansar"); return }
        #expect(id == "dips")
    }

    @Test("Drop: los tramos van sin descanso y la serie sigue abierta hasta el último")
    func drop() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 20)
        let ref = SetRef(slot: "triceps", index: 2)
        #expect(session.current == ref)
        #expect(session.nextStep == .dropNoRest(weight: 15))
        let first = session.logCurrent(SetEntry(weight: 25, reps: 12), at: Fixture.at(60))
        #expect(first?.log == nil)
        #expect(first?.next == .dropNoRest(weight: 15))
        #expect(session.current == ref)
        #expect(session.status(of: ref) == .current)
        #expect(session.progress.done == 20)
        #expect(session.currentSegment == 1)
        #expect(session.currentWeight == 15)
        let last = session.logCurrent(SetEntry(weight: 15, reps: 9), at: Fixture.at(61))
        #expect(last?.log?.dropSegments == [SetPerformance(weight: 15, reps: 9)])
        #expect(last?.next == .finish)
        #expect(session.current == nil)
        #expect(session.log(ref)?.volume == 435.0)
    }

    @Test("Recibir un drop completo reemplaza el parcial una sola vez, con sus pesos y repeticiones reales")
    func completedDrop() throws {
        var session = Fixture.session()
        Fixture.complete(&session, count: 20)
        _ = session.logCurrent(SetEntry(weight: 25, reps: 12), at: Fixture.at(60))
        var log = try #require(session.inProgress)
        log.dropSegments = [SetPerformance(weight: 15, reps: 9)]
        let saved = session.logCompleted(log)
        let duplicate = session.logCompleted(log)
        #expect(saved?.next == .finish)
        #expect(duplicate == nil)
        #expect(session.inProgress == nil && session.logs.count == 21)
        log.importedFromWatch = true
        #expect(session.logs.last == log)
    }

    @Test("La procedencia y la edición sobreviven al reiniciar y se pueden leer sesiones anteriores")
    func watchOriginRoundTrip() throws {
        var session = Fixture.session()
        Fixture.complete(&session, count: 1)
        let first = try #require(session.logs.first)
        let legacy = try JSONEncoder().encode(session)
        #expect(!String(decoding: legacy, as: UTF8.self).contains("importedFromWatch"))
        let oldSession = try JSONDecoder().decode(WorkoutSession.self, from: legacy)
        #expect(oldSession.logs.first?.importedFromWatch == nil)
        #expect(oldSession.logs.first?.phoneEditedAt == nil)
        session.markWatchImport()
        session.editLog(first.ref, phoneEditedAt: Fixture.at(700))
        let stored = try JSONEncoder().encode(session)
        let restored = try JSONDecoder().decode(WorkoutSession.self, from: stored)
        #expect(restored.logs.first?.importedFromWatch == true)
        #expect(restored.logs.first?.phoneEditedAt == Fixture.at(700))
    }

    @Test("Un drop a medias se puede cerrar o deshacer")
    func dropPartial() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 20)
        session.logCurrent(SetEntry(weight: 25, reps: 12), at: Fixture.at(60))
        session.undoLast()
        #expect(session.inProgress == nil)
        session.logCurrent(SetEntry(weight: 25, reps: 12), at: Fixture.at(60))
        session.finishCurrentDrop()
        #expect(session.log(SetRef(slot: "triceps", index: 2))?.dropSegments == [])
        #expect(session.current == nil)
    }

    @Test("Cada serie registrada guarda su origen")
    func repSource() {
        var session = Fixture.session()
        session.logCurrent(SetEntry(weight: 60, reps: 10, source: .watchConfirmed), at: Fixture.at(1))
        #expect(session.logs[0].source == .watchConfirmed)
        session.editLog(SetRef(slot: "bench", index: 0), performance: SetPerformance(weight: 60, reps: 9), source: .watchCorrected)
        #expect(session.logs[0].source == .watchCorrected)
        #expect(session.logs[0].performance.reps == 9)
    }

    @Test("Serie extra igual a la última")
    func extraSet() {
        var session = Fixture.session()
        let ref = session.addSet(to: "incline-db")
        #expect(ref == SetRef(slot: "incline-db", index: 3))
        #expect(session.spec(ref!) == .work(34, reps: 10))
        #expect(session.progress.total == 22)
    }

    @Test("Reemplazar antes de empezar: mismo lugar, otro ejercicio, y queda el alcance")
    func replaceBeforeStarting() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 6)
        let slot = session.replaceExercise("incline-db", with: "incline-machine", name: "Press inclinado en máquina",
                                           sets: Array(repeating: .work(60, reps: 10), count: 3), scope: .always, reason: .busy)
        #expect(slot == "incline-db")
        #expect(session.exercise("incline-db")?.exerciseID == "incline-machine")
        #expect(session.exercise("incline-db")?.replacedExerciseID == "incline-db")
        #expect(session.current == SetRef(slot: "incline-db", index: 0))
        #expect(session.replacements.first?.scope == .always)
        #expect(session.replacements.first?.reason == .busy)
        session.logCurrent(.target(.work(60, reps: 10)), at: Fixture.at(20))
        #expect(session.logs.last?.exerciseID == "incline-machine")
    }

    @Test("Reemplazar a medias: lo hecho se queda con el original y lo que falta pasa al nuevo")
    func replaceMidway() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 3)
        let slot = session.replaceExercise("bench", with: "bench-machine", name: "Press en máquina", scope: .today)
        #expect(slot == "bench-machine")
        #expect(session.exercise("bench")?.sets.count == 3)
        #expect(session.exercise("bench-machine")?.sets.count == 3)
        #expect(session.exercises.map(\.id).prefix(2) == ["bench", "bench-machine"])
        #expect(session.current == SetRef(slot: "bench-machine", index: 0))
        #expect(session.progress == SessionProgress(done: 3, total: 21))
        #expect(session.logs.allSatisfy { $0.exerciseID == "bench" })
    }

    @Test("Empezar desde otro ejercicio y, al acabarlo, retomar lo de antes primero (SA-W, 13 dic 2026)")
    func startElsewhere() {
        var session = Fixture.session()
        let started = session.start(fromExercise: "dips")
        #expect(started)
        #expect(session.current == SetRef(slot: "dips", index: 0))
        Fixture.complete(&session, count: 3)
        #expect(session.current == SetRef(slot: "bench", index: 0))
        let again = session.start(fromExercise: "dips")
        #expect(!again)
    }

    @Test("Quitar el ejercicio actual pasa al siguiente")
    func remove() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 7)
        session.removeExercise("incline-db")
        #expect(session.current == SetRef(slot: "lateral", index: 0))
        #expect(session.progress == SessionProgress(done: 6, total: 18))
    }

    @Test("Saltar una serie o un ejercicio lo saca del total")
    func skip() {
        var session = Fixture.session()
        session.skipCurrent()
        #expect(session.status(of: SetRef(slot: "bench", index: 0)) == .skipped)
        #expect(session.current == SetRef(slot: "bench", index: 1))
        session.skipExercise("dips")
        #expect(session.progress == SessionProgress(done: 0, total: 17))
    }

    @Test("Deshacer vuelve a poner la serie como actual")
    func undo() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 2)
        let undone = session.undoLast()
        #expect(undone == SetRef(slot: "bench", index: 1))
        #expect(session.current == SetRef(slot: "bench", index: 1))
        #expect(session.progress.done == 1)
    }

    @Test("Cambiar el descanso de este ejercicio cambia el siguiente paso")
    func restFromSheet() {
        var session = Fixture.session()
        session.setRest(.fixed(seconds: 90), scope: .thisExercise)
        guard case .rest(let plan, _) = session.nextStep else { Issue.record("debía descansar"); return }
        #expect(plan == .timer(seconds: 90, category: .warmup))
        #expect(session.restPreferences.byExercise["bench"] == .fixed(seconds: 90))
    }

    @Test("Terminar antes: lo que falta queda como no hecho")
    func finishEarly() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 9)
        session.finish(at: Fixture.at(41))
        #expect(session.endedEarly)
        #expect(session.current == nil)
        #expect(session.nextStep == .finish)
        let late = session.logCurrent(.target(.work(1, reps: 1)), at: Fixture.at(42))
        #expect(late == nil)
        let summary = session.summary()
        #expect(summary.endedEarly)
        #expect(summary.workingSetsDone == 7)
        #expect(summary.workingSetsPlanned == 19)
        #expect(!summary.countsAsCompleted)
        let triceps = summary.exercises.first { $0.slot == "triceps" }!
        #expect(triceps.isUndone)
        #expect(triceps.sets.allSatisfy { $0.status == .pending })
        #expect(summary.duration == 41 * 60)
    }

    @Test("Terminar con todo hecho no es terminar antes")
    func finishComplete() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 21)
        session.finish(at: Fixture.at(50))
        #expect(!session.endedEarly)
    }

    @Test("Después del drop completo: con esta terminas")
    func nextAfterWholeDrop() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 20)
        #expect(session.spec(session.current!)?.kind == .drop)
        #expect(session.nextStep == .dropNoRest(weight: 15))
        #expect(session.nextStepAfterSet == .finish)
    }

    @Test("Lugares duplicados se vuelven únicos")
    func uniqueSlots() {
        let ex = SessionExercise(exerciseID: "curl", name: "Curl", sets: [.work(10, reps: 10)])
        let session = WorkoutSession(routineName: "R", exercises: [ex, ex], startedAt: Fixture.start)
        #expect(session.exercises.map(\.id) == ["curl", "curl-2"])
    }

    @Test("El peso anotado sigue en las pendientes planeadas igual; la pirámide y el calentamiento no cambian")
    func carryWeight() {
        let ex = SessionExercise(exerciseID: "squat", name: "Sentadilla",
                                 sets: [.warmup(0, reps: 5), .work(0, reps: 10), .work(0, reps: 10), .work(5, reps: 8)])
        var session = WorkoutSession(routineName: "R", exercises: [ex], startedAt: Fixture.start)
        session.logCurrent(SetEntry(weight: 0, reps: 5), at: Fixture.start)
        let warmupCarried = session.carryWeight(from: SetRef(slot: "squat", index: 0))
        #expect(!warmupCarried)
        session.logCurrent(SetEntry(weight: 12.5, reps: 10), at: Fixture.start)
        let carried = session.carryWeight(from: SetRef(slot: "squat", index: 1))
        #expect(carried)
        let sets = session.exercises[0].sets
        #expect(sets.map(\.weight) == [0, 0, 12.5, 5])
        // Igual a lo planeado: no hay nada que llevar.
        session.logCurrent(SetEntry(weight: 12.5, reps: 10), at: Fixture.start)
        let sameCarried = session.carryWeight(from: SetRef(slot: "squat", index: 2))
        #expect(!sameCarried)
    }

    @Test("La primera vez de un ejercicio no hay récord contra la serie 1 de hoy")
    func noRecordFirstTime() {
        let ex = SessionExercise(exerciseID: "squat", name: "Sentadilla", sets: [.work(12.5, reps: 10), .work(12.5, reps: 10)])
        var fresh = WorkoutSession(routineName: "R", exercises: [ex], startedAt: Fixture.start)
        fresh.logCurrent(SetEntry(weight: 12.5, reps: 8), at: Fixture.start)
        fresh.logCurrent(SetEntry(weight: 12.5, reps: 10), at: Fixture.start)
        #expect(fresh.records.isEmpty)
        var known = WorkoutSession(routineName: "R", exercises: [ex],
                                   history: RecordBook(history: ["squat": [SetPerformance(weight: 10, reps: 10)]]), startedAt: Fixture.start)
        known.logCurrent(SetEntry(weight: 12.5, reps: 10), at: Fixture.start)
        #expect(!known.records.isEmpty)
    }

    @Test("Superserie con el siguiente, solo hoy: une el ejercicio con el que sigue")
    func supersetWithNext() {
        var session = Fixture.session()
        let first = session.exercises[0].id
        let second = session.exercises[1].id
        #expect(session.nextOutsideSuperset(after: first)?.id == second)
        session.supersetWithNext(first)
        #expect(session.exercises[0].supersetGroup != nil)
        #expect(session.exercises[0].supersetGroup == session.exercises[1].supersetGroup)
        #expect(session.blocks.count == 4)
    }

    @Test("La última serie de trabajo de un ejercicio es donde se pregunta por el ejercicio entero")
    func lastWorkingSet() {
        var session = Fixture.session()
        let slot = session.exercises[1].id
        #expect(!session.isLastWorkingSet(SetRef(slot: slot, index: 0)))
        // Press banca entero (6) y dos de las tres de press inclinado: la que queda es la última.
        Fixture.complete(&session, count: 8)
        #expect(session.current == SetRef(slot: slot, index: 2))
        #expect(session.isLastWorkingSet(SetRef(slot: slot, index: 2)))
    }

    @Test("SA-W: A → C → B; al acabar el que elegiste vuelve el primero pendiente, no el que seguía")
    func eligeOtroYVuelve() {
        let a = SessionExercise(exerciseID: "a", name: "A", sets: [.work(10, reps: 10), .work(10, reps: 10)])
        let b = SessionExercise(exerciseID: "b", name: "B", sets: [.work(10, reps: 10)])
        let c = SessionExercise(exerciseID: "c", name: "C", sets: [.work(10, reps: 10)])
        let d = SessionExercise(exerciseID: "d", name: "D", sets: [.work(10, reps: 10)])
        var session = WorkoutSession(routineName: "R", exercises: [a, b, c, d], startedAt: Fixture.start)
        session.logCurrent(SetEntry(weight: 10, reps: 10), at: Fixture.start)
        session.logCurrent(SetEntry(weight: 10, reps: 10), at: Fixture.start)
        #expect(session.current?.slot == "b")
        let started = session.start(fromExercise: "c")
        #expect(started)
        #expect(session.current?.slot == "c")
        session.logCurrent(SetEntry(weight: 10, reps: 10), at: Fixture.start)
        #expect(session.current?.slot == "b", "Vuelve B, no D")
        // A dejado a medias: también vuelve primero.
        var half = WorkoutSession(routineName: "R", exercises: [a, b, c, d], startedAt: Fixture.start)
        half.logCurrent(SetEntry(weight: 10, reps: 10), at: Fixture.start)
        half.jump(to: "c")
        half.logCurrent(SetEntry(weight: 10, reps: 10), at: Fixture.start)
        #expect(half.current == SetRef(slot: "a", index: 1), "A, que quedó a medias, vuelve primero")
    }

    @Test("Lo que anuncia el descanso es lo que pone la tarjeta: al acabar el que elegiste, los dos dicen A")
    func descansoYTarjetaDicenLoMismo() {
        let sets = [SetSpec.work(10, reps: 10)]
        var session = WorkoutSession(routineName: "R", exercises: ["a", "b", "c"].map { SessionExercise(exerciseID: $0, name: $0, sets: sets) },
                                     startedAt: Fixture.start)
        let started = session.start(fromExercise: "b")
        #expect(started)
        let ref = session.current
        #expect(ref.flatMap { session.following($0) }?.slot == "a")
        session.logCurrent(SetEntry(weight: 10, reps: 10), at: Fixture.start)
        #expect(session.current?.slot == "a")
    }

    @Test("Una serie del reloj que llega tarde entra a la sesión guardada una sola vez")
    func serieTardia() {
        var session = WorkoutSession(routineName: "R", exercises: [SessionExercise(exerciseID: "a", name: "A", sets: [.work(10, reps: 10), .work(10, reps: 10)])],
                                     startedAt: Fixture.start)
        session.logCurrent(SetEntry(weight: 10, reps: 10), at: Fixture.start)
        session.finish(at: Fixture.start.addingTimeInterval(60))
        let late = SetLog(ref: SetRef(slot: "a", index: 1), exerciseID: "a", kind: .normal, side: .both,
                          performance: SetPerformance(weight: 12, reps: 8), completedAt: Fixture.start.addingTimeInterval(50))
        let first = session.addLateLog(late), again = session.addLateLog(late)
        #expect(first && !again && session.logs.count == 2 && session.log(late.ref)?.performance.weight == 12)
    }
}
