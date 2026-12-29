import Testing
import Foundation
import CenitCore
@testable import CenitMotion

/// Una rutina chica: press inclinado 3 × 10 a 34 kg (antes 32 × 10) y elevaciones 2 × 12 a 8 kg, descanso automático.
func sampleRoutine(day: Date = Date(timeIntervalSinceReferenceDate: 800_000_000)) -> WatchPlannedRoutine {
    let exercises = [
        SessionExercise(exerciseID: "incline-press", name: "Press inclinado",
                        sets: Array(repeating: SetSpec(weight: 34, reps: 10), count: 3)),
        SessionExercise(exerciseID: "lateral-raise", name: "Elevaciones laterales",
                        sets: Array(repeating: SetSpec(weight: 8, reps: 12), count: 2)),
    ]
    let session = WorkoutSession(routineID: "empuje-b", routineName: "Empuje B", exercises: exercises,
                                 restPreferences: RestPreferences(always: .automatic), startedAt: day)
    return WatchPlannedRoutine(key: "empuje-b", name: "Empuje B", trainingType: "empuje", day: day, session: session,
                               lastTimes: ["incline-press": WatchLoad(weight: 32, reps: 10)])
}

@Suite("Reloj v1: ¿Fueron N reps?")
struct RepsPromptTests {
    let shown = Date(timeIntervalSinceReferenceDate: 1_000)

    /// Con VoiceOver, 3 s no alcanzan ni para oír la pregunta.
    @Test func voiceOverHasTimeToAnswer() {
        #expect(RepsPrompt.confirmAfter(3, voiceOver: true) >= 30 && RepsPrompt.confirmAfter(60, voiceOver: true) == 60)
        #expect(RepsPrompt.confirmAfter(3, voiceOver: false) == 3)
    }

    func prompt() -> RepsPrompt {
        RepsPrompt(setID: UUID(), ref: SetRef(slot: "incline-press", index: 2), logged: 10, weight: 34,
                   setEnd: shown.addingTimeInterval(-4), setNumber: 3, shownAt: shown)
    }

    @Test("\"Sí\" sin tocar la corona confirma")
    func yesConfirms() {
        let p = prompt()
        #expect(p.review == .confirmed)
        #expect(p.review.repSource == .watchConfirmed)
    }

    @Test("La corona corrige el número; \"Sí\" lo guarda como corregido")
    func crownCorrects() {
        var p = prompt()
        p.turnCrown(to: 9, at: shown.addingTimeInterval(2))
        #expect(p.reps == 9)
        #expect(p.review == .corrected(reps: 9))
        #expect(p.review.repSource == .watchCorrected)
    }

    @Test("La corona que vuelve al mismo número confirma")
    func crownBackConfirms() {
        var p = prompt()
        p.turnCrown(to: 11, at: shown.addingTimeInterval(1))
        p.turnCrown(to: 10, at: shown.addingTimeInterval(2))
        #expect(p.review == .confirmed)
    }

    @Test("A los 8 s sin tocar se confirma solo; tocar la corona vuelve a contar los 8 s")
    func eightSeconds() {
        var p = prompt()
        #expect(!p.isDue(at: shown.addingTimeInterval(7.9)))
        #expect(p.isDue(at: shown.addingTimeInterval(8)))
        #expect(p.progress(at: shown.addingTimeInterval(4)) == 0.5)
        p.turnCrown(to: 12, at: shown.addingTimeInterval(6))
        #expect(!p.isDue(at: shown.addingTimeInterval(13)))
        #expect(p.isDue(at: shown.addingTimeInterval(14)))
        #expect(p.review == .corrected(reps: 12), "A los 8 s queda lo que se ve")
    }

    @Test("La corona no pasa de 0 a 100")
    func clamps() {
        var p = prompt()
        p.turnCrown(to: -3, at: shown)
        #expect(p.reps == 0)
        p.turnCrown(to: 400, at: shown)
        #expect(p.reps == 100)
    }

    @Test("\"Cambiar\" corrige el peso (y las reps)")
    func change() {
        let p = prompt()
        #expect(p.review(weight: 32, reps: 10) == .correctedLoad(weight: 32, reps: 10))
        #expect(p.review(weight: 34, reps: 8) == .corrected(reps: 8))
        #expect(p.review(weight: 34, reps: 10) == .confirmed)
        #expect(SetReview.correctedLoad(weight: 32, reps: 10).repSource == .watchCorrected)
    }
}

