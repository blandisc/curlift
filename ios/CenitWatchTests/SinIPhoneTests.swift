import Testing
import Foundation
import CenitCore
import HealthKit
import CenitMotion
import CenitDesign
@testable import CenitWatch

/// Lo que se toca mientras el iPhone ya no contesta cuenta en el reloj. Van en la suite serializada de los flujos.
extension WatchFlowTests {
    /// El reloj cree que el iPhone manda (`mirrored`), pero nada llega: aquí no hay sesión reflejada ni WatchConnectivity.
    private func mirrored(_ workout: OfflineWorkout) {
        emptyQueue()
        manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil, mirrored: true, replica: workout)
        manager.primaryChanged(at: .distantPast)
    }

    private func settle(_ done: () -> Bool) async throws {
        for _ in 0..<60 where !done() { try await Task.sleep(for: .milliseconds(100)) }
    }

    private func free(_ now: Date) -> OfflineWorkout {
        let choices = WatchConnector.withBasics([])
        return OfflineWorkout(freeNamed: WatchText.free, choices: choices, unit: .kilograms, startedAt: now.addingTimeInterval(-60))
    }

    @Test("Sin que conteste el iPhone, elegir un ejercicio en Libre lo abre en el reloj", arguments: [false, true])
    func freeExerciseIsNotLost(silent: Bool) async throws {
        manager.losesMessages = silent
        defer { manager.losesMessages = false }
        let now = Date.now
        mirrored(free(now))
        #expect(manager.currentState?.display?.phase == .choosing)
        manager.addExercise("squat")
        try await settle { manager.offline?.session.exercises.isEmpty == false }
        #expect(manager.offline?.session.exercises.map(\.exerciseID) == ["squat"])
        #expect(manager.currentState?.display?.phase == .working)
    }

    @Test("Sin que conteste el iPhone, cambiar de ejercicio, otra serie y saltar cuentan en el reloj", arguments: [false, true])
    func planTapsAreNotLost(silent: Bool) async throws {
        manager.losesMessages = silent
        defer { manager.losesMessages = false }
        let now = Date.now
        let base = workout(now)
        let second = try #require(base.session.exercises.dropFirst().first)
        mirrored(base)
        manager.startExercise(second.id)
        try await settle { manager.offline != nil }
        #expect(manager.currentSlot == second.id)

        mirrored(base)
        let slot = try #require(manager.currentSlot)
        let before = try #require(base.session.exercise(slot)?.sets.count)
        manager.addSet()
        try await settle { manager.offline != nil }
        #expect(manager.offline?.session.exercise(slot)?.sets.count == before + 1)

        mirrored(base)
        manager.skipExercise()
        try await settle { manager.offline != nil }
        #expect(manager.currentSlot == second.id)
    }

    @Test("Descartado en el iPhone con la app del reloj cerrada: al abrirla no se ofrece seguirlo, aunque watchOS la cerrara antes")
    func lateEndSurvives() throws {
        emptyQueue()
        let now = Date.now
        var left = workout(now)
        left.complete(source: .manual, at: now.addingTimeInterval(-120))
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        manager.sessionEnded(saved: false, workout: left.workoutID, endedAt: nil)
        #expect(UserDefaults.standard.data(forKey: WorkoutManager.lateEndKey) != nil)
        manager.forgetLateEnd()
        manager.loadDemoLeftover(WorkoutManager.Recovery(replica: left, tookOver: false, startedAlone: false))
        manager.settleLateEnd()
        #expect(manager.leftover == nil)
        #expect(UserDefaults.standard.data(forKey: WorkoutManager.lateEndKey) == nil)
    }

    @Test("El iPhone contestó tarde con lo mismo que ya se tocó: no queda dos veces")
    func lateAnswerDoesNotDuplicate() async throws {
        let now = Date.now
        let base = free(now)
        mirrored(base)
        manager.addExercise("squat")
        try await settle { manager.offline?.session.exercises.isEmpty == false }
        var theirs = WorkoutSession(routineID: "", routineName: WatchText.free, exercises: [], startedAt: base.startedAt)
        theirs.addExercise(try #require(manager.offline?.session.exercises.first.map {
            SessionExercise(exerciseID: $0.exerciseID, name: $0.name, sets: $0.sets)
        }))
        let snapshot = WatchSessionSnapshot(routineKey: base.routineKey, trainingType: "full", unit: .kilograms, session: theirs, lastTimes: [:], rest: nil, zones: nil)
        var state = WorkoutManager.state(of: OfflineWorkout(snapshot: snapshot))
        state.snapshot = snapshot
        manager.receiveFromPhone([try WatchMessage.state(state).encoded()])
        #expect((manager.offline ?? manager.replica)?.session.exercises.count == 1)
    }

    @Test("Otra app tomó el entrenamiento y lo descartas en el iPhone: el reloj lo cierra y quita de Salud la parte que guardó", arguments: [false, true])
    func discardAfterAnotherApp(appClosed: Bool) async throws {
        let now = Date.now
        var base = workout(now)
        base.complete(source: .manual, at: now.addingTimeInterval(-60))
        let part = UUID()
        var removed: [UUID] = []
        let before = manager.removePart
        manager.removePart = { removed.append($0) }
        defer { manager.removePart = before; WorkoutManager.cutParts = [] }
        mirrored(base)
        await manager.healthEnded(at: now)
        #expect(manager.phase == .running, "La sesión sigue sin Salud")
        // Otro de Cénit pegado en hora, con la misma rutina: no se toca.
        let neighbor = WorkoutManager.CutPart(workout: WatchWorkoutID(startedAt: base.startedAt.addingTimeInterval(1), routineKey: base.routineKey), id: UUID())
        let second = UUID()
        WorkoutManager.cutParts = [.init(workout: base.workoutID, id: part), neighbor, .init(workout: base.workoutID, id: second)]
        if appClosed {
            manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
            manager.loadDemoExtras(phase: .idle)
            manager.loadDemoLeftover(WorkoutManager.Recovery(replica: base, tookOver: false, startedAlone: false))
        }
        await manager.sessionEnded(saved: false, workout: base.workoutID, endedAt: nil)?.value
        try await settle { removed.count == 2 }
        #expect(removed == [part, second])
        #expect(WorkoutManager.cutParts == [neighbor])
        // Otro aviso del mismo descarte no vuelve a intentar: si Salud no dejó, se queda.
        await manager.sessionEnded(saved: false, workout: base.workoutID, endedAt: nil)?.value
        manager.settleLateEnd()
        try await Task.sleep(for: .milliseconds(200))
        #expect(removed == [part, second])
        #expect(manager.phase == .idle && manager.leftover == nil && manager.offline == nil)
        manager.dismissOutcome()
    }

    @Test("Agregas una serie sin iPhone y luego lo descartas en él: el reloj lo cierra, no lo guarda", arguments: [false, true])
    func planChangeDoesNotSaveADiscard(newSet: Bool) async throws {
        manager.losesMessages = true
        defer { manager.losesMessages = false; emptyQueue(); manager.dismissOutcome() }
        let now = Date.now
        var phone = workout(now)
        phone.complete(source: .manual, at: now.addingTimeInterval(-60))
        let snapshot = WatchSessionSnapshot(routineKey: phone.routineKey, trainingType: "empuje", unit: .kilograms, session: phone.session,
                                            lastTimes: [:], rest: nil, zones: nil)
        let base = OfflineWorkout(snapshot: snapshot)
        mirrored(base)
        manager.addSet()
        try await settle { manager.offline != nil }
        if newSet {
            manager.skipRest()
            manager.completeManually()
        }
        var state = WorkoutManager.state(of: base)
        state.snapshot = snapshot
        manager.receiveFromPhone([try WatchMessage.state(state).encoded()])
        if newSet { #expect(manager.prompt != nil, "«¿Cuántas reps?» sigue abierta") } else {
            #expect(queue.items.contains { base.workoutID.owns($0) && $0.setLog != nil }, "El cambio va en la cola")
        }
        await manager.sessionEnded(saved: false, workout: base.workoutID, endedAt: nil)?.value
        // Lo hecho en el reloj que el iPhone no vio nunca se tira; un cambio de plan, sí.
        #expect((manager.finishedSummary != nil) == newSet)
        #expect((manager.outcome == .discardedOnPhone) == !newSet)
    }

    @Test("El descarte llega sin nada a medias en el reloj, o con otro entrenamiento corriendo: también quita su parte", arguments: [false, true])
    func lateDiscardRemovesThePart(training: Bool) async throws {
        let now = Date.now
        let old = WatchWorkoutID(startedAt: now.addingTimeInterval(-3600), routineKey: "vieja")
        let part = UUID()
        var removed: [UUID] = []
        let before = manager.removePart
        manager.removePart = { removed.append($0) }
        defer { manager.removePart = before; WorkoutManager.cutParts = []; manager.forgetLateEnd(); UserDefaults.standard.removeObject(forKey: WorkoutManager.lateEndKey) }
        if training { mirrored(workout(now)) } else {
            emptyQueue()
            manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
            manager.loadDemoExtras(phase: .idle)
        }
        WorkoutManager.cutParts = [.init(workout: old, id: part)]
        await manager.sessionEnded(saved: false, workout: old, endedAt: nil)?.value
        try await settle { !removed.isEmpty }
        #expect(removed == [part])
        #expect(manager.phase == (training ? .running : .idle), "El que está corriendo no se toca")
    }

    @Test("El reloj reconoce como suyo lo que él guarda en Salud")
    func knowsItsOwnWorkouts() {
        #expect(WatchHealthPolicy.mayTouch(sourceBundle: HKSource.default().bundleIdentifier, ownBundle: WatchHealthEditor.ownSource, isStrength: true))
        #expect(!WatchHealthPolicy.mayTouch(sourceBundle: "com.apple.health", ownBundle: WatchHealthEditor.ownSource, isStrength: true))
    }

    @Test("Si lo guardas, la parte que ya estaba en Salud se queda")
    func savedKeepsThePart() async throws {
        let now = Date.now
        var base = workout(now)
        base.complete(source: .manual, at: now.addingTimeInterval(-60))
        var removed: [UUID] = []
        let before = manager.removePart
        manager.removePart = { removed.append($0) }
        defer { manager.removePart = before; WorkoutManager.cutParts = [] }
        mirrored(base)
        await manager.healthEnded(at: now)
        WorkoutManager.cutParts = [.init(workout: base.workoutID, id: UUID())]
        await manager.sessionEnded(saved: true, workout: base.workoutID, endedAt: now)?.value
        try await Task.sleep(for: .milliseconds(200))
        #expect(removed.isEmpty)
        #expect(WorkoutManager.cutParts.isEmpty)
        manager.dismissOutcome()
    }

    @Test("El iPhone pide reconectar y el reloj ya no mide: no abre ningún entrenamiento")
    func mirrorRequestNeverStarts() async throws {
        let base = workout(.now)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        manager.receiveFromPhone([try WatchMessage.mirrorRequested(workout: base.workoutID).encoded()])
        try await Task.sleep(for: .milliseconds(200))
        #expect(manager.phase == .idle)
        mirrored(base)
        await manager.healthEnded(at: .now)
        #expect(!manager.canMirror(base.workoutID), "Otra app mide: Curlift no se mete")
    }

    @Test("Mientras el iPhone no contesta, la pantalla lo dice")
    func waitingIsSaid() async throws {
        manager.losesMessages = true
        defer { manager.losesMessages = false }
        let base = workout(.now)
        mirrored(base)
        manager.loadDemoExtras()
        manager.addSet()
        try await settle { manager.waitsForPhone }
        #expect(manager.waitsForPhone && manager.notice(at: .now) == .unreachable)
        try await settle { manager.offline != nil }
        #expect(!manager.waitsForPhone)
    }

    @Test("Sin que conteste el iPhone, «Pausar» y «Seguir» cuentan en el reloj, y Salud va igual que la pantalla")
    func pauseIsNotLost() async throws {
        manager.losesMessages = true
        defer { manager.losesMessages = false; emptyQueue() }
        let base = workout(.now)
        mirrored(base)
        manager.togglePause()
        try await settle { manager.offline != nil }
        #expect(manager.isPaused && manager.healthPaused)

        var paused = base
        paused.pause(at: .now)
        mirrored(paused)
        #expect(manager.isPaused)
        manager.togglePause()
        try await settle { manager.offline != nil }
        #expect(manager.offline != nil && !manager.isPaused && !manager.healthPaused)

        // Dos toques seguidos: se queda como estaba.
        mirrored(base)
        manager.togglePause()
        manager.togglePause()
        try await settle { manager.offline != nil }
        #expect(manager.offline != nil && !manager.isPaused && !manager.healthPaused)

        // Pausar y marcar enseguida: marcar quita la pausa, también en Salud.
        mirrored(base)
        manager.togglePause()
        #expect(manager.healthPaused)
        manager.completeManually()
        try await settle { manager.offline != nil }
        #expect(manager.offline?.session.logs.count == 1)
        #expect(!manager.isPaused && !manager.healthPaused)
    }

    @Test("Sin que conteste el iPhone, «Deshacer» quita la serie que ya estaba confirmada, y no otra")
    func undoIsNotLost() async throws {
        manager.losesMessages = true
        defer { manager.losesMessages = false; emptyQueue() }
        var base = workout(.now)
        base.complete(source: .manual, at: .now.addingTimeInterval(-120))
        base.complete(source: .manual, at: .now.addingTimeInterval(-10))
        let last = try #require(base.lastLogged)

        mirrored(base)
        manager.undoLast()
        try await settle { manager.offline != nil }
        #expect(manager.offline?.session.logs.count == 1 && manager.offline?.session.log(last) == nil)
        #expect(queue.items.contains { $0.kind == .removed(last) }, "El iPhone se entera al volver")

        // La corrección de la última: «no fue una serie».
        mirrored(base)
        manager.correct(try #require(manager.lastSet), .notASet)
        try await settle { manager.offline != nil }
        #expect(manager.offline?.session.logs.count == 1 && manager.offline?.session.log(last) == nil)

        // Recién marcada, sin confirmar: se quita esa y la anterior se queda.
        var one = workout(.now)
        one.complete(source: .manual, at: .now.addingTimeInterval(-300))
        one.endRest()
        mirrored(one)
        manager.completeManually()
        manager.undoLast()
        try await settle { manager.offline != nil }
        #expect(manager.offline?.session.logs.count == 1)
    }

    @Test("Sin que conteste el iPhone, «Deshacer» regresa el ejercicio saltado", arguments: [false, true])
    func undoSkipIsNotLost(confirmed: Bool) async throws {
        manager.losesMessages = true
        defer { manager.losesMessages = false; emptyQueue() }
        let base = workout(.now)
        let slot = try #require(base.session.exercises.first?.id)
        mirrored(base)
        manager.skipExercise()
        if confirmed {
            // El iPhone sí contestó el salto y luego se calló.
            var skipped = base
            skipped.skipExercise(slot)
            manager.loadDemo(phone: WorkoutManager.state(of: skipped), offline: nil, prompt: nil, heartRate: nil, mirrored: true, replica: skipped)
            #expect(manager.currentSlot != slot)
        }
        manager.undoLast()
        try await settle { manager.offline != nil }
        #expect(manager.offline != nil && manager.currentSlot == slot)
    }

    @Test("Sin que conteste el iPhone, bajar de peso en una serie descendente avanza el tramo")
    func dropStepIsNotLost() async throws {
        manager.losesMessages = true
        defer { manager.losesMessages = false; emptyQueue() }
        let drop = SessionExercise(exerciseID: "bench-press", name: "Press", sets: [
            SetSpec(kind: .drop, weight: 34, reps: 10, dropWeights: [26, 18]), SetSpec(weight: 34, reps: 10)])
        let session = WorkoutSession(routineID: "x", routineName: "X", exercises: [drop], startedAt: .now.addingTimeInterval(-60))
        let base = OfflineWorkout(routine: WatchPlannedRoutine(key: "x", name: "X", trainingType: "empuje", day: .now, session: session, lastTimes: [:]),
                                  unit: .kilograms, startedAt: session.startedAt)
        mirrored(base)
        #expect(manager.currentState?.display?.dropStep == 0)
        manager.completeManually()
        try await settle { manager.offline != nil }
        #expect(manager.currentState?.display?.dropStep == 1)
        #expect(manager.offline?.session.logs.isEmpty == true, "La serie sigue abierta")
        // Ya con la copia, los demás tramos la cierran.
        manager.completeManually()
        manager.completeManually()
        #expect(manager.offline?.session.logs.count == 1)
    }

    @Test("Otra app tomó el entrenamiento antes de que llegara el estado del iPhone: se le dice en cuanto se sabe cuál es, y su parte queda apuntada")
    func cutBeforeTheFirstState() async throws {
        emptyQueue()
        let base = workout(.now)
        var sent: [WatchMessage] = []
        WorkoutManager.onSend = { sent.append($0) }
        manager.losesMessages = true
        defer { WorkoutManager.onSend = nil; manager.losesMessages = false; WorkoutManager.cutParts = []; emptyQueue() }
        WorkoutManager.cutParts = []
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: true)
        let cut = Date.now, part = UUID()
        await manager.healthEnded(at: cut)
        #expect(manager.cutBeforeKnown != nil)
        manager.cutBeforeKnown?.part = part
        let snapshot = WatchSessionSnapshot(routineKey: base.routineKey, trainingType: "empuje", unit: .kilograms, session: base.session,
                                            lastTimes: [:], rest: nil, zones: nil)
        var state = WorkoutManager.state(of: OfflineWorkout(snapshot: snapshot))
        state.snapshot = snapshot
        manager.receiveFromPhone([try WatchMessage.state(state).encoded()])
        let id = try #require(manager.workoutID)
        try await settle { sent.contains(.healthTaken(workout: id, at: cut)) }
        #expect(sent.contains(.healthTaken(workout: id, at: cut)))
        #expect(WorkoutManager.cutParts == [.init(workout: id, id: part)])
        #expect(manager.cutBeforeKnown == nil)
    }

    // MARK: Iguales siempre: mensajes atrasados, repetidos o perdidos con el iPhone al alcance

    /// Lo que manda el iPhone con esa sesión.
    private func phone(_ workout: OfflineWorkout, sentAt: Date? = nil) throws -> Data {
        let snapshot = WatchSessionSnapshot(routineKey: workout.routineKey, trainingType: workout.trainingType, unit: workout.unit,
                                            session: workout.session, lastTimes: [:], rest: workout.rest, zones: nil, restPlan: workout.restPlan)
        var state = WorkoutManager.state(of: OfflineWorkout(snapshot: snapshot))
        state.snapshot = snapshot
        state.sentAt = sentAt
        return try WatchMessage.state(state).encoded()
    }

    /// Termina la prueba sin dejar nada corriendo para la que sigue.
    private func leaveClean() {
        manager.losesMessages = false
        WorkoutManager.onSend = nil
        WorkoutManager.finishRetry = .seconds(5)
        if manager.finishedSummary != nil { manager.saveFinished(effort: nil) }
        manager.dismissOutcome()
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        emptyQueue()
    }

    @Test("Un estado del iPhone que llega después de uno más nuevo no regresa el reloj a la serie de antes")
    func lateStateIsIgnored() throws {
        defer { leaveClean() }
        let now = Date.now
        let before = workout(now)
        var after = before
        after.complete(source: .manual, at: now.addingTimeInterval(-1))
        mirrored(before)
        manager.receiveFromPhone([try phone(after, sentAt: now)])
        #expect(manager.currentState?.display?.phase == .resting)
        manager.receiveFromPhone([try phone(before, sentAt: now.addingTimeInterval(-2))])
        #expect(manager.currentState?.display?.phase == .resting, "Sigue el descanso")
        #expect(manager.replica?.session.logs.count == 1, "Y su copia no pierde la serie")
        // Al iPhone le cambiaron la hora: no es un mensaje atrasado.
        manager.receiveFromPhone([try phone(before, sentAt: now.addingTimeInterval(-3600))])
        #expect(manager.currentState?.display?.phase == .working)
    }

    @Test("Marcas, terminas y el iPhone ya no estaba: el cierre lleva esa serie")
    func finishKeepsTheLastSet() async throws {
        manager.losesMessages = true
        WorkoutManager.finishRetry = .seconds(60)
        defer { leaveClean() }
        var base = workout(.now)
        base.complete(source: .manual, at: .now.addingTimeInterval(-300))
        base.endRest()
        mirrored(base)
        manager.completeManually()
        manager.resolve(try #require(manager.prompt).review)
        await manager.finishWorkout()
        #expect(manager.isFinishing)
        try await settle { manager.offline != nil }
        #expect(manager.offline?.session.logs.count == 2)
        await manager.finishOnWatch()
        guard case .finished(let session)? = queue.items.last(where: { $0.setLog == nil })?.kind else { Issue.record("No salió el fin"); return }
        #expect(session.logs.count == 2, "Si faltara, el iPhone la borraría")
        #expect(manager.finishedSummary?.summary.sets == 2)
    }

    @Test("«Terminar» y nadie contesta: el reloj termina solo, a la hora en que lo confirmaste")
    func finishDoesNotWaitForever() async throws {
        manager.losesMessages = true
        WorkoutManager.finishRetry = .milliseconds(50)
        defer { leaveClean() }
        var base = workout(.now)
        base.complete(source: .manual, at: .now.addingTimeInterval(-300))
        mirrored(base)
        await manager.finishWorkout()
        let asked = try #require(manager.finishRequestedAt)
        try await settle { manager.phase == .idle }
        #expect(manager.finishedSummary != nil && manager.phase == .idle)
        guard case .finished(let session)? = queue.items.last?.kind else { Issue.record("No salió el fin"); return }
        #expect(session.endedAt == asked)
    }

    @Test("El iPhone contesta, pero la serie que marcaste se perdió en el camino: sale por la cola, una vez")
    func lostSetGoesThroughTheQueue() throws {
        manager.losesMessages = true
        defer { leaveClean() }
        let now = Date.now
        let base = workout(now)
        let ref = try #require(base.display.ref)
        mirrored(base)
        manager.completeManually()
        manager.turnCrown(to: 7)
        manager.resolve(try #require(manager.prompt).review)
        manager.receiveFromPhone([try phone(base, sentAt: now)])
        manager.tick(at: now.addingTimeInterval(4))
        #expect(queue.isEmpty, "Todavía puede venir en camino")
        manager.tick(at: now.addingTimeInterval(12))
        manager.tick(at: now.addingTimeInterval(30))
        #expect(queue.items.count == 1)
        #expect(queue.items.last?.ref == ref && queuedSet()?.performance.reps == 7)
        #expect(manager.offline == nil, "Sigue mandando el iPhone")
        var theirs = base
        theirs.complete(reps: 7, source: .manual, at: now)
        manager.receiveFromPhone([try phone(theirs, sentAt: now.addingTimeInterval(1))])
        #expect(manager.unconfirmed.isEmpty)
    }

    @Test("Una corrección que se perdió también sale por la cola, y dice qué tenía el iPhone")
    func lostCorrectionGoesThroughTheQueue() throws {
        manager.losesMessages = true
        defer { leaveClean() }
        let now = Date.now
        var base = workout(now)
        base.complete(source: .manual, at: now.addingTimeInterval(-60))
        base.endRest()
        let log = try #require(base.session.logs.last)
        let before = log.performance
        mirrored(base)
        manager.correct(RepsPrompt(setID: UUID(), ref: log.ref, logged: before.reps, weight: before.weight, setEnd: now, setNumber: 1,
                                   shownAt: now, quality: .notCounted, isManual: true), .corrected(reps: before.reps - 3))
        manager.receiveFromPhone([try phone(base, sentAt: now)])
        manager.tick(at: now.addingTimeInterval(12))
        #expect(queuedSet()?.performance.reps == before.reps - 3)
        #expect(queue.items.last?.baseline == .logged(before))
    }

    @Test("Algo viejo de la cola no cuenta como que el iPhone contestó: el toque no se pierde")
    func oldQueueMailIsNotAnAnswer() async throws {
        manager.losesMessages = true
        defer { leaveClean() }
        let base = workout(.now)
        let slot = try #require(base.session.exercises.first?.id)
        let count = try #require(base.session.exercise(slot)?.sets.count)
        mirrored(base)
        manager.addSet()
        let old = WatchWorkoutID(startedAt: base.startedAt.addingTimeInterval(-86_400), routineKey: base.routineKey)
        manager.receiveFromPhone([try WatchMessage.sessionEnded(saved: true, workout: old, endedAt: nil).encoded()], live: false)
        try await settle { manager.offline != nil }
        #expect(manager.offline?.session.exercise(slot)?.sets.count == count + 1)
    }

    @Test("El peso de la corona que el iPhone no ha devuelto sale otra vez antes de «Hecha»")
    func crownWeightGoesBeforeDone() async throws {
        var sent: [WatchMessage] = []
        WorkoutManager.onSend = { sent.append($0) }
        manager.losesMessages = true
        defer { leaveClean() }
        let base = workout(.now)
        let ref = try #require(base.display.ref)
        mirrored(base)
        manager.setWeight(41)
        try await settle { !sent.isEmpty }
        sent.removeAll()
        manager.completeManually()
        try await settle { sent.count >= 2 }
        #expect(sent.first == .action(.setWeight(41, ref: ref)))
        guard case .action(.complete)? = sent.dropFirst().first else { Issue.record("Después va la serie"); return }
    }

    @Test("Terminaste en el reloj y lo descartas en el Fin del iPhone: también se quita de Salud; otro no se toca")
    func discardRemovesWhatTheWatchSaved() async throws {
        let now = Date.now
        let gone = WatchWorkoutID(startedAt: now.addingTimeInterval(-3600), routineKey: "a")
        let kept = WorkoutManager.CutPart(workout: WatchWorkoutID(startedAt: now.addingTimeInterval(-7200), routineKey: "a"), id: UUID())
        let part = UUID()
        var removed: [UUID] = []
        let before = manager.removePart
        manager.removePart = { removed.append($0) }
        defer {
            manager.removePart = before
            WorkoutManager.savedParts = []
            manager.forgetLateEnd()
            UserDefaults.standard.removeObject(forKey: WorkoutManager.lateEndKey)
            leaveClean()
        }
        emptyQueue()
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        WorkoutManager.savedParts = [kept, .init(workout: gone, id: part)]
        await manager.sessionEnded(saved: true, workout: kept.workout, endedAt: now)?.value
        await manager.sessionEnded(saved: false, workout: gone, endedAt: nil)?.value
        try await settle { !removed.isEmpty }
        #expect(removed == [part])
        #expect(WorkoutManager.savedParts == [kept])
    }

    @Test("Sin permiso de Salud, el reloj le ofrece al iPhone la sesión que lleva, sin las fichas")
    func offersTheSessionWithoutHealth() async throws {
        var sent: [WatchMessage] = []
        WorkoutManager.onSend = { sent.append($0) }
        manager.losesMessages = true
        defer { leaveClean() }
        emptyQueue()
        let mine = workout(.now)
        manager.loadDemo(phone: nil, offline: mine, prompt: nil, heartRate: nil, startedAlone: true)
        manager.offerWithoutHealth()
        try await settle { !sent.isEmpty }
        guard case .startRequested(let request?)? = sent.first else { Issue.record("No la ofreció"); return }
        #expect(request.workout?.workoutID == mine.workoutID && request.workout?.exerciseDetails == nil)
        let offer = try #require(sent.first)
        #expect(WorkoutManager.goesDirect(offer, watchLeads: true, measuring: false))
        #expect(!WorkoutManager.goesDirect(offer, watchLeads: true, measuring: true), "Midiendo, va por la sesión reflejada")
        #expect(!WorkoutManager.goesDirect(.startRequested(WatchStartRequest(routineKey: "a")), watchLeads: true, measuring: false),
                "Nunca pide abrir otra")
    }

    @Test("El iPhone se cerró y volvió mientras el reloj no medía: el reloj se lo dice y «Volver a medir» regresa")
    func saysItIsNotMeasuring() async throws {
        var sent: [WatchMessage] = []
        WorkoutManager.onSend = { sent.append($0) }
        manager.losesMessages = true
        defer { WorkoutManager.cutParts = []; leaveClean() }
        let base = workout(.now)
        mirrored(base)
        manager.loadDemoExtras()
        await manager.healthEnded(at: .now)
        try await settle { !sent.isEmpty }
        sent.removeAll()
        manager.receiveFromPhone([try WatchMessage.mirrorRequested(workout: base.workoutID).encoded()])
        try await settle { !sent.isEmpty }
        guard case .healthTaken(base.workoutID, _)? = sent.first else { Issue.record("No lo dijo"); return }
        #expect(manager.phase == .running && sent.count == 1)
    }
}
