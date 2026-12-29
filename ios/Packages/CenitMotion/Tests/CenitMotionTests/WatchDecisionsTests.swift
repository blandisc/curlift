import Testing
import Foundation
import CenitCore
@testable import CenitMotion


/// Otra rutina del catálogo, con su tipo.
private func routine(_ key: String, _ name: String, type: String, day: Date) -> WatchPlannedRoutine {
    var planned = sampleRoutine(day: day)
    planned.key = key
    planned.name = name
    planned.trainingType = type
    return planned
}

@Suite("IR3: todas tus rutinas en el reloj")
struct WatchRoutineCatalogTests {
    let today = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func plan() -> WatchPlan {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let day = calendar.startOfDay(for: today)
        return WatchPlan(createdAt: today, unit: .kilograms, today: routine("pierna-a", "Pierna A", type: "pierna", day: day),
                         next: routine("torso-b", "Torso B", type: "empuje", day: day.addingTimeInterval(86_400)),
                         timeZoneID: "GMT")
    }

    func catalog() -> WatchRoutineCatalog {
        WatchRoutineCatalog(createdAt: today, routines: [routine("torso-b", "Torso B", type: "empuje", day: today),
                                                         routine("pierna-a", "Pierna A", type: "pierna", day: today),
                                                         routine("full", "Full body", type: "jale", day: today)])
    }

    @Test("La lista: la de hoy primero y marcada «hoy»; luego las demás en su orden, sin repetir")
    func rows() {
        let rows = WatchRoutineList.rows(plan: plan(), catalog: catalog(), now: today)
        #expect(rows.map(\.key) == ["pierna-a", "torso-b", "full"])
        #expect(rows.map(\.isToday) == [true, false, false])
        #expect(rows.map(\.trainingType) == ["pierna", "empuje", "jale"], "Cada fila lleva el tinte de su tipo de rutina")
    }

    @Test("Un día de descanso nada dice «hoy»; sin catálogo (un iPhone de antes), la de hoy y la siguiente")
    func restDayAndOldPhone() {
        let rows = WatchRoutineList.rows(plan: plan(), catalog: catalog(), now: today.addingTimeInterval(3 * 86_400))
        #expect(rows.allSatisfy { !$0.isToday })
        let old = WatchRoutineList.rows(plan: plan(), catalog: nil, now: today)
        #expect(old.map(\.key) == ["pierna-a", "torso-b"])
    }

    @Test("«Empezar» abre la elegida (con sus pesos de la vez pasada); sin elegir, la de hoy")
    func chosenRoutine() {
        #expect(WatchRoutineList.routine(chosen: nil, plan: plan(), catalog: catalog(), on: today)?.key == "pierna-a")
        let full = WatchRoutineList.routine(chosen: "full", plan: plan(), catalog: catalog(), on: today)
        #expect(full?.key == "full")
        #expect(full?.lastTimes["incline-press"] == WatchLoad(weight: 32, reps: 10))
        #expect(WatchRoutineList.routine(chosen: "ya-no-existe", plan: plan(), catalog: catalog(), on: today)?.key == "pierna-a")
        // La elegida sin iPhone: la sesión del reloj es de esa rutina, con la hora real.
        let workout = OfflineWorkout(routine: full!, unit: .kilograms, startedAt: today.addingTimeInterval(3600))
        #expect(workout.routineKey == "full" && workout.workoutID.routineKey == "full")
    }

    @Test("Viaja comprimido y vuelve igual")
    func compressedRoundTrip() throws {
        let catalog = catalog()
        let data = try catalog.compressed()
        let back = try WatchRoutineCatalog.decompress(data)
        #expect(back == catalog)
        let json = try JSONEncoder().encode(catalog)
        #expect(data.count < json.count, "Comprimido pesa menos")
    }

    @Test("Sin iPhone se pausa y se sigue: el tiempo de la sesión no cuenta la pausa")
    func pauseOffline() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: today)
        let paused = workout.pause(at: today.addingTimeInterval(60))
        #expect(paused)
        #expect(workout.isPaused)
        let again = workout.pause(at: today.addingTimeInterval(70))
        #expect(!again, "Ya estaba en pausa")
        let resumed = workout.resume(at: today.addingTimeInterval(180))
        #expect(resumed)
        #expect(!workout.isPaused)
        #expect(workout.session.pausedSeconds == 120)
        // Marcar una serie en pausa también la reanuda.
        workout.pause(at: today.addingTimeInterval(200))
        workout.complete(source: .manual, at: today.addingTimeInterval(230))
        #expect(!workout.isPaused)
    }

    @Test("«Descartar» sale a la cola como tal y no cuenta como serie por mandar")
    func discardItem() throws {
        var workout = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: today)
        workout.complete(source: .manual, at: today.addingTimeInterval(60))
        let item = workout.discardItem()
        #expect(item.kind == .discarded)
        #expect(item.ref == nil && item.setLog == nil)
        #expect(workout.workoutID.owns(item))
        let encoded = try item.encoded()
        let decoded = try WatchOfflineItem.decode(encoded)
        #expect(decoded == item)
    }
}