@Suite("Reloj v1: sin iPhone")
struct OfflineWorkoutTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_003_600)

    @Test("Empieza en la primera serie, con lo que bajó: serie, carga, la vez pasada y los puntos")
    func firstDisplay() throws {
        let workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let d = workout.display
        #expect(d.phase == .working)
        #expect(d.exercise == "Press inclinado")
        #expect(d.setNumber == 1 && d.setCount == 3)
        #expect(d.exerciseNumber == 1 && d.exerciseCount == 2)
        #expect(d.load == WatchLoad(weight: 34, reps: 10))
        #expect(d.lastTime == WatchLoad(weight: 32, reps: 10))
        #expect(d.delta == .weight(2))
        #expect(d.dots == [.current, .pending, .pending])
        #expect(d.trainingType == "empuje")
        #expect(d.clockStart == start)
    }

    @Test("\"Hecha\": marca la serie, empieza el descanso por tiempo y el reloj muestra lo que sigue")
    func completeStartsRest() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let at = start.addingTimeInterval(60)
        let logLogged = workout.complete(source: .manual, at: at)
        let log = try #require(logLogged)
        #expect(log.performance == SetPerformance(weight: 34, reps: 10))
        #expect(log.source == .manual)
        let d = workout.display
        #expect(d.phase == .resting)
        #expect(d.rest?.startedAt == at)
        #expect(d.rest?.total == 180, "Automático: 3:00 en series de 10 reps o más")
        #expect(d.setNumber == 2, "Sigue 2 de 3")
        #expect(d.dots == [.done, .current, .pending])
        #expect(workout.item(for: log.ref)?.setLog == log)
    }

    @Test("+30 s, Saltar y el descanso que termina solo")
    func restControls() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        workout.complete(source: .manual, at: start)
        workout.extendRest(by: 30)
        #expect(workout.rest?.total == 210)
        let early = workout.endRestIfDone(at: start.addingTimeInterval(209))
        #expect(!early)
        let onTime = workout.endRestIfDone(at: start.addingTimeInterval(210))
        #expect(onTime)
        #expect(workout.display.phase == .working)
        workout.complete(source: .manual, at: start.addingTimeInterval(260))
        workout.endRest()
        #expect(workout.rest == nil)
    }

    @Test("La serie del reloj se confirma o se corrige en la sesión del reloj")
    func reviewInSession() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let logLogged = workout.complete(reps: 9, source: .watchAutomatic, at: start)
        let log = try #require(logLogged)
        workout.review(log.ref, .confirmed)
        #expect(workout.session.log(log.ref)?.source == .watchConfirmed)
        let secondLogged = workout.complete(reps: 10, source: .watchAutomatic, at: start.addingTimeInterval(150))
        let second = try #require(secondLogged)
        workout.review(second.ref, .correctedLoad(weight: 32, reps: 8))
        let edited = try #require(workout.session.log(second.ref))
        #expect(edited.source == .watchCorrected)
        #expect(edited.performance == SetPerformance(weight: 32, reps: 8))
    }

    @Test("Al terminar todo, la sesión queda lista y el fin sale para la cola")
    func finishes() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        for i in 0..<5 { workout.complete(source: .manual, at: start.addingTimeInterval(Double(i) * 150)) }
        #expect(workout.isFinished)
        #expect(workout.display.phase == .finished)
        let item = workout.finish(at: start.addingTimeInterval(900))
        guard case .finished(let session) = item.kind else { Issue.record("No es el fin"); return }
        #expect(session.logs.count == 5)
        #expect(session.endedAt == start.addingTimeInterval(900))
        #expect(item.workoutStart == start && item.routineKey == "empuje-b")
    }

    @Test("CT1 sin iPhone: deshacer la última (sale «quitada»), otra serie y saltar el ejercicio")
    func controlsOffline() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let nothing = workout.undoLast()
        #expect(nothing == nil, "Nada que deshacer")
        let logged = workout.complete(source: .manual, at: start)
        let log = try #require(logged)
        let undone = workout.undoLast()
        let removed = try #require(undone)
        #expect(removed.kind == .removed(log.ref))
        #expect(workout.session.logs.isEmpty)
        #expect(workout.display.phase == .working && workout.rest == nil)
        let added = workout.addSet(to: "incline-press")
        #expect(added != nil)
        #expect(workout.display.setCount == 4)
        workout.skipExercise("incline-press")
        #expect(workout.display.exercise == "Elevaciones laterales")
    }

    @Test("AR3: la copia viva conserva el inicio y la rutina, y vuelve a aplicar lo que el iPhone aún no tiene")
    func liveCopy() throws {
        var phone = sampleRoutine().session
        phone.logCurrent(SetEntry(weight: 34, reps: 10), at: start)
        let snapshot = WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms, session: phone,
                                            lastTimes: [:], rest: nil, zones: nil)
        let state = WatchSessionState(routineName: "Empuje B", current: nil, exerciseKey: nil, exerciseName: nil, mobility: nil,
                                      weight: nil, plannedReps: nil, isTimed: false, isResting: false, isFinished: false,
                                      snapshot: snapshot)
        #expect(try WatchMessage.decode(WatchMessage.state(state).encoded()) == .state(state))
        var copy = OfflineWorkout(snapshot: snapshot)
        #expect(copy.startedAt == phone.startedAt && copy.routineKey == "empuje-b")
        #expect(copy.display.setNumber == 2, "Sigue donde iba el iPhone")
        // Sin conexión: la serie 2, y luego otra copia del iPhone (que todavía no la tiene) no la pierde.
        let loggedSecond = copy.complete(reps: 8, source: .manual, at: start.addingTimeInterval(150))
        let second = try #require(loggedSecond)
        let item = try #require(copy.item(for: second.ref))
        #expect(snapshot.owns(item))
        var fresh = OfflineWorkout(snapshot: snapshot)
        fresh.replay(item)
        #expect(fresh.session.log(second.ref)?.performance.reps == 8)
        fresh.replay(item)
        #expect(fresh.session.logs.count == 2, "Dos veces cuenta una")
        fresh.replay(WatchOfflineItem(workoutID: item.workoutID, workoutStart: item.workoutStart, routineKey: item.routineKey,
                                      routineName: item.routineName, trainingType: item.trainingType, unit: item.unit,
                                      kind: .removed(second.ref)))
        #expect(fresh.session.log(second.ref) == nil)
    }

    @Test("La copia nueva del iPhone toma la serie pendiente entera (lado, segundos, origen) y su corrección")
    func replayKeepsTheWholeSet() throws {
        var phone = sampleRoutine().session
        phone.logCurrent(SetEntry(weight: 34, reps: 10), at: start)
        let snapshot = WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms, session: phone,
                                            lastTimes: [:], rest: nil, zones: nil)
        var watch = OfflineWorkout(snapshot: snapshot)
        let logged = watch.complete(reps: 8, source: .manual, at: start.addingTimeInterval(150))
        var log = try #require(logged)
        log.side = .right
        log.rpe = 8
        var item = try #require(watch.item(for: log.ref))
        item.kind = .set(log, target: nil)
        var fresh = OfflineWorkout(snapshot: snapshot)
        fresh.replay(item)
        #expect(fresh.session.log(log.ref)?.side == .right && fresh.session.log(log.ref)?.rpe == 8)
        // Corregir una que el iPhone ya tenía: la copia nueva todavía trae la de antes.
        let first = try #require(phone.logs.first)
        var corrected = first
        corrected.performance.reps = 6
        item.kind = .set(corrected, target: nil)
        fresh.replay(item)
        #expect(fresh.session.log(first.ref)?.performance.reps == 6)
        #expect(fresh.session.logs.count == 2)
        // Si el iPhone la cambió después, se queda la suya.
        var edited = phone
        edited.editLog(first.ref, performance: SetPerformance(weight: 34, reps: 9))
        var mine = try #require(edited.log(first.ref))
        mine.phoneEditedAt = .distantFuture
        edited.replaceLateLog(mine)
        var newer = OfflineWorkout(snapshot: WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms,
                                                                  session: edited, lastTimes: [:], rest: nil, zones: nil))
        newer.replay(item)
        #expect(newer.session.log(first.ref)?.performance.reps == 9)
    }

    @Test("El elemento de la cola va y vuelve por userInfo")
    func itemRoundTrip() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let logLogged = workout.complete(source: .manual, at: start)
        let log = try #require(logLogged)
        let item = try #require(workout.item(for: log.ref))
        #expect(WatchOfflineItem.from(userInfo: item.userInfo) == item)
    }
}