@Suite("GN2: si los dos cambian lo mismo sin conexión, gana el cambio más reciente")
struct WatchMergeTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
    let ref = SetRef(slot: "incline-press", index: 2)

    func log(_ weight: Double, _ reps: Int, at offset: TimeInterval) -> SetLog {
        SetLog(ref: ref, exerciseID: "incline-press", kind: .normal, side: .both,
               performance: SetPerformance(weight: weight, reps: reps), completedAt: t0.addingTimeInterval(offset))
    }

    @Test("El iPhone corrigió a 75 después de que el reloj marcó 80: se queda el iPhone y avisa «80 en el reloj»")
    func phoneIsNewer() throws {
        let decision = WatchMerge.decide(phone: log(75, 8, at: 0), phoneChangedAt: t0.addingTimeInterval(120),
                                         watch: log(80, 8, at: 30), watchChangedAt: t0.addingTimeInterval(30),
                                         baseline: .notLogged, now: t0.addingTimeInterval(300))
        #expect(!decision.appliesWatch)
        let notice = try #require(decision.notice)
        #expect(notice.kept == .phone)
        #expect(notice.other == SetPerformance(weight: 80, reps: 8))
        #expect(notice.weightDiffers && !notice.repsDiffer)
    }

    @Test("Al revés: el reloj cambió después; gana el reloj y avisa lo que tenía el iPhone")
    func watchIsNewer() throws {
        let decision = WatchMerge.decide(phone: log(75, 8, at: 0), phoneChangedAt: t0.addingTimeInterval(20),
                                         watch: log(80, 6, at: 30), watchChangedAt: t0.addingTimeInterval(90),
                                         baseline: .logged(SetPerformance(weight: 70, reps: 8)), now: t0)
        #expect(decision.appliesWatch)
        let notice = try #require(decision.notice)
        #expect(notice.kept == .watch)
        #expect(notice.other == SetPerformance(weight: 75, reps: 8))
        #expect(notice.weightDiffers && notice.repsDiffer)
    }

    @Test("Gana la hora del cambio, no quién: con el mismo cambio en los dos lados, nada que avisar")
    func byTimeNotBySide() {
        let same = WatchMerge.decide(phone: log(80, 8, at: 0), phoneChangedAt: t0.addingTimeInterval(500),
                                     watch: log(80, 8, at: 30), watchChangedAt: t0.addingTimeInterval(30), baseline: nil, now: t0)
        #expect(same.appliesWatch && same.notice == nil)
        // Sin saber cómo la tenía el iPhone (un reloj de antes), también decide la hora.
        let old = WatchMerge.decide(phone: log(75, 8, at: 0), phoneChangedAt: nil, watch: log(80, 8, at: 30), watchChangedAt: nil,
                                    baseline: nil, now: t0)
        #expect(old.appliesWatch && old.notice?.kept == .watch)
    }

    @Test("Si solo uno la cambió, ese gana sin aviso")
    func onlyOneChanged() {
        let before = SetPerformance(weight: 80, reps: 8)
        // Solo el reloj (el iPhone la tiene como estaba).
        let watchOnly = WatchMerge.decide(phone: log(80, 8, at: 0), phoneChangedAt: nil, watch: log(80, 6, at: 0),
                                          watchChangedAt: t0.addingTimeInterval(60), baseline: .logged(before), now: t0)
        #expect(watchOnly.appliesWatch && watchOnly.notice == nil)
        // Solo el iPhone (lo del reloj es lo de antes: un reenvío).
        let phoneOnly = WatchMerge.decide(phone: log(75, 8, at: 0), phoneChangedAt: t0.addingTimeInterval(60),
                                          watch: log(80, 8, at: 0), watchChangedAt: t0.addingTimeInterval(90),
                                          baseline: .logged(before), now: t0)
        #expect(!phoneOnly.appliesWatch && phoneOnly.notice == nil)
        // Sin la serie en el iPhone: se aplica.
        let missing = WatchMerge.decide(phone: nil, phoneChangedAt: nil, watch: log(80, 8, at: 0), watchChangedAt: nil,
                                        baseline: .notLogged, now: t0)
        #expect(missing.appliesWatch && missing.notice == nil)
    }

    @Test("La copia del iPhone recuerda cómo tenía cada serie y el reloj la manda con lo que cambia")
    func baselineTravels() throws {
        var session = sampleRoutine().session
        let first = try #require(session.current)
        session.logCurrent(SetEntry(weight: 34, reps: 10, source: .manual), at: t0)
        let snapshot = WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms, session: session,
                                            lastTimes: [:], rest: nil, zones: nil)
        var workout = OfflineWorkout(snapshot: snapshot)
        workout.review(first, .corrected(reps: 8))
        #expect(workout.item(for: first)?.baseline == .logged(SetPerformance(weight: 34, reps: 10)))
        workout.endRest()
        let marked = workout.complete(source: .manual, at: t0.addingTimeInterval(200))
        let second = try #require(marked)
        #expect(workout.item(for: second.ref)?.baseline == .notLogged)
        // Empezó solo: no hay iPhone que haya cambiado nada.
        var alone = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: t0)
        let done = alone.complete(source: .manual, at: t0.addingTimeInterval(60))
        let log = try #require(done)
        #expect(alone.item(for: log.ref)?.baseline == nil)
        #expect(WatchMerge.Notice(kept: .phone, ref: first, other: log.performance, weightDiffers: true, repsDiffer: false, at: t0)
            .isVisible(at: t0.addingTimeInterval(60)))
    }

    @Test("Al cortarse la conexión, lo marcado no se pierde aunque la copia del iPhone vaya en otra serie")
    func unconfirmedLandsInItsPlace() throws {
        let session = sampleRoutine().session
        let snapshot = WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms, session: session,
                                            lastTimes: [:], rest: nil, zones: nil)
        let here = try #require(session.current)
        let other = try #require(session.exercises.first { $0.id != here.slot })
        // Se saltó el ejercicio y se marcó una del siguiente: la copia todavía va en la primera.
        var skipped = OfflineWorkout(snapshot: snapshot)
        let elsewhere = SetRef(slot: other.id, index: 0)
        let landed = skipped.recover(elsewhere, reps: 7, weight: 22.5, seconds: nil, at: t0)
        #expect(landed)
        #expect(skipped.session.log(elsewhere)?.performance == SetPerformance(weight: 22.5, reps: 7))
        #expect(skipped.item(for: elsewhere) != nil)
        // La serie se agregó en el reloj y la copia todavía no la tiene.
        var added = OfflineWorkout(snapshot: snapshot)
        let extra = SetRef(slot: other.id, index: other.sets.count)
        let grew = added.recover(extra, reps: 6, weight: 20, seconds: nil, at: t0)
        #expect(grew)
        #expect(added.session.log(extra)?.performance.reps == 6)
        // La misma no se marca dos veces.
        let twice = skipped.recover(elsewhere, reps: 9, weight: 30, seconds: nil, at: t0)
        #expect(!twice)
        #expect(skipped.session.log(elsewhere)?.performance.reps == 7)
    }
}