/// Un transporte falso: anota lo que se manda y deja simular lo que el sistema tiene pendiente.
@MainActor
final class FakeTransport: WatchOfflineTransport {
    var sent: [WatchOfflineItem] = []
    var outstandingIDs: Set<UUID> = []
    func transfer(_ item: WatchOfflineItem) {
        sent.append(item)
        outstandingIDs.insert(item.id)
    }
}

@MainActor
@Suite("Reloj v1: la cola sin iPhone")
struct OfflineQueueTests {
    @Test("Solo un plan antiguo autoriza retirar el envío sin acuse")
    func receiptCompatibility() {
        #expect(WatchOfflineItem.requiresReceipt(context: [:]))
        let old = [WatchPlan.contextKey: Data()]
        #expect(!WatchOfflineItem.requiresReceipt(context: old))
        #expect(WatchOfflineItem.requiresReceipt(context: [WatchPlan.contextKey: Data(), WatchOfflineItem.requestReceiptKey: true]))
    }

    func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "cola-\(UUID().uuidString)/cola.json")
    }

    @Test("Se guarda en el archivo, cuenta las series por mandar y sale al llegar al iPhone")
    func lifecycle() throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let start = Date(timeIntervalSinceReferenceDate: 800_003_600)
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let transport = FakeTransport()
        let queue = WatchOfflineQueue(url: url)
        for i in 0..<3 {
            let logLogged = workout.complete(source: .manual, at: start.addingTimeInterval(Double(i) * 150))
            let log = try #require(logLogged)
            queue.enqueue(try #require(workout.item(for: log.ref)), via: transport)
        }
        #expect(queue.pendingSetCount == 3)
        #expect(transport.sent.count == 3)
        // La app se cierra y se vuelve a abrir: la cola sigue ahí.
        let reopened = WatchOfflineQueue(url: url)
        #expect(reopened.items == queue.items)
        // Una corrección de la misma serie cuenta una vez.
        let first = try #require(reopened.items.first)
        var corrected = first
        corrected.id = UUID()
        reopened.enqueue(corrected, via: transport)
        #expect(reopened.pendingSetCount == 3)
        reopened.acknowledge(first.id)
        reopened.acknowledge(corrected.id)
        #expect(reopened.pendingSetCount == 2)
        #expect(WatchOfflineQueue(url: url).pendingSetCount == 2)
    }

    @Test("Una cola ilegible se conserva y lo nuevo sobrevive al reinicio hasta poder reunir ambas")
    func unreadableQueue() throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let start = Date(timeIntervalSinceReferenceDate: 800_003_600)
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let completed = workout.complete(source: .manual, at: start)
        let log = try #require(completed)
        let original = try #require(workout.item(for: log.ref))
        WatchOfflineQueue(url: url).enqueue(original, via: nil)
        let intact = try Data(contentsOf: url)
        let broken = Data(intact.dropLast())
        try broken.write(to: url)
        let queue = WatchOfflineQueue(url: url)
        #expect(!queue.isEmpty)
        var correction = original
        correction.id = UUID()
        queue.enqueue(correction, via: nil)
        let reopened = WatchOfflineQueue(url: url)
        #expect(reopened.items == [correction])
        #expect(try Data(contentsOf: url) == broken)
        try intact.write(to: url)
        let transport = FakeTransport()
        #expect(reopened.resend(via: transport) == 2)
        #expect(transport.sent == [original, correction])
        reopened.acknowledge(correction.id)
        #expect(WatchOfflineQueue(url: url).items == [original])
    }

    @Test("Si se recupera el auxiliar más tarde, conserva el orden de las correcciones")
    func latePendingFile() throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let start = Date(timeIntervalSinceReferenceDate: 800_003_600)
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let completed = workout.complete(source: .manual, at: start)
        let log = try #require(completed)
        let original = try #require(workout.item(for: log.ref))
        WatchOfflineQueue(url: url).enqueue(original, via: nil)
        let pending = url.appendingPathExtension("pending")
        try Data("[".utf8).write(to: pending)
        let queue = WatchOfflineQueue(url: url)
        var first = original
        first.id = UUID()
        var last = original
        last.id = UUID()
        queue.enqueue(last, via: nil)
        try WatchJSON.encoder().encode([first]).write(to: pending)
        let transport = FakeTransport()
        #expect(queue.resend(via: transport) == 3)
        #expect(transport.sent == [original, first, last])
        #expect(WatchOfflineQueue(url: url).items == transport.sent)
    }

    @Test("Al volver se reenvía solo lo que el sistema ya no tenía pendiente")
    func resend() throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let start = Date(timeIntervalSinceReferenceDate: 800_003_600)
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let queue = WatchOfflineQueue(url: url)
        let lost = FakeTransport()
        for i in 0..<2 {
            let logLogged = workout.complete(source: .manual, at: start.addingTimeInterval(Double(i) * 150))
            let log = try #require(logLogged)
            queue.enqueue(try #require(workout.item(for: log.ref)), via: lost)
        }
        let fresh = FakeTransport()
        fresh.outstandingIDs = [queue.items[0].id]
        #expect(queue.resend(via: fresh) == 1)
        #expect(fresh.sent.map(\.id) == [queue.items[1].id])
    }
}

@Suite("Reloj v1: la rutina que baja y los mensajes")
struct WatchPlanTests {
    @Test("El plan va y viene, y elige la rutina del día")
    func plan() throws {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 800_000_000))
        let tomorrow = calendar.date(byAdding: .day, value: 2, to: today)!
        var next = sampleRoutine(day: tomorrow)
        next.key = "pierna-a"
        let plan = WatchPlan(createdAt: today, unit: .kilograms, today: sampleRoutine(day: today), next: next)
        #expect(try WatchPlan.decode(plan.encoded()) == plan)
        #expect(plan.routine(on: today.addingTimeInterval(3600), calendar: calendar)?.key == "empuje-b")
        #expect(plan.routine(on: tomorrow.addingTimeInterval(3600), calendar: calendar)?.key == "pierna-a")
    }

    @Test("El estado con lo que dibuja el reloj va y vuelve; uno sin él (iPhone de antes) se sigue leyendo")
    func stateWithDisplay() throws {
        let workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: .now)
        let state = WatchSessionState(routineName: "Empuje B", current: nil, exerciseKey: nil, exerciseName: nil, mobility: nil,
                                      weight: nil, plannedReps: nil, isTimed: false, isResting: false, isFinished: false,
                                      display: workout.display)
        #expect(try WatchMessage.decode(WatchMessage.state(state).encoded()) == .state(state))
        let old = #"{"state":{"_0":{"routineName":"Empuje B","isTimed":false,"isResting":false,"isFinished":false}}}"#
        guard case .state(let decoded) = try WatchMessage.decode(Data(old.utf8)) else { Issue.record("No se leyó"); return }
        #expect(decoded.display == nil)
    }

    @Test("Los botones del reloj y \"Cambiar\" van y vuelven")
    func actions() throws {
        for message in [WatchMessage.action(.complete(ref: SetRef(slot: "a", index: 1))), .action(.extendRest(seconds: 30)),
                        .action(.adjust(ref: SetRef(slot: "a", index: 1), reps: 8)),
                        .action(.adjust(ref: SetRef(slot: "a", index: 1), reps: 8, weight: 32)), .action(.undo(ref: nil)),
                        .action(.undo(ref: SetRef(slot: "a", index: 0))), .action(.addSet(slot: "a")),
                        .action(.skipExercise(slot: "a")),
                        .action(.skipRest), .review(setID: UUID(), review: .correctedLoad(weight: 32, reps: 8))] {
            #expect(try WatchMessage.decode(message.encoded()) == message)
        }
    }

    @Test("CORREGIR-A: lo que manda un reloj de antes (sin peso) se sigue entendiendo")
    func adjustWithoutWeight() throws {
        let ref = SetRef(slot: "a", index: 1)
        let sent = try WatchMessage.action(.adjust(ref: ref, reps: 8)).encoded()
        #expect(!String(decoding: sent, as: UTF8.self).contains("weight"), "Sin peso no viaja la clave: es el mensaje de antes")
        #expect(try WatchMessage.decode(sent) == .action(.adjust(ref: ref, reps: 8, weight: nil)))
    }
}