@Suite("BS2: el reloj borra o mueve en Salud solo lo suyo")
struct WatchHealthTests {
    @Test("Solo los entrenamientos de fuerza que guardó este reloj; nunca el Entreno de Apple ni otra app")
    func policy() {
        let own = "com.cenit.app.watchkitapp"
        #expect(WatchHealthPolicy.mayTouch(sourceBundle: own, ownBundle: own, isStrength: true))
        #expect(!WatchHealthPolicy.mayTouch(sourceBundle: "com.apple.workout", ownBundle: own, isStrength: true))
        #expect(!WatchHealthPolicy.mayTouch(sourceBundle: own, ownBundle: own, isStrength: false), "Una caminata no")
        #expect(!WatchHealthPolicy.mayTouch(sourceBundle: "", ownBundle: nil, isStrength: true))
    }

    @Test("Al mover la hora, las pausas se recorren con el inicio y se quedan dentro del rango nuevo")
    func retimedPauses() {
        let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
        typealias Event = WatchHealthPolicy.PauseEvent
        let original = [Event(.pause, at: t0.addingTimeInterval(600)), Event(.resume, at: t0.addingTimeInterval(900)),
                        Event(.pause, at: t0.addingTimeInterval(2_400)), Event(.resume, at: t0.addingTimeInterval(2_700))]
        let start = t0.addingTimeInterval(3_600)
        let moved = WatchHealthPolicy.retimedPauses(original, from: t0, start: start, end: start.addingTimeInterval(3_000))
        #expect(moved == original.map { Event($0.kind, at: $0.date.addingTimeInterval(3_600)) }, "una hora después, igual")
        // Más corta: la segunda pausa queda abierta al final y se cierra con un regreso en el fin.
        let short = WatchHealthPolicy.retimedPauses(original, from: t0, start: start, end: start.addingTimeInterval(2_500))
        #expect(short.map(\.kind) == [.pause, .resume, .pause, .resume])
        #expect(short.last?.date == start.addingTimeInterval(2_500))
        // Un regreso suelto no se copia.
        #expect(WatchHealthPolicy.retimedPauses([Event(.resume, at: t0)], from: t0, start: start, end: start.addingTimeInterval(60)).isEmpty)
        #expect(WatchHealthPolicy.retimedPauses([], from: t0, start: start, end: start.addingTimeInterval(60)).isEmpty)
    }