/// Lo que necesita el reloj para ser companion e independiente sin perder ni duplicar (análisis).
@Suite("Reloj: companion e independiente")
struct WatchIndependenceTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_003_600)

    @Test("G1/G2: «Empezar» lleva la rutina que enseñaba el reloj y, si ya entrenaba solo, su entrenamiento entero")
    func startRequest() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        workout.complete(source: .manual, at: start.addingTimeInterval(60))
        let request = WatchStartRequest(routineKey: "empuje-b", workout: workout)
        let message = WatchMessage.startRequested(request)
        #expect(try WatchMessage.decode(message.encoded()) == message)
        guard case .startRequested(let decoded?) = try WatchMessage.decode(message.encoded()) else {
            Issue.record("No se leyó"); return
        }
        #expect(decoded.workout?.session.logs.count == 1)
        #expect(decoded.workout?.workoutID == WatchWorkoutID(startedAt: start, routineKey: "empuje-b"))
        // Un reloj de antes manda `startRequested` sin nada: se sigue leyendo.
        let old = #"{"startRequested":{}}"#
        #expect(try WatchMessage.decode(Data(old.utf8)) == .startRequested(nil))
    }

    @Test("G5/m4: el fin dice de qué entrenamiento es y a qué hora fue; uno de antes se sigue leyendo")
    func endCarriesIdentity() throws {
        let id = WatchWorkoutID(startedAt: start, routineKey: "empuje-b")
        let message = WatchMessage.sessionEnded(saved: true, workout: id, endedAt: start.addingTimeInterval(1800))
        #expect(try WatchMessage.decode(message.encoded()) == message)
        #expect(try WatchMessage.decode(WatchMessage.stateRequested(id).encoded()) == .stateRequested(id))
        let old = #"{"sessionEnded":{"saved":false}}"#
        #expect(try WatchMessage.decode(Data(old.utf8)) == .sessionEnded(saved: false, workout: nil, endedAt: nil))
        let state = WatchSessionState(routineName: "Empuje B", current: nil, exerciseKey: nil, exerciseName: nil, mobility: nil,
                                      weight: nil, plannedReps: nil, isTimed: false, isResting: false, isFinished: true, workout: id)
        guard case .state(let decoded) = try WatchMessage.decode(WatchMessage.state(state).encoded()) else {
            Issue.record("No se leyó"); return
        }
        #expect(decoded.workout == id)
    }

    @Test("M3: la copia que llegó en pausa se puede seguir; marcar una serie la reanuda")
    func pausedCopyResumes() throws {
        var session = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start).session
        session.pause(at: start.addingTimeInterval(120))
        let snapshot = WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms, session: session,
                                            lastTimes: [:], rest: nil, zones: nil)
        var copy = OfflineWorkout(snapshot: snapshot)
        #expect(copy.isPaused)
        #expect(copy.display.clockPausedAt != nil)
        let logged = copy.complete(source: .manual, at: start.addingTimeInterval(300))
        #expect(logged != nil)
        #expect(!copy.isPaused, "Marcar una serie en pausa la reanuda, como en el iPhone")
        var other = OfflineWorkout(snapshot: snapshot)
        let resumed = other.resume(at: start.addingTimeInterval(200))
        #expect(resumed)
        #expect(!other.isPaused)
        let again = other.resume(at: start.addingTimeInterval(210))
        #expect(!again, "Ya no estaba en pausa")
    }

    @Test("M5: cada elemento de la cola lleva cuándo lo hizo el reloj y de qué serie habla")
    func itemsCarryTheirTime() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        let completed = workout.complete(source: .manual, at: start.addingTimeInterval(60))
        let logged = try #require(completed)
        let first = try #require(workout.item(for: logged.ref))
        let undone = workout.undoLast()
        let removed = try #require(undone)
        #expect(first.issuedAt != nil && removed.issuedAt != nil)
        #expect(try #require(removed.issuedAt) >= (try #require(first.issuedAt)))
        #expect(first.ref == logged.ref && removed.ref == logged.ref)
        #expect(WatchOfflineItem.from(userInfo: first.userInfo)?.issuedAt == first.issuedAt)
        let end = workout.finish(at: start.addingTimeInterval(600))
        #expect(end.ref == nil)
    }

    @Test("G4: el entrenamiento del reloj se guarda en un archivo y se lee igual")
    func workoutSurvivesInAFile() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        workout.complete(reps: 8, source: .manual, at: start.addingTimeInterval(60))
        let data = try JSONEncoder().encode(workout)
        #expect(try JSONDecoder().decode(OfflineWorkout.self, from: data) == workout)
    }

    @Test("m9: en un viaje el reloj cuenta los días con la zona del iPhone")
    func planDaysUseThePhoneZone() throws {
        var mexico = Calendar(identifier: .gregorian)
        mexico.timeZone = TimeZone(identifier: "America/Mexico_City")!
        let today = mexico.startOfDay(for: Date(timeIntervalSinceReferenceDate: 800_000_000))
        let tomorrow = mexico.date(byAdding: .day, value: 1, to: today)!
        var next = sampleRoutine(day: tomorrow)
        next.key = "pierna-a"
        let plan = WatchPlan(createdAt: today, unit: .kilograms, today: sampleRoutine(day: today), next: next,
                             timeZoneID: "America/Mexico_City")
        #expect(try WatchPlan.decode(plan.encoded()).timeZoneID == "America/Mexico_City")
        // 23:00 en Ciudad de México ya es mañana en Madrid: el reloj sigue diciendo la de hoy.
        let late = today.addingTimeInterval(23 * 3600)
        #expect(plan.routine(on: late)?.key == "empuje-b")
        #expect(plan.routine(on: tomorrow.addingTimeInterval(3600))?.key == "pierna-a")
    }
}