    @Test("Al mover la hora, el esfuerzo ligado se vuelve a ligar una sola vez: el último")
    func effortCarried() {
        let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
        #expect(WatchHealthPolicy.effortToCarry([]) == nil)
        #expect(WatchHealthPolicy.effortToCarry([(7, t0)]) == 7)
        #expect(WatchHealthPolicy.effortToCarry([(5, t0), (8, t0.addingTimeInterval(60))]) == 8)
        #expect(WatchHealthPolicy.effortToCarry([(12.4, t0)]) == 10)
    }

    @Test("El pedido y la respuesta viajan por la cola y vuelven iguales")
    func roundTrip() throws {
        let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let request = WatchHealthRequest(workoutUUID: UUID(), start: t0, end: t0.addingTimeInterval(3_000),
                                         action: .retime(start: t0.addingTimeInterval(600), end: t0.addingTimeInterval(3_600)))
        guard case .healthRequest(let back) = try WatchMessage.decode(WatchMessage.healthRequest(request).encoded()) else {
            Issue.record("No volvió como pedido")
            return
        }
        #expect(back == request)
        let result = WatchHealthResult(requestID: request.id, workoutUUID: request.workoutUUID, outcome: .retimed(UUID()))
        guard case .healthResult(let answer) = try WatchMessage.decode(WatchMessage.healthResult(result).encoded()) else {
            Issue.record("No volvió como respuesta")
            return
        }
        #expect(answer == result && answer.isDone)
        #expect(!WatchHealthResult(requestID: request.id, workoutUUID: request.workoutUUID, outcome: .failed).isDone)
        #expect(WatchHealthResult(requestID: request.id, workoutUUID: request.workoutUUID, outcome: .notFound).isDone)
    }
}

@MainActor
@Suite("AV2: las sesiones que llevan más de un día sin llegar al iPhone")
struct WatchWaitingTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("Se cuentan sesiones, no series; antes de un día no se avisa; al llegar, se va")
    func counts() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "cola-av2-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let queue = WatchOfflineQueue(url: url)
        var monday = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: t0)
        for minute in 1...3 {
            if let log = monday.complete(source: .manual, at: t0.addingTimeInterval(Double(minute) * 60)),
               var item = monday.item(for: log.ref) {
                item.issuedAt = t0.addingTimeInterval(Double(minute) * 60)
                queue.enqueue(item, via: nil)
            }
            monday.endRest()
        }
        var tuesday = OfflineWorkout(routine: sampleRoutine(), unit: .kilograms, startedAt: t0.addingTimeInterval(86_400))
        if let log = tuesday.complete(source: .manual, at: t0.addingTimeInterval(86_460)), var item = tuesday.item(for: log.ref) {
            item.issuedAt = t0.addingTimeInterval(86_460)
            queue.enqueue(item, via: nil)
        }
        #expect(queue.sessionsWaiting(now: t0.addingTimeInterval(3_600)) == 0, "Recién hecha: es normal que espere")
        #expect(queue.sessionsWaiting(now: t0.addingTimeInterval(86_400 + 3_600)) == 1, "Tres series del lunes: una sesión")
        #expect(queue.sessionsWaiting(now: t0.addingTimeInterval(3 * 86_400)) == 2)
        for item in queue.items where item.workoutStart == t0 { queue.acknowledge(item.id) }
        #expect(queue.sessionsWaiting(now: t0.addingTimeInterval(3 * 86_400)) == 1, "Llegó la del lunes")
    }
}