@Suite("Lo que aprende el reloj y sus dudas")
struct RepTrustTests {
    @Test func aprendePorEjercicio() {
        var trust = RepTrust()
        #expect(trust.level(for: "curl") == .learning)
        for _ in 0..<10 { trust.record(exerciseKey: "curl", corrected: false) }
        #expect(trust.level(for: "curl") == .trusted)
        #expect(trust.autoConfirm(for: "curl") == RepTrust.fastConfirm)
        for _ in 0..<3 { trust.record(exerciseKey: "curl", corrected: true) }
        #expect(trust.level(for: "curl") == .learning, "Ya prendido se le perdonan tres")
        trust.record(exerciseKey: "curl", corrected: true)
        #expect(trust.level(for: "curl") == .off)
        #expect(trust.level(for: "remo") == .learning)
    }

    @Test func dudaNoSeConfirmaSola() {
        let shown = Date(timeIntervalSinceReferenceDate: 0)
        let p = RepsPrompt(setID: UUID(), ref: nil, logged: 10, weight: 30, setEnd: shown, setNumber: 1, shownAt: shown,
                           quality: .unsure, alternative: 9)
        #expect(!p.isDue(at: shown.addingTimeInterval(60)))
        #expect(p.progress(at: shown.addingTimeInterval(4)) == nil)
        #expect(p.alternative == 9)
        #expect(p.notASet.repSource == .watchConfirmed)
    }

    @Test func calidadDelConteo() {
        let sure = DetectedSet(start: 0, end: 10, estimatedReps: 10, confidence: 0.8, repConfidence: 0.7, mobility: .moving)
        let unsure = DetectedSet(start: 0, end: 10, estimatedReps: 9, confidence: 0.8, repConfidence: 0.4, mobility: .moving)
        let fixed = DetectedSet(start: 0, end: 10, estimatedReps: nil, confidence: 0.8, repConfidence: nil, mobility: .fixed)
        #expect(sure.countQuality() == .sure)
        #expect(unsure.countQuality() == .unsure)
        #expect(fixed.countQuality() == .notCounted)
    }
}

@Suite("La gravedad en las grabaciones (M1)")
struct GravityRecordingTests {
    @Test func vaYVuelve() throws {
        let samples = (0..<10).map { i in
            MotionSample(time: Double(i) / 50, acceleration: Vector3(0.01, 0, 0), rotation: Vector3(0, 0.1, 0),
                         gravity: Vector3(0, -0.7071, -0.7071))
        }
        let recording = MotionRecording(sampleRate: 50, sensor: .synthetic, samples: samples)
        let back = try MotionRecording.decode(recording.encoded())
        #expect(back.version == 2)
        #expect(back.samples.allSatisfy { abs(($0.gravity?.z ?? 0) + 0.7071) < 1e-4 && abs(($0.gravity?.y ?? 0) + 0.7071) < 1e-4 })
        var decimator = Decimator(factor: 2)
        #expect(samples.compactMap { decimator.push($0) }.first?.gravity != nil)
    }

    @Test func lasViejasSeLeenSinGravedad() throws {
        let old = MotionRecording(sampleRate: 50, sensor: .synthetic,
                                  samples: [MotionSample(time: 0, acceleration: .zero, rotation: .zero)])
        let back = try MotionRecording.decode(old.encoded())
        #expect(back.samples.first?.gravity == nil)
    }
}

@Suite("El modelo de series (M2)")
struct SetModelTests {
    @Test func vieneConElPaquete() throws {
        let model = try #require(SetModel.bundled)
        #expect(model.features == SetFeatures.names)
        #expect(model.trees.count > 10)
    }

    /// Las series sintéticas no son con las que aprendió, pero una sesión de curl con descansos se tiene que ver.
    @Test func encuentraSeriesSinteticas() throws {
        let model = try #require(SetModel.bundled)
        var found = 0, truth = 0, extra = 0
        for seed: UInt64 in 1...5 {
            let session = SyntheticMotion.session(seed: seed, options: .init(mobility: .moving))
            var detector = LearnedSetDetector(model: model)
            var detected: [(set: DetectedSet, at: TimeInterval)] = []
            for sample in session.samples { for case .setEnded(let set) in detector.process(sample) { detected.append((set, sample.time)) } }
            let report = MotionEvaluation.match(truth: session.sets, detected: detected, minutes: session.duration / 60)
            found += report.found.count
            truth += report.truthCount
            extra += report.falsePositives.count
        }
        print("Modelo en sintéticas: \(found) de \(truth), \(extra) de más")
        #expect(Double(found) / Double(truth) >= 0.8)
    }

    @Test func reposoNoEsSerie() throws {
        let model = try #require(SetModel.bundled)
        var detector = LearnedSetDetector(model: model)
        var ended = 0
        for i in 0..<(60 * 50) {
            let sample = MotionSample(time: Double(i) / 50, acceleration: .zero, rotation: .zero, gravity: Vector3(0, 0, -1))
            ended += detector.process(sample).filter { if case .setEnded = $0 { true } else { false } }.count
        }
        #expect(ended == 0)
    }
}

@Suite("Reloj: las orillas (lienzo 48)")
struct WatchEdgesTests {
    @Test("Sin rutina no se ofrece Empezar")
    func startNeedsARoutine() {
        #expect(!WatchIdle.offersStart(hasRoutine: false))
        #expect(WatchIdle.offersStart(hasRoutine: true))
    }

    @Test("Las páginas para deslizar: dos, y tres con la rutina")
    func pages() {
        #expect(WatchIdle.pages(showsRoutine: false) == 2)
        #expect(WatchIdle.pages(showsRoutine: true) == 3)
    }

    @Test("Al confirmar Terminar se dice cuántas series van de toda la rutina")
    func setsProgress() {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: .now)
        #expect(workout.display.setsProgress?.total == 5)
        #expect(workout.display.setsProgress?.done == 0)
        workout.complete(source: .manual, at: .now)
        #expect(workout.display.setsProgress?.done == 1)
    }
}

@Suite("Controles del descanso sincronizado")
struct WatchRestPreviewTests {
    @Test(arguments: [true, false])
    func pulseAdjustmentsUseSameFloorAndDeadline(usesFallback: Bool) throws {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: start)
        workout.complete(source: .manual, at: start)
        var display = workout.display(at: start)
        let end = start.addingTimeInterval(usesFallback ? 180 : 300)
        display.rest?.endsAt = end
        display.restPlan = .heartRate(target: .below(bpm: 110), minimumSeconds: 120, maximumSeconds: 300,
                                     fallbackSeconds: 180, category: .heavy)
        display.pulseRest = .init(target: 110, minimumSeconds: 120)
        let state = WatchSessionState(routineName: workout.routineName, current: display.ref, exerciseKey: display.exerciseID,
                                      exerciseName: display.exercise, mobility: nil, weight: nil, plannedReps: nil,
                                      isTimed: false, isResting: true, isFinished: false, display: display, workout: workout.workoutID)
        let plus = WatchRestRequest(workout: workout.workoutID, startedAt: start, nextSet: display.ref,
                                    pressedAt: start, change: .adjust(seconds: 30))
        let minus = WatchRestRequest(workout: workout.workoutID, startedAt: start, nextSet: display.ref,
                                     pressedAt: start, change: .adjust(seconds: -30))
        let extended = plus.preview(on: state)
        #expect(extended.display?.pulseRest?.minimumSeconds == 150)
        #expect(extended.display?.rest?.endsAt == end.addingTimeInterval(30))
        let shortened = minus.preview(on: minus.preview(on: extended))
        #expect(shortened.display?.rest?.endsAt == end)
        #expect(shortened.display?.pulseRest?.minimumSeconds == 120)
        #expect(shortened.display?.canShortenRest == false)
        let restControl = WatchMessage.action(.restControl(plus))
        let data = try restControl.encoded()
        #expect(try WatchMessage.decode(data) == restControl)
    }
}
