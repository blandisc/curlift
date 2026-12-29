import Testing
import Foundation
import SwiftData
import HealthKit
import CenitCore
import CenitMotion
import CenitDesign
@testable import Cenit

/// Las pantallas del Apple Watch v1 del lado del iPhone: lo que dibuja el reloj, sus botones, "Cambiar", la rutina que
/// baja y lo que el reloj hizo sin iPhone.
@MainActor
@Suite("Apple Watch v1: el iPhone")
struct WatchV1Tests {
    struct Harness {
        let context: ModelContext
        let clock: TestClock
        let model: SessionModel
        let watch: RecordingWatch
        let receiver: WatchSetReceiver
    }

    func harness() throws -> Harness {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        model.activity = RecordingSink()
        let watch = RecordingWatch()
        model.watch = watch
        return Harness(context: context, clock: clock, model: model, watch: watch, receiver: WatchSetReceiver(session: { model }))
    }

    // MARK: Lo que dibuja el reloj

    @Test("La ficha viaja con la serie y con el plan sin iPhone, a partir de la misma historia")
    func exerciseCardMatchesPlan() throws {
        let h = try harness()
        let state = h.model.watchState
        let display = try #require(state.display)
        let detail = try #require(display.exerciseDetail)
        let key = try #require(display.exerciseID)
        let exercises = try h.context.fetch(FetchDescriptor<Exercise>())
        let exercise = try #require(exercises.first { $0.key == key })
        let history = TrainingHistory(context: h.context, before: canvasToday)
        var ficha = FichaData(exercise: exercise, workouts: history.workouts, now: canvasToday)
        ficha.showLoadUnit = true
        #expect(detail.last == ficha.lastValue)
        #expect(detail.best == ficha.recordValue)
        #expect(detail.oneRepMax == ficha.oneRepMax.map { MassText.whole($0) })
        #expect(detail.change30Days == ficha.monthChange.map { HoyStrengthCard.percent($0, zero: true) })
        #expect(detail.history.count > 1)
        #expect(!detail.technique.isEmpty)
        #expect(!detail.alternatives.isEmpty)
        #expect(detail.hasVideo)
        let message = WatchMessage.state(state)
        #expect(try WatchMessage.decode(message.encoded()) == message)
        let plan = WatchPlanBuilder.plan(context: h.context, now: canvasToday)
        let received = try WatchPlan.decode(plan.encoded())
        let routine = try #require(received.routine(on: canvasToday))
        let offline = OfflineWorkout(routine: routine, unit: received.unit, startedAt: canvasToday)
        var text = detail
        text.figurePNG = nil
        #expect(offline.display.exerciseDetail == text)
    }

    @Test("El reloj usa su idioma en la rutina descargada y en la serie recibida")
    func workoutNamesUseWatchLanguage() throws {
        let h = try harness()
        let routine = try pushRoutine(h.context)
        let planned = WatchPlanBuilder.planned(routine, day: canvasToday, context: h.context, now: canvasToday)
        let spanish = planned.localized(in: "es-MX")
        let english = planned.localized(in: "en-US")
        #expect(spanish.name == routine.name)
        #expect(english.name == (routine.nameEN.isEmpty ? routine.name : routine.nameEN))
        let live = h.model.watchState
        let key = try #require(live.exerciseKey)
        let exercise = try #require(routine.sortedItems.compactMap(\.exercise).first { $0.key == key })
        #expect(spanish.session.exercises.first { $0.exerciseID == key }?.name == exercise.name)
        #expect(english.session.exercises.first { $0.exerciseID == key }?.name == exercise.nameEN)
        let message = try WatchMessage.decode(WatchMessage.state(live).encoded())
        guard case .state(let received) = message else {
            Issue.record("El mensaje debe contener la sesión")
            return
        }
        for (language, expected) in [("es-MX", exercise.name), ("en-US", exercise.nameEN)] {
            let translated = received.localized(in: language)
            #expect(translated.exerciseName == expected)
            #expect(translated.display?.exercise == expected)
            #expect(translated.display?.exercises?.first { $0.exerciseID == key }?.name == expected)
            #expect(translated.snapshot?.session.exercises.first { $0.exerciseID == key }?.name == expected)
        }
        var legacy = planned
        legacy.names = nil
        #expect(legacy.localized(in: "en-US") == legacy)
        #expect(WatchLocalizedName(spanish: "Mi ejercicio", english: "").name(in: "en-US") == "Mi ejercicio")
    }

    @Test("Sin espacio para la ficha se conservan los ejercicios del plan y el catálogo")
    func offlineCardBudget() throws {
        let context = try makeContext()
        let cards = WatchExerciseCards(context: context, history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday, cards: cards)
        let catalog = WatchPlanBuilder.catalog(context: context, now: canvasToday, cards: cards)
        let today = try #require(plan.today)
        #expect(catalog.routine(key: today.key)?.exerciseDetails == today.exerciseDetails)
        var base = plan
        base.today?.exerciseDetails = nil
        base.next?.exerciseDetails = nil
        let budget = try base.encoded().count
        let compact = try WatchPlanBuilder.payload(plan: plan, catalog: catalog, budget: budget)
        let received = try WatchPlan.decode(compact.plan)
        #expect(received == base)
        #expect(compact.catalog == nil)
        #expect(compact.plan.count <= budget)
        #expect(throws: WatchPlanBuilder.PayloadError.self) {
            try WatchPlanBuilder.payload(plan: plan, catalog: catalog, budget: 1)
        }
        let normal = try WatchPlanBuilder.payload(plan: plan, catalog: catalog)
        let routines = try WatchRoutineCatalog.decompress(#require(normal.catalog))
        #expect(routines.routines.map(\.session) == catalog.routines.map(\.session))
        #expect(normal.plan.count + (normal.catalog?.count ?? 0) <= 60_000)
    }

    @Test("La misma ficha cambia de kilos a libras y limita el texto por bytes sin romper emojis")
    func exerciseCardUnits() throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) {
            let h = try harness()
            let kg = try #require(h.model.watchDisplay.exerciseDetail)
            WeightDisplay.publish(.pounds)
            let lb = try #require(h.model.watchDisplay.exerciseDetail)
            #expect(kg.last?.contains("kg") == true)
            #expect(lb.last?.contains("lb") == true)
            #expect(kg.history.first?.contains("kg") == true)
            #expect(lb.history.first?.contains("lb") == true)
            #expect(kg.last != lb.last)
            #expect(kg.history != lb.history)
            #expect(WatchExerciseCards.clipped("ñ🏋️‍♀️", bytes: 5) == "ñ")
        }
    }

    @Test("La ficha por tiempo muestra duración y carga de la misma serie, sin repeticiones")
    func exerciseCardTimed() throws {
        let context = try makeContext()
        let exercise = Exercise(key: "timed-loaded", name: "Paseo", nameEN: "Walk", muscle: .legs, load: .dumbbells)
        exercise.measure = .weightAndTime
        context.insert(exercise)
        for (days, seconds, weight) in [(2, 75, 20.0), (1, 45, 30.0)] {
            let start = canvasToday.addingTimeInterval(-Double(days) * 86400)
            let workout = Workout(startedAt: start, routineName: "Test", routineKey: "test", type: .full)
            workout.endedAt = start.addingTimeInterval(120)
            context.insert(workout)
            let set = WorkoutSet()
            set.kindRaw = SetKind.timed.rawValue
            set.exercise = exercise
            set.seconds = seconds
            set.weight = weight
            set.workout = workout
            context.insert(set)
        }
        try context.save()
        let cards = WatchExerciseCards(context: context, history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
        let detail = cards.card(exercise, note: nil, today: [exercise.key])
        #expect(detail.last == SessionText.timed(45, weight: 30))
        #expect(detail.best == SessionText.timed(75, weight: 20))
        #expect(detail.history.count == 2)
        #expect(detail.oneRepMax == nil && detail.change30Days == nil)
        #expect(detail.history.first?.contains(SessionText.timed(45, weight: 30)) == true)
    }

    @Test("El reloj abre la ficha de técnica sin mover la serie ni sobrescribir otra hoja")
    func openExerciseVideo() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let key = try #require(h.model.currentExercise?.exerciseID)
        #expect(h.receiver.handle(.action(.openExerciseVideo(key: "otro"))) == .ignored)
        let action = WatchAction.openExerciseVideo(key: key)
        let request = WatchMessage.action(action)
        #expect(try h.receiver.handle(WatchMessage.decode(request.encoded())) == .acted(action))
        #expect(h.model.destination == .exerciseInfo(slot: ref.slot))
        h.model.destination = .note(slot: ref.slot)
        #expect(h.receiver.handle(request) == .ignored)
        #expect(h.model.destination == .note(slot: ref.slot))
        #expect(h.model.current == ref)
        #expect(h.model.session.logs.isEmpty)
    }

    @Test("El reloj recibe la serie, la carga de ahora, la vez pasada y los puntos; al marcar, el descanso con su fin")
    func displayFollowsTheSession() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let d = try #require(h.model.watchState.display)
        #expect(d.phase == .working)
        #expect(d.ref == ref)
        #expect(d.exercise == h.model.currentExercise?.name)
        #expect(d.setNumber == ref.index + 1)
        #expect(d.load == WatchLoad(weight: h.model.draftWeight, reps: h.model.draftReps))
        #expect(d.trainingType == h.model.type.rawValue)
        #expect(d.dots.first == .current)
        h.model.primaryAction()
        let resting = try #require(h.watch.states.last?.display)
        #expect(resting.phase == .resting)
        #expect(resting.rest?.startedAt == h.clock.now)
        #expect(resting.ref == h.model.current, "En el descanso, la serie que sigue")
        h.model.finish()
        #expect(h.watch.states.last?.display?.phase == .finished)
    }

    // MARK: Botones del reloj

    @Test("\"Hecha\" en el reloj marca la serie a mano, como el botón; si el iPhone ya avanzó, no marca otra")
    func doneFromWatch() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        #expect(h.receiver.handle(.action(.complete(ref: ref))) == .acted(.complete(ref: ref)))
        #expect(h.model.session.log(ref)?.source == .manual)
        #expect(h.model.isResting)
        #expect(h.receiver.handle(.action(.complete(ref: ref))) == .ignored, "La de antes ya no es la que toca")
    }

    @Test("S10: «Parar» antes en el reloj en una serie por tiempo guarda los segundos que duró; sin segundos, lo planeado")
    func timedSecondsFromWatch() throws {
        let context = try makeContext()
        var draft = RoutineDraft(type: .full)
        draft.name = "Core"
        let plank = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "plank" })).first)
        draft.add(plank, last: nil)
        draft.items[draft.items.count - 1].sets = [SetSpec.timed(seconds: 45), .timed(seconds: 45)]
            .map(RoutineDraft.DraftSet.init(spec:))
        let core = draft.save(into: nil, context: context, now: canvasToday)
        let model = SessionModel(routine: core, context: context, clock: TestClock(canvasToday))
        model.activity = RecordingSink()
        let receiver = WatchSetReceiver(session: { model })
        let first = try #require(model.current)
        #expect(receiver.handle(.action(.complete(ref: first, seconds: 22))) != .ignored)
        #expect(model.session.log(first)?.seconds == 22)
        model.endRest(ready: false)
        let second = try #require(model.current)
        #expect(receiver.handle(.action(.complete(ref: second))) != .ignored)
        #expect(model.session.log(second)?.seconds == 45, "Un reloj de antes no manda segundos: queda lo planeado")
    }

    @Test("El reloj registra y corrige los segundos reales aunque la sesión esté abierta en el teléfono")
    func offlineTimedLog() throws {
        let context = try makeContext()
        var draft = RoutineDraft(type: .full)
        draft.name = "Core"
        let plank = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "plank" })).first)
        draft.add(plank, last: nil)
        draft.items[0].sets = [SetSpec.timed(seconds: 45), .timed(seconds: 45)].map(RoutineDraft.DraftSet.init(spec:))
        let core = draft.save(into: nil, context: context, now: canvasToday)
        let model = SessionModel(routine: core, context: context, clock: TestClock(canvasToday))
        var copy = OfflineWorkout(snapshot: try #require(model.watchSnapshot))
        let logged = copy.complete(source: .manual, at: canvasToday, seconds: 22)
        var log = try #require(logged)
        var item = try #require(copy.item(for: log.ref))
        #expect(model.applyFromWatch(item))
        #expect(model.session.log(log.ref)?.seconds == 22)
        log.seconds = 19
        item.id = UUID()
        item.kind = .set(log, target: nil)
        #expect(model.applyFromWatch(item))
        #expect(model.session.log(log.ref)?.seconds == 19)
        #expect(model.session.logs.count == 1)
    }

    @Test("La última serie sin conexión espera el cierre con el tiempo y la corrección del reloj")
    func finalSetWaitsForFinish() throws {
        let context = try makeContext()
        var draft = RoutineDraft(type: .full)
        draft.name = "Core"
        let plank = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "plank" })).first)
        draft.add(plank, last: nil)
        draft.items[0].sets = [SetSpec.timed(seconds: 45)].map(RoutineDraft.DraftSet.init(spec:))
        let routine = draft.save(into: nil, context: context, now: canvasToday)
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: routine, context: context, clock: clock)
        var watch = OfflineWorkout(snapshot: try #require(model.watchSnapshot))
        let logged = watch.complete(source: .manual, at: canvasToday.addingTimeInterval(22), seconds: 22)
        let log = try #require(logged)
        let item = try #require(watch.item(for: log.ref))
        clock.advance(600)
        #expect(model.applyFromWatch(item))
        #expect(!model.isFinished)
        let end = canvasToday.addingTimeInterval(90)
        var close = watch.finish(at: end)
        guard case .finished(var snapshot) = close.kind else { return }
        snapshot.editLog(log.ref, seconds: .some(25))
        close.kind = .finished(snapshot)
        #expect(model.applyFromWatch(close))
        #expect(model.session.log(log.ref)?.seconds == 25)
        #expect(model.session.endedAt == end)
    }

    @Test("El iPhone confirma el toque una vez y un descanso anterior no cambia el actual")
    func confirmsScopedRestControl() throws {
        let h = try harness()
        h.model.primaryAction()
        let rest = try #require(h.model.watchDisplay.rest)
        let before = try #require(rest.endsAt)
        let request = WatchRestRequest(workout: h.model.watchWorkoutID, startedAt: rest.startedAt, nextSet: h.model.current,
                                       pressedAt: h.clock.now, change: .adjust(seconds: 30))
        let action = WatchAction.restControl(request)
        #expect(h.receiver.handle(.action(action)) == .acted(action))
        #expect(h.model.watchDisplay.rest?.endsAt == before.addingTimeInterval(30))
        #expect(h.watch.states.last?.acknowledgedRestRequests == [request.id])
        #expect(h.receiver.handle(.action(action)) == .stateSent)
        #expect(h.model.watchDisplay.rest?.endsAt == before.addingTimeInterval(30))

        let stale = WatchRestRequest(workout: h.model.watchWorkoutID, startedAt: rest.startedAt.addingTimeInterval(-60),
                                    nextSet: h.model.current, pressedAt: h.clock.now, change: .skip)
        #expect(h.receiver.handle(.action(.restControl(stale))) == .stateSent)
        #expect(h.model.isResting)
    }

    @Test("H25: «Deshacer» del reloj justo después de «Saltar ejercicio» regresa el ejercicio")
    func undoSkipFromWatch() throws {
        let h = try harness()
        let slot = try #require(h.model.current?.slot)
        #expect(h.receiver.handle(.action(.skipExercise(slot: slot))) != .ignored)
        #expect(h.model.current?.slot != slot)
        #expect(h.receiver.handle(.action(.undo(ref: nil))) != .ignored)
        #expect(h.model.current?.slot == slot, "El salto se deshizo")
    }

    @Test("+30 s y Saltar desde el reloj")
    func restButtons() throws {
        let h = try harness()
        #expect(h.receiver.handle(.action(.skipRest)) == .ignored, "Sin descanso no hay qué saltar")
        h.model.primaryAction()
        let before = try #require(h.model.watchDisplay.rest?.endsAt)
        #expect(h.receiver.handle(.action(.extendRest(seconds: 30))) == .acted(.extendRest(seconds: 30)))
        let after = try #require(h.model.watchDisplay.rest?.endsAt)
        #expect(after.timeIntervalSince(before) == 30)
        #expect(h.receiver.handle(.action(.skipRest)) == .acted(.skipRest))
        #expect(!h.model.isResting)
    }

    @Test("\"No fue una serie\" deshace la serie que contó el reloj y quita su descanso")
    func notASetFromWatch() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let end = h.clock.now.addingTimeInterval(-4)
        let report = WatchSetReport(ref: ref, start: end.addingTimeInterval(-30), end: end, estimatedReps: 10, confidence: 0.8,
                                    repConfidence: 0.8, mobility: .moving)
        h.receiver.handle(.setDetected(report))
        #expect(h.model.session.log(ref) != nil)
        #expect(h.receiver.handle(.review(setID: report.id, review: .notASet)) == .reviewed(ref))
        #expect(h.model.session.log(ref) == nil)
        #expect(h.model.current == ref)
        #expect(!h.model.isResting)
    }

    @Test("Pausar, seguir, cambiar de ejercicio, el peso con la corona y terminar desde el reloj")
    func controlsFromWatch() throws {
        let h = try harness()
        #expect(h.receiver.handle(.action(.pause)) == .acted(.pause))
        #expect(h.model.isPaused)
        #expect(h.model.watchDisplay.clockPausedAt != nil)
        #expect(h.receiver.handle(.action(.resume)) == .acted(.resume))
        #expect(!h.model.isPaused)
        let weight = h.model.draftWeight + 5
        h.receiver.handle(.action(.setWeight(weight)))
        #expect(h.model.watchDisplay.load.weight == weight)
        let rows = try #require(h.model.watchDisplay.exercises)
        #expect(rows.first?.isCurrent == true)
        if let other = rows.dropFirst().first {
            h.receiver.handle(.action(.startExercise(slot: other.slot)))
            #expect(h.model.current?.slot == other.slot)
        }
        h.model.primaryAction()
        #expect(h.receiver.handle(.action(.finish)) == .acted(.finish))
        #expect(h.model.isFinished)
        #expect(h.model.watchDisplay.summary?.sets == 1)
    }

    @Test("DES-A: «No guardar…» en el final del reloj descarta la sesión del iPhone y le avisa al reloj")
    func discardFromWatchFinal() throws {
        let h = try harness()
        h.model.primaryAction()
        #expect(h.receiver.handle(.action(.finish)) == .acted(.finish))
        #expect(h.receiver.handle(.action(.discard())) == .acted(.discard()))
        #expect(h.model.isDiscarded)
        #expect(h.watch.ended.last == false, "El reloj tira su entrenamiento de Salud")
        #expect(h.receiver.handle(.action(.save(effort: nil))) == .ignored, "Ya descartada, no se guarda")
    }

    @Test("LIB-A: el iPhone reconoce cada básico que el reloj ofrece en Libre (el mismo catálogo)")
    func watchBasicsExist() throws {
        let h = try harness()
        for basic in WatchText.basicExercises {
            #expect(h.receiver.handle(.action(.addExercise(key: basic.key))) == .acted(.addExercise(key: basic.key)),
                    "\(basic.key) no está en el catálogo del iPhone")
        }
    }

    @Test("CO1: en el descanso la corona prepara el peso de la serie que sigue, y el reloj lo ve")
    func crownDuringRest() throws {
        let h = try harness()
        h.model.primaryAction()
        #expect(h.model.isResting)
        let next = try #require(h.model.current)
        let weight = h.model.draftWeight + 2.5
        #expect(h.receiver.handle(.action(.setWeight(weight))) == .acted(.setWeight(weight)))
        #expect(h.model.isResting, "El descanso sigue")
        #expect(h.model.current == next)
        #expect(h.model.watchDisplay.load.weight == weight)
    }

    @Test("El peso de la corona que llega cuando el iPhone ya va en otra serie no cambia la que sigue")
    func lateCrownWeight() throws {
        let h = try harness()
        let before = try #require(h.model.current)
        h.model.primaryAction()
        #expect(h.model.current != before)
        let weight = h.model.draftWeight
        #expect(h.receiver.handle(.action(.setWeight(weight + 20, ref: before))) == .stateSent)
        #expect(h.model.draftWeight == weight)
        let now = WatchAction.setWeight(weight + 2.5, ref: h.model.current)
        #expect(h.receiver.handle(.action(now)) == .acted(now))
        #expect(h.model.draftWeight == weight + 2.5)
    }

    @Test("\"Cambiar\" en el reloj corrige el peso y las reps: queda corregida y guardada")
    func changeFromWatch() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let end = h.clock.now.addingTimeInterval(-4)
        let report = WatchSetReport(ref: ref, start: end.addingTimeInterval(-30), end: end, estimatedReps: 10, confidence: 0.8,
                                    repConfidence: 0.8, mobility: .moving)
        h.receiver.handle(.setDetected(report))
        let weight = try #require(h.model.session.log(ref)?.performance.weight) - 2.5
        #expect(h.receiver.handle(.review(setID: report.id, review: .correctedLoad(weight: weight, reps: 8))) == .reviewed(ref))
        let log = try #require(h.model.session.log(ref))
        #expect(log.performance == SetPerformance(weight: weight, reps: 8))
        #expect(log.source == .watchCorrected)
        let stored = try h.context.fetch(FetchDescriptor<WorkoutSet>())
            .first { $0.slot == ref.slot && $0.setIndex == ref.index && $0.workout?.endedAt == nil }
        #expect(stored?.weight == weight)
        #expect(stored?.repSource == .watchCorrected)
    }

    // MARK: Ninguna serie se pierde ni se guarda mal (rondas)

    @Test("La última serie espera a la pregunta del reloj: se corrige y el reloj manda el fin; un reloj de antes termina igual")
    func lastSetHoldsTheFinish() throws {
        for holds in [true, false] {
            let h = try harness()
            while h.model.session.logs.count < 200, let ref = h.model.current {
                var probe = h.model.session
                probe.logCurrent(.target(try #require(probe.spec(ref)), source: .manual), at: h.clock.now)
                if probe.current == nil { break }
                h.model.complete(finishOnLast: false)
            }
            let last = try #require(h.model.current)
            h.receiver.handle(.action(.complete(ref: last, holdsFinish: holds ? true : nil)))
            #expect(h.model.isFinished == !holds)
            guard holds else { continue }
            // En Empuje B la última es un drop: la pregunta es por su último tramo.
            func asked() -> Int? { h.model.session.log(last).flatMap { $0.dropSegments.last?.reps ?? $0.performance.reps } }
            h.receiver.handle(.action(.adjust(ref: last, reps: 3)))
            #expect(asked() == 3)
            h.receiver.handle(.action(.finish))
            #expect(h.model.isFinished)
            #expect(asked() == 3)
        }
    }

    @Test("Corregir el peso desde el reloj corrige las series que faltan, como en el iPhone")
    func watchCorrectionCarries() throws {
        let h = try harness()
        while h.model.currentSpec?.kind.isWorking != true { h.model.complete(); h.model.endRest(ready: false) }
        let ref = try #require(h.model.current)
        let planned = h.model.draftWeight
        h.receiver.handle(.action(.complete(ref: ref)))
        let next = SetRef(slot: ref.slot, index: ref.index + 1)
        #expect(h.model.session.spec(next)?.weight == planned)
        h.receiver.handle(.action(.adjust(ref: ref, reps: 8, weight: planned - 5)))
        #expect(h.model.session.spec(next)?.weight == planned - 5)
        if h.model.current == next { #expect(h.model.draftWeight == planned - 5, "La placa también") }
    }

    private func routine(_ context: ModelContext, exercise key: String, weight: Double) throws -> Routine {
        var draft = RoutineDraft(type: .full)
        draft.name = "Prueba"
        let exercise = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first)
        draft.add(exercise, last: nil)
        draft.items[0].sets = Array(repeating: SetSpec(weight: weight, reps: 8), count: 3).map(RoutineDraft.DraftSet.init(spec:))
        return draft.save(into: nil, context: context, now: canvasToday)
    }

    @Test("Con ayuda de la máquina, el peso que manda el reloj conserva la ayuda")
    func assistanceFromWatch() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try routine(context, exercise: "pull-up", weight: -25), context: context, clock: TestClock(canvasToday))
        model.activity = RecordingSink()
        #expect(model.isBodyweightNow)
        let receiver = WatchSetReceiver(session: { model })
        receiver.handle(.action(.setWeight(-22.5)))
        #expect(model.draftWeight == -22.5)
        let ref = try #require(model.current)
        receiver.handle(.action(.complete(ref: ref)))
        #expect(model.session.log(ref)?.performance.weight == -22.5)
    }

    @Test("Sin peso elegido, el reloj lo pide (con y sin iPhone); con tu peso o un 0 a propósito, no")
    func watchAsksForWeight() throws {
        let context = try makeContext()
        // Primera vez: con historial, la app propone el peso de siempre y no hay nada que pedir.
        for workout in try context.fetch(FetchDescriptor<Workout>()) { context.delete(workout) }
        try context.save()
        let bench = SessionModel(routine: try routine(context, exercise: "bench-press", weight: 0), context: context, clock: TestClock(canvasToday))
        bench.activity = RecordingSink()
        try #require(bench.weightMissing)
        #expect(bench.watchDisplay.needsWeight == true)
        #expect(OfflineWorkout(snapshot: try #require(bench.watchSnapshot)).display.needsWeight == true)
        bench.setWeightFromWatch(0)
        #expect(bench.watchDisplay.needsWeight != true)
        #expect(OfflineWorkout(snapshot: try #require(bench.watchSnapshot)).display.needsWeight != true)
        let pull = SessionModel(routine: try routine(context, exercise: "pull-up", weight: 0), context: context, clock: TestClock(canvasToday))
        #expect(pull.watchDisplay.needsWeight != true)
        #expect(pull.watchSnapshot?.weightless == nil)
    }

    @Test("El esfuerzo elegido en el reloj sin iPhone llega al historial, sin duplicar nada")
    func effortArrives() throws {
        let context = try makeContext()
        let items = try offlineItems(context: context)
        for item in items { WatchOfflineImporter.apply(item, context: context) }
        var again = try #require(items.last)
        again.id = UUID()
        again.effort = EffortLevel.hard.rawValue
        #expect(WatchOfflineImporter.apply(again, context: context) != .failed)
        let workout = try #require(try offlineWorkouts(context).first)
        #expect(workout.effort == .hard)
        #expect(try offlineWorkouts(context).count == 1 && workout.sortedSets.count == 3)
    }

    // MARK: La rutina que baja

    @Test("Baja la rutina de hoy y la siguiente, planeadas como al empezar; el reloj la puede empezar sin iPhone")
    func planGoesDown() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>())
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday)
        let today = try #require(plan.today)
        #expect(today.key == WeekPlan.plannedRoutineKey(on: canvasToday, routines: routines))
        #expect(WeekPlan.calendar.isDate(today.day, inSameDayAs: canvasToday))
        let next = try #require(plan.next)
        #expect(next.day > today.day)
        // Lo mismo que arma "Empezar" en el iPhone.
        let model = SessionModel(routine: try #require(routines.first { $0.key == today.key }), context: context,
                                 clock: TestClock(canvasToday))
        #expect(today.session.exercises.map(\.exerciseID) == model.session.exercises.map(\.exerciseID))
        #expect(today.session.exercises.map(\.sets) == model.session.exercises.map(\.sets))
        // Viaja por WatchConnectivity y el reloj empieza con ella.
        let received = try WatchPlan.decode(plan.encoded())
        let workout = OfflineWorkout(routine: try #require(received.routine(on: canvasToday)), unit: received.unit,
                                     startedAt: canvasToday)
        #expect(workout.display.exercise == model.currentExercise?.name)
        #expect(workout.display.load.weight == model.currentSpec?.weight)
    }

    // MARK: Sin iPhone

    /// Un entrenamiento del reloj sin iPhone: tres series (la segunda contada por el reloj y corregida) y el fin.
    func offlineItems(context: ModelContext) throws -> [WatchOfflineItem] {
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday)
        let start = canvasToday.addingTimeInterval(600)
        var workout = OfflineWorkout(routine: try #require(plan.today), unit: plan.unit, startedAt: start)
        var items: [WatchOfflineItem] = []
        let firstLogged = workout.complete(source: .manual, at: start.addingTimeInterval(60))
        let first = try #require(firstLogged)
        items.append(try #require(workout.item(for: first.ref)))
        let secondLogged = workout.complete(reps: 9, source: .watchAutomatic, at: start.addingTimeInterval(240))
        let second = try #require(secondLogged)
        workout.review(second.ref, .corrected(reps: 8))
        items.append(try #require(workout.item(for: second.ref)))
        let thirdLogged = workout.complete(source: .manual, at: start.addingTimeInterval(420))
        let third = try #require(thirdLogged)
        items.append(try #require(workout.item(for: third.ref)))
        items.append(workout.finish(at: start.addingTimeInterval(500)))
        return items
    }

    func offlineWorkouts(_ context: ModelContext) throws -> [Workout] {
        let start = canvasToday.addingTimeInterval(600)
        return try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start }))
    }

    @Test("La cola del reloj llega al historial: un entrenamiento con sus series, el origen y el fin")
    func queueArrives() throws {
        let context = try makeContext()
        let items = try offlineItems(context: context)
        for item in items { WatchOfflineImporter.apply(item, context: context) }
        let workout = try #require(try offlineWorkouts(context).first)
        #expect(try offlineWorkouts(context).count == 1)
        #expect(workout.sortedSets.count == 3)
        #expect(workout.sortedSets.map(\.repSource) == [.manual, .watchCorrected, .manual])
        #expect(workout.sortedSets[1].reps == 8)
        #expect(workout.sortedSets.allSatisfy { $0.exercise != nil })
        #expect(workout.endedAt == canvasToday.addingTimeInterval(1100))
        #expect(workout.session?.logs.count == 3, "La sesión completa queda para el historial")
    }

    @Test("Lo que llega dos veces (reenvío al volver) no se duplica; una corrección reemplaza")
    func noDuplicates() throws {
        let context = try makeContext()
        let items = try offlineItems(context: context)
        for item in items { WatchOfflineImporter.apply(item, context: context) }
        // El reloj reenvía todo (el sistema perdió la cola o la app se reinstaló).
        for item in items { #expect(WatchOfflineImporter.apply(item, context: context) == .unchanged) }
        #expect(try offlineWorkouts(context).count == 1)
        #expect(try offlineWorkouts(context).first?.sortedSets.count == 3)
        // Una corrección posterior de la misma serie: se actualiza, no se agrega.
        var corrected = items[0]
        corrected.id = UUID()
        if case .set(var log, let target) = corrected.kind {
            log.performance.reps -= 1
            log.source = .watchCorrected
            corrected.kind = .set(log, target: target)
        }
        #expect(WatchOfflineImporter.apply(corrected, context: context) == .updated)
        #expect(try offlineWorkouts(context).first?.sortedSets.count == 3)
    }

    @Test("El cierre conserva la corrección final y no revive una serie deshecha si llegan originales tarde")
    func closedSnapshotWins() throws {
        let context = try makeContext()
        let items = try offlineItems(context: context)
        let order = WatchItemOrder(defaults: nil)
        var original = items[0]
        var log = try #require(original.setLog)
        log.performance.reps = 8
        original.kind = .set(log, target: nil)
        original.issuedAt = canvasToday
        var close = try #require(items.last)
        guard case .finished(var snapshot) = close.kind else { return }
        snapshot.editLog(log.ref, performance: SetPerformance(weight: log.performance.weight, reps: 10))
        _ = snapshot.undoLast()
        close.kind = .finished(snapshot)
        close.issuedAt = canvasToday.addingTimeInterval(1200)
        func deliver(_ item: WatchOfflineItem) -> Bool {
            order.receive(item, now: canvasToday) { WatchOfflineImporter.apply(item, context: context) != .failed }
        }
        #expect(deliver(original))
        #expect(!order.persistedFinish(close, context: context))
        #expect(deliver(close))
        #expect(order.persistedFinish(close, context: context))
        #expect(deliver(close))
        #expect(order.persistedFinish(close, context: context))
        original.id = UUID()
        #expect(deliver(original))
        var undone = items[2]
        undone.issuedAt = canvasToday.addingTimeInterval(1)
        #expect(deliver(undone))
        undone.id = UUID()
        undone.issuedAt = nil
        #expect(deliver(undone))
        let stored = try #require(try offlineWorkouts(context).first)
        #expect(stored.sortedSets.count == 2)
        #expect(stored.sortedSets.first?.reps == 10)
    }

    @Test("Una serie sin relación recupera el ejercicio al recibirlo de nuevo sin duplicarse")
    func offlineLinkRecovery() throws {
        let context = try makeContext()
        let items = try offlineItems(context: context)
        let item = items[0]
        #expect(WatchOfflineImporter.apply(item, context: context) == .inserted)
        let stored = try #require(try offlineWorkouts(context).first)
        let set = try #require(stored.sortedSets.first)
        set.exercise = nil
        try context.save()
        #expect(WatchOfflineImporter.apply(item, context: context) == .updated)
        #expect(set.exercise?.key == item.setLog?.exerciseID)
        #expect(stored.sortedSets.count == 1)
    }

    @Test("El cierre solo reconstruye las series aunque los mensajes anteriores se hayan perdido")
    func finishBeforeSets() throws {
        let context = try makeContext()
        let items = try offlineItems(context: context)
        let end = try #require(items.last)
        #expect(WatchOfflineImporter.apply(end, context: context) == .finished)
        let saved = try #require(try offlineWorkouts(context).first)
        #expect(saved.sortedSets.map(\.reps) == items.compactMap { $0.setLog?.performance.reps })
        #expect(saved.sortedSets.allSatisfy { $0.exercise != nil })
        for item in items { #expect(WatchOfflineImporter.apply(item, context: context) == .unchanged) }
        #expect(saved.sortedSets.count == 3)
    }

    @Test("Las series pueden llegar en desorden o antes del fin: el entrenamiento se arma igual")
    func outOfOrder() throws {
        let context = try makeContext()
        let items = try offlineItems(context: context)
        #expect(WatchOfflineImporter.apply(items[2], context: context) == .inserted)
        #expect(try offlineWorkouts(context).first?.endedAt == nil, "Sin el fin, sigue abierto")
        for item in items.reversed() { WatchOfflineImporter.apply(item, context: context) }
        #expect(try offlineWorkouts(context).first?.sortedSets.count == 3)
        #expect(try offlineWorkouts(context).first?.endedAt != nil)
    }

    // MARK:

    @Test("HS1: después de «Hecha», la corona corrige las reps de esa serie; «Deshacer» la quita si es la última")
    func adjustAndUndoFromWatch() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        #expect(h.receiver.handle(.action(.complete(ref: ref))) == .acted(.complete(ref: ref)))
        let planned = try #require(h.model.session.log(ref)?.performance.reps)
        #expect(h.receiver.handle(.action(.adjust(ref: ref, reps: planned - 2))) == .acted(.adjust(ref: ref, reps: planned - 2)))
        #expect(h.model.session.log(ref)?.performance.reps == planned - 2)
        #expect(h.model.session.log(ref)?.source == .manual, "Sigue siendo tuya")
        #expect(h.receiver.handle(.action(.adjust(ref: ref, reps: planned - 2))) == .ignored, "Igual: nada que cambiar")
        // CORREGIR-A: también el peso.
        let weight = try #require(h.model.session.log(ref)?.performance.weight) + 2.5
        #expect(h.receiver.handle(.action(.adjust(ref: ref, reps: planned, weight: weight)))
            == .acted(.adjust(ref: ref, reps: planned, weight: weight)))
        #expect(h.model.session.log(ref)?.performance == SetPerformance(weight: weight, reps: planned))
        #expect(h.receiver.handle(.action(.undo(ref: ref))) == .acted(.undo(ref: ref)))
        #expect(h.model.session.log(ref) == nil)
        #expect(h.model.current == ref, "Vuelve a ser la que toca")
    }

    @Test("CT1: deshacer solo la última; otra serie y saltar el ejercicio desde el reloj")
    func trainingControlsFromWatch() throws {
        let h = try harness()
        let first = try #require(h.model.current)
        h.model.primaryAction()
        h.model.endRest(ready: false)
        h.model.primaryAction()
        #expect(h.receiver.handle(.action(.undo(ref: first))) == .ignored, "Ya hay otra después")
        #expect(h.receiver.handle(.action(.undo(ref: nil))) != .ignored)
        #expect(h.model.session.logs.count == 1)
        let slot = first.slot
        let before = try #require(h.model.session.exercise(slot)?.sets.count)
        #expect(h.receiver.handle(.action(.addSet(slot: slot))) == .acted(.addSet(slot: slot)))
        #expect(h.model.session.exercise(slot)?.sets.count == before + 1)
        h.model.endRest(ready: false)
        #expect(h.receiver.handle(.action(.skipExercise(slot: slot))) == .acted(.skipExercise(slot: slot)))
        #expect(h.model.current?.slot != slot)
        #expect(h.receiver.handle(.action(.skipExercise(slot: slot))) == .ignored, "Ya no le queda nada")
    }

    @Test("CT1: lo que aprende el reloj baja con el plan; un plan de antes se sigue leyendo")
    func optionsTravelWithThePlan() throws {
        let plan = WatchPlan(createdAt: canvasToday, unit: .kilograms, today: nil, next: nil,
                             options: WatchOptions(marksAlone: true, recordsMotion: false))
        #expect(try WatchPlan.decode(plan.encoded()).options == plan.options)
        let old = #"{"createdAt":0,"unit":"kilograms"}"#
        #expect(try WatchPlan.decode(Data(old.utf8)).options == nil)
    }

    @Test("Deshacer sin iPhone: la serie que ya llegó se quita, y al terminar no queda nada que no esté en la sesión")
    func offlineUndoArrives() throws {
        let context = try makeContext()
        let items = try offlineItems(context: context)
        for item in items { WatchOfflineImporter.apply(item, context: context) }
        let workout = try #require(try offlineWorkouts(context).first)
        let last = try #require(items.compactMap(\.setLog).last)
        var removed = items[0]
        removed.id = UUID()
        removed.kind = .removed(last.ref)
        #expect(WatchOfflineImporter.apply(removed, context: context) == .updated)
        #expect(workout.sortedSets.count == 2)
        #expect(WatchOfflineImporter.apply(removed, context: context) == .unchanged)
    }

    // MARK: «Vamos con todo»

    @Test("CAMBIAR-A: el reloj cambia el ejercicio, solo hoy, con el peso que proponía la ficha; uno que no propuso, no")
    func replaceFromTheWatch() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let swap = try #require(h.model.watchState.display?.exerciseDetail?.swaps?.first)
        #expect(h.model.watchState.display?.exerciseDetail?.alternatives.first == swap.name)
        // Ni la ficha de la sesión ni las del plan proponen algo que ya haces hoy.
        let today = Set(h.model.session.exercises.map(\.exerciseID))
        #expect(h.model.watchState.display?.exerciseDetail?.swaps?.contains { today.contains($0.key) } == false)
        let routine = try #require(WatchPlanBuilder.plan(context: h.context, now: canvasToday).routine(on: canvasToday))
        let planned = Set(routine.session.exercises.map(\.exerciseID))
        #expect(routine.exerciseDetails?.values.contains { $0.swaps?.contains { planned.contains($0.key) } == true } == false)
        _ = h.receiver.handle(.action(.replaceExercise(slot: ref.slot, key: "no-existe")))
        #expect(h.model.currentExercise?.exerciseID != "no-existe")
        #expect(h.receiver.handle(.action(.replaceExercise(slot: ref.slot, key: swap.key))) != .ignored)
        #expect(h.model.currentExercise?.exerciseID == swap.key)
        // La primera es de calentamiento: el peso de la ficha es el de las de trabajo.
        let work = try #require(h.model.session.exercise(ref.slot)?.sets.filter { $0.kind.isWorking })
        #expect(!work.isEmpty && work.allSatisfy { $0.weight == swap.weight ?? 0 })
        let count = h.model.session.exercises.count
        _ = h.receiver.handle(.action(.replaceExercise(slot: ref.slot, key: swap.key)))
        #expect(h.model.session.exercises.count == count, "Dos toques no lo cambian dos veces")
    }

    @Test("CAMBIAR-A: cambiado sin iPhone, la serie llega con su ejercicio y la sesión del iPhone queda igual")
    func replacedOffline() throws {
        let h = try harness()
        let swap = try #require(h.model.watchState.display?.exerciseDetail?.swaps?.first)
        var copy = OfflineWorkout(snapshot: try #require(h.model.watchState.snapshot))
        let slot = try #require(copy.display.ref?.slot)
        let replaced = copy.replaceExercise(slot, with: swap)
        #expect(replaced != nil)
        copy.setWeight(20)
        let logged = copy.complete(source: .manual, at: h.clock.now)
        let log = try #require(logged)
        #expect(h.model.applyFromWatch(try #require(copy.item(for: log.ref))))
        #expect(h.model.session.logs.map(\.exerciseID) == [swap.key])
        #expect(h.model.session.exercises.map(\.exerciseID) == copy.session.exercises.map(\.exerciseID))
        #expect(h.model.info[swap.key] != nil, "El iPhone sabe cómo se carga")
    }

    @Test("El iPhone cambió el ejercicio y el reloj hizo el de antes: la serie se guarda y la cola no se atora")
    func changedOnBothSides() throws {
        let h = try harness()
        var copy = OfflineWorkout(snapshot: try #require(h.model.watchState.snapshot))
        let slot = try #require(h.model.current?.slot)
        let original = try #require(h.model.currentExercise?.exerciseID)
        let other = try #require(h.model.alternatives(for: slot, reason: .busy).first)
        #expect(h.model.replace(slot, with: other, scope: .today, reason: .busy) != nil)
        let logged = copy.complete(source: .manual, at: h.clock.now)
        let log = try #require(logged)
        #expect(h.model.applyFromWatch(try #require(copy.item(for: log.ref))))
        #expect(h.model.session.logs.map(\.exerciseID) == [original])
        #expect(h.model.session.exercises.contains { $0.exerciseID == other.key })
    }

    @Test("«Deshacer» el ejercicio saltado nunca quita una serie, ni cuando el iPhone ya no puede regresarlo")
    func undoSkipKeepsSets() throws {
        let h = try harness()
        h.model.primaryAction()
        h.model.endRest(ready: false)
        let slot = try #require(h.model.current?.slot)
        #expect(h.receiver.handle(.action(.skipExercise(slot: slot))) != .ignored)
        #expect(h.receiver.handle(.action(.undo(ref: nil, skippedSlot: slot))) != .ignored)
        #expect(h.model.current?.slot == slot)
        _ = h.receiver.handle(.action(.undo(ref: nil, skippedSlot: slot)))
        #expect(h.model.session.logs.count == 1)
    }

    @Test("Un «No guardar» del reloj que llega tarde no toca la sesión de después, ni una con series")
    func lateDiscard() throws {
        let h = try harness()
        #expect(h.receiver.handle(.action(.discard(sentAt: h.model.session.startedAt.addingTimeInterval(-60)))) == .ignored)
        h.model.primaryAction()
        #expect(h.receiver.handle(.action(.discard(sentAt: h.clock.now.addingTimeInterval(60)))) == .ignored)
        #expect(h.model.session.logs.count == 1)
    }

    /// Lo que el reloj hizo con el ejercicio de antes, el iPhone lo cambió y ya terminó: la escena de las tres pruebas de abajo.
    private func closedAfterReplacing() throws -> (h: Harness, copy: OfflineWorkout, log: SetLog, other: String) {
        let h = try harness()
        var copy = OfflineWorkout(snapshot: try #require(h.model.watchState.snapshot))
        let slot = try #require(h.model.current?.slot)
        let other = try #require(h.model.alternatives(for: slot, reason: .busy).first)
        #expect(h.model.replace(slot, with: other, scope: .today, reason: .busy) != nil)
        h.model.primaryAction()
        let logged = copy.complete(source: .manual, at: h.clock.now.addingTimeInterval(1))
        h.model.finish(watchEnd: nil)
        #expect(h.model.isFinished)
        return (h, copy, try #require(logged), other.key)
    }

    @Test("«Salir sin guardar» del reloj que llega con el iPhone en su Fin no borra el entrenamiento")
    func lateDiscardKeepsAFinishedWorkout() throws {
        let h = try harness()
        h.model.primaryAction()
        h.model.finish(watchEnd: nil)
        #expect(h.model.isFinished)
        #expect(h.receiver.handle(.action(.discard(sentAt: h.clock.now.addingTimeInterval(600)))) == .ignored)
        #expect(!h.model.isDiscarded && h.model.session.logs.count == 1)
    }

    @Test("El iPhone cambió el ejercicio y ya terminó: la serie del reloj se guarda aparte, sin tocar la del iPhone")
    func changedThenClosed() throws {
        let (h, copy, log, other) = try closedAfterReplacing()
        let item = try #require(copy.item(for: log.ref))
        #expect(WatchOfflineImporter.apply(item, context: h.context) == .inserted)
        #expect(WatchOfflineImporter.apply(item, context: h.context) == .unchanged, "Dos veces cuenta una")
        let id = h.model.session.startedAt
        let saved = try #require(try h.context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == id })).first)
        #expect(Set(saved.sortedSets.compactMap { $0.exercise?.key }) == [other, log.exerciseID])
        #expect(saved.session?.logs.count == 2 && saved.sortedSets.count == 2)
        // «Seguir entrenando» parte de la sesión que ya la tiene.
        h.model.takeLateSets()
        #expect(h.model.session.logs.count == 2 && h.model.isFinished)
    }

    @Test("«Deshacer» en el reloj quita su serie, no la que el iPhone hizo en ese lugar")
    func undoNeverTakesAnotherExercise() throws {
        let (h, scene, log, other) = try closedAfterReplacing()
        var copy = scene
        let item = try #require(copy.item(for: log.ref))
        let undone = copy.undoLast()
        let removed = try #require(undone)
        #expect(WatchOfflineImporter.apply(removed, context: h.context) == .unchanged)
        let id = h.model.session.startedAt
        let saved = try #require(try h.context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == id })).first)
        #expect(saved.sortedSets.compactMap { $0.exercise?.key } == [other])
        WatchOfflineImporter.apply(item, context: h.context)
        #expect(WatchOfflineImporter.apply(removed, context: h.context) == .updated)
        #expect(saved.sortedSets.compactMap { $0.exercise?.key } == [other] && saved.session?.logs.count == 1)
    }

    @Test("El cierre del reloj llega antes que su serie y el iPhone ya había terminado: la serie entra")
    func finishArrivesFirstAfterThePhoneClosed() throws {
        let h = try harness()
        h.model.primaryAction()
        h.model.endRest(ready: false)
        var copy = OfflineWorkout(snapshot: try #require(h.model.watchState.snapshot))
        h.clock.advance(120)
        h.model.finish(watchEnd: nil)
        let logged = copy.complete(source: .manual, at: h.clock.now)
        let log = try #require(logged)
        var item = try #require(copy.item(for: log.ref))
        item.issuedAt = h.clock.now
        var close = copy.finish(at: h.clock.now.addingTimeInterval(5))
        close.issuedAt = h.clock.now.addingTimeInterval(5)
        let order = WatchItemOrder(defaults: nil)
        func deliver(_ item: WatchOfflineItem) -> Bool {
            order.receive(item, closedHere: WatchOfflineImporter.alreadyClosed(item, context: h.context)) {
                WatchOfflineImporter.apply(item, context: h.context) != .failed
            }
        }
        #expect(WatchOfflineImporter.alreadyClosed(close, context: h.context))
        #expect(deliver(close) && deliver(item))
        let id = h.model.session.startedAt
        let saved = try #require(try h.context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == id })).first)
        #expect(saved.sortedSets.count == 2 && saved.session?.log(log.ref) != nil)
        // Borrado en el historial, una serie que venía en camino no lo revive.
        h.context.delete(saved)
        try h.context.save()
        item.id = UUID()
        #expect(deliver(item))
        #expect(try h.context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == id })) == 0)
    }

    @Test("«Deshacer» en el reloj no quita la serie que el iPhone marcó después en el mismo lugar")
    func undoNeverTakesALaterSet() throws {
        let h = try harness()
        var copy = OfflineWorkout(snapshot: try #require(h.model.watchState.snapshot))
        copy.complete(source: .manual, at: h.clock.now.addingTimeInterval(-120))
        let undone = copy.undoLast()
        var removed = try #require(undone)
        removed.issuedAt = h.clock.now.addingTimeInterval(-60)
        h.model.primaryAction()
        #expect(h.model.applyFromWatch(removed), "Resuelto: la cola no se atora")
        #expect(h.model.session.logs.count == 1)
        h.model.finish(watchEnd: nil)
        #expect(WatchOfflineImporter.apply(removed, context: h.context) == .unchanged)
        #expect(h.model.session.logs.count == 1)
    }

    @Test("Terminar en el reloj sin ninguna serie no deja un entrenamiento vacío en el historial")
    func emptyFinishCreatesNothing() throws {
        let h = try harness()
        var copy = OfflineWorkout(snapshot: try #require(h.model.watchState.snapshot))
        var close = copy.finish(at: h.clock.now)
        close.workoutStart = h.clock.now.addingTimeInterval(5000)
        let before = try h.context.fetchCount(FetchDescriptor<Workout>())
        #expect(WatchOfflineImporter.apply(close, context: h.context) == .unchanged)
        #expect(try h.context.fetchCount(FetchDescriptor<Workout>()) == before)
    }

    @Test("DISCOS-A: los discos del gimnasio viajan solo con ejercicios de barra")
    func platesTravelWithBarbells() throws {
        let h = try harness()
        let cards = WatchExerciseCards(context: h.context, history: TrainingHistory(context: h.context, before: canvasToday), now: canvasToday)
        for exercise in try h.context.fetch(FetchDescriptor<Exercise>()).prefix(60) {
            let card = cards.card(exercise, note: nil, today: [exercise.key])
            #expect((card.plates != nil) == (exercise.loadKind == .barbell && !exercise.isBodyweight && !exercise.measure.isTimed))
        }
    }

    @Test("El peso cambiado en el iPhone llega al reloj sin esperar a la siguiente serie")
    func draftReachesTheWatch() async throws {
        let h = try harness()
        h.model.setWeight(41)
        try await Task.sleep(for: .milliseconds(700))
        #expect(h.watch.states.last?.display?.load.weight == 41)
    }

    // MARK: - La copia viva

    @Test("AR3: el estado lleva la copia viva; el reloj dibuja lo mismo que el iPhone")
    func liveCopyMatchesThePhone() throws {
        let h = try harness()
        h.model.primaryAction()
        h.model.endRest(ready: false)
        let snapshot = try #require(h.model.watchState.snapshot)
        #expect(snapshot.session.startedAt == h.model.session.startedAt)
        let copy = OfflineWorkout(snapshot: snapshot)
        #expect(copy.display.ref == h.model.watchDisplay.ref)
        #expect(copy.display.setNumber == h.model.watchDisplay.setNumber)
        #expect(copy.display.dots == h.model.watchDisplay.dots)
    }

    @Test("AR3: lo que el reloj marcó sin conexión cae en su serie de la sesión abierta, una sola vez")
    func watchItemsLandInTheOpenSession() throws {
        let h = try harness()
        var copy = OfflineWorkout(snapshot: try #require(h.model.watchState.snapshot))
        let loggedFirst = copy.complete(reps: 7, weight: 30, source: .manual, at: h.clock.now)
        let first = try #require(loggedFirst)
        let item = try #require(copy.item(for: first.ref))
        #expect(h.model.owns(item))
        #expect(h.model.applyFromWatch(item))
        #expect(h.model.session.log(first.ref)?.performance == SetPerformance(weight: 30, reps: 7))
        #expect(h.model.applyFromWatch(item), "Llega dos veces")
        #expect(h.model.session.logs.count == 1)
        // Una que no es la que toca en el iPhone también cae en su lugar.
        copy.endRest()
        copy.skipExercise(first.ref.slot)
        let loggedOther = copy.complete(source: .manual, at: h.clock.now)
        let other = try #require(loggedOther)
        #expect(h.model.current?.slot == first.ref.slot)
        #expect(h.model.applyFromWatch(try #require(copy.item(for: other.ref))))
        #expect(h.model.session.log(other.ref) != nil)
        // Deshacer en el reloj.
        var removed = item
        removed.id = UUID()
        removed.kind = .removed(other.ref)
        #expect(h.model.applyFromWatch(removed))
        #expect(h.model.session.log(other.ref) == nil)
        // Otro entrenamiento no es de esta sesión.
        var foreign = item
        foreign.workoutStart = h.model.session.startedAt.addingTimeInterval(-3600)
        #expect(!h.model.owns(foreign))
    }
}

/// Companion e independiente (análisis y sus arreglos): el iPhone y el reloj hablan del mismo
/// entrenamiento, nada se queda colgado y en Salud y en el historial queda uno solo.
@MainActor
@Suite("Apple Watch: companion e independiente")
struct WatchIndependencePhoneTests {
    func session(_ context: ModelContext, clock: TestClock) throws -> SessionModel {
        SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
    }

    /// Lo que el reloj lleva solo: la rutina de hoy, empezada a las 10:00 con una serie.
    func watchWorkout(_ context: ModelContext, sets: Int = 1) throws -> OfflineWorkout {
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday)
        let start = canvasToday.addingTimeInterval(600)
        var workout = OfflineWorkout(routine: try #require(plan.today), unit: plan.unit, startedAt: start)
        for i in 0..<sets { workout.complete(source: .manual, at: start.addingTimeInterval(TimeInterval(60 * (i + 1)))) }
        workout.endRest()
        return workout
    }

    @Test("G1: «Empezar» en el reloj abre la rutina que enseñaba el reloj; si no hay nada que abrir, el reloj sigue solo")
    func startOpensTheWatchRoutine() {
        var asked: [String?] = []
        var replies: [WatchMessage] = []
        let receiver = WatchSetReceiver(session: { nil }, startToday: { asked.append($0); return nil }, reply: { replies.append($0) })
        #expect(receiver.handle(.startRequested(WatchStartRequest(routineKey: "pierna-a"))) == .declined)
        #expect(asked == ["pierna-a"])
        #expect(replies == [.startDeclined], "El reloj no se queda esperando: sigue con su rutina")
    }

    @Test("G2: el reloj empezó sin iPhone; al volver, el iPhone toma su sesión (con sus series) en vez de abrir otra")
    func phoneAdoptsTheWatchSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday.addingTimeInterval(900))
        let watch = try watchWorkout(context)
        var open: SessionModel?
        var replies: [WatchMessage] = []
        let receiver = WatchSetReceiver(session: { open }, reply: { replies.append($0) })
        receiver.adopt = { workout in
            guard let record = try? WatchOfflineImporter.adopt(workout, context: context) else { return nil }
            open = SessionModel(resuming: record, context: context, clock: clock)
            return open
        }
        #expect(receiver.handle(.startRequested(WatchStartRequest(routineKey: watch.routineKey, workout: watch))) == .adopted)
        let model = try #require(open)
        #expect(model.owns(watch.workoutID))
        #expect(model.session.logs.count == 1)
        guard case .state(let state)? = replies.last else { Issue.record("No contestó"); return }
        #expect(state.workout == watch.workoutID, "El reloj reconoce la respuesta como su sesión")
        // Lo que siga llegando de la cola cae en esa sesión, sin duplicar.
        let start = watch.startedAt
        let workouts = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start }))
        #expect(workouts.count == 1)
        #expect(workouts.first?.sortedSets.count == 1)
        // Otra vez (reconectó de nuevo): ya es la suya.
        #expect(receiver.handle(.startRequested(WatchStartRequest(routineKey: watch.routineKey, workout: watch))) == .stateSent)
    }

    @Test("G2: si el iPhone abrió una sesión vacía mientras el reloj entrenaba, se queda la del reloj; con series, quedan las dos y el iPhone guarda la suya")
    func phoneSessionMeetsWatchSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday.addingTimeInterval(900))
        let watch = try watchWorkout(context)
        let empty = try session(context, clock: clock)
        var open: SessionModel? = empty
        var dropped = false
        let receiver = WatchSetReceiver(session: { open })
        receiver.dropEmpty = { _ in dropped = true; open = nil }
        receiver.adopt = { _ in open = empty; return empty }
        #expect(receiver.handle(.startRequested(WatchStartRequest(routineKey: watch.routineKey, workout: watch))) == .adopted)
        #expect(dropped)

        let busy = try session(context, clock: clock)
        busy.primaryAction()
        busy.watchRecords = true
        let other = WatchSetReceiver(session: { busy })
        #expect(other.handle(.startRequested(WatchStartRequest(routineKey: watch.routineKey, workout: watch))) == .stateSent)
        #expect(!busy.watchRecords, "El reloj mide otra sesión: el iPhone guarda la suya en Salud")
    }

    @Test("G2: al tomar la sesión del reloj a medio descanso, el descanso sigue donde iba en los dos")
    func adoptedRestKeepsGoing() throws {
        let context = try makeContext()
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday)
        let start = canvasToday.addingTimeInterval(600)
        var watch = OfflineWorkout(routine: try #require(plan.today), unit: plan.unit, startedAt: start)
        watch.complete(source: .manual, at: start.addingTimeInterval(60))
        let rest = try #require(watch.rest)
        let record = try WatchOfflineImporter.adopt(watch, context: context)
        let model = try #require(SessionModel(resuming: record, context: context, clock: TestClock(start.addingTimeInterval(65))))
        #expect(model.rest?.startedAt == rest.startedAt)
        #expect(model.watchState.isResting)
        #expect(model.watchState.display?.rest == rest, "El reloj recibe el mismo fin que ya enseñaba")
        // Sin descanso en el reloj, tampoco aquí.
        watch.endRest()
        let again = try WatchOfflineImporter.adopt(watch, context: context)
        #expect(SessionModel(resuming: again, context: context, clock: TestClock(start.addingTimeInterval(65)))?.rest == nil)
    }

    @Test("Borraste una serie en el iPhone mientras el reloj seguía solo: su cierre sí termina la sesión, sin revivirla")
    func finishDoesNotWaitForADeletedSet() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try session(context, clock: clock)
        for _ in 0..<2 {
            model.primaryAction()
            clock.advance(60)
            model.endRest(ready: false)
        }
        let first = try #require(model.session.logs.first?.ref)
        #expect(model.session.logs.count == 2)
        var watch = OfflineWorkout(snapshot: try #require(model.watchState.snapshot))
        let completed = watch.complete(source: .manual, at: clock.now)
        let third = try #require(completed)
        let set = try #require(watch.item(for: third.ref))
        clock.advance(60)
        let close = watch.finish(at: clock.now)
        model.deleteDoneSet(first)
        #expect(!model.applyFromWatch(close), "La serie del reloj viene en camino: a esa sí se le espera")
        #expect(model.applyFromWatch(set))
        #expect(model.applyFromWatch(close))
        #expect(model.isFinished)
        #expect(model.session.logs.count == 2 && model.session.log(first) == nil)
    }

    @Test("«Otra serie» y elegir ejercicio que llegan por los dos caminos cuentan una vez; dos toques, dos")
    func repeatedTapCountsOnce() throws {
        let context = try makeContext()
        let model = try session(context, clock: TestClock(canvasToday))
        let receiver = WatchSetReceiver(session: { model })
        let slot = try #require(model.current?.slot)
        let before = try #require(model.session.exercise(slot)?.sets.count)
        let tap = WatchAction.addSet(slot: slot, id: UUID())
        #expect(receiver.handle(.action(tap)) == .acted(tap))
        #expect(receiver.handle(.action(tap)) == .stateSent)
        #expect(model.session.exercise(slot)?.sets.count == before + 1)
        receiver.handle(.action(.addSet(slot: slot, id: UUID())))
        #expect(model.session.exercise(slot)?.sets.count == before + 2)
        let exercises = model.session.exercises.count
        let pick = WatchAction.addExercise(key: "squat", id: UUID())
        receiver.handle(.action(pick))
        receiver.handle(.action(pick))
        #expect(model.session.exercises.count == exercises + 1)
    }

    @Test("M7: «Empezar» en el reloj con el iPhone en un Fin sin «Guardar»: se guarda esa y se abre la nueva")
    func finishedSessionIsSettledFirst() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let finished = try session(context, clock: clock)
        finished.primaryAction()
        finished.finish()
        let fresh = try session(context, clock: clock)
        var open: SessionModel? = finished
        var settled = false
        let receiver = WatchSetReceiver(session: { open }, startToday: { _ in open = fresh; return fresh })
        receiver.settleFinished = { settled = true; open = nil }
        #expect(receiver.handle(.startRequested(WatchStartRequest(routineKey: nil))) == .started)
        #expect(settled)
    }

    @Test("G5: «Guardar» con el reloj lejos: el fin lleva el entrenamiento y la hora del Fin, y al reconectar el iPhone se lo vuelve a decir")
    func lostEndArrivesLater() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try session(context, clock: clock)
        let watch = RecordingWatch()
        model.watch = watch
        model.primaryAction()
        clock.advance(60)
        model.finish()
        model.save()
        #expect(watch.endedWorkouts == [model.watchWorkoutID])
        #expect(watch.endedAt == [model.session.endedAt])
        #expect(model.watchState.workout == model.watchWorkoutID)

        var replies: [WatchMessage] = []
        let receiver = WatchSetReceiver(session: { nil }, reply: { replies.append($0) })
        receiver.endedAt = { WatchOfflineImporter.endedAt($0, context: context) }
        #expect(receiver.handle(.stateRequested(model.watchWorkoutID)) == .endSent)
        #expect(replies == [.sessionEnded(saved: true, workout: model.watchWorkoutID, endedAt: model.session.endedAt)])
    }

    @Test("Reloj espejo: el reloj pide el estado varias veces al empezar y el iPhone contesta cada vez, aunque no cambie")
    func stateRequestAlwaysAnswered() throws {
        let h = try WatchV1Tests().harness()
        var replies: [WatchMessage] = []
        let receiver = WatchSetReceiver(session: { h.model }, reply: { replies.append($0) })
        #expect(receiver.handle(.stateRequested()) == .stateSent)
        #expect(receiver.handle(.stateRequested()) == .stateSent)
        #expect(replies == [.state(h.model.watchState), .state(h.model.watchState)],
                "La segunda respuesta sale igual: si la primera se perdió, el reloj no se queda en «Conectando»")
    }

    @Test("Reloj espejo: una sesión reflejada terminada no cuenta como reloj conectado")
    func deadMirrorIsOver() {
        #expect(WatchLink.isOver(.ended))
        #expect(WatchLink.isOver(.stopped))
        #expect(!WatchLink.isOver(.running))
        #expect(!WatchLink.isOver(.paused))
    }

    @Test("G3: abrir el iPhone mientras el reloj entrena solo no cierra esa sesión; el fin del reloj la cierra con su hora")
    func sweepLeavesWatchWorkoutsAlone() throws {
        let context = try makeContext()
        var watch = try watchWorkout(context, sets: 2)
        for ref in watch.session.logs.map(\.ref) { WatchOfflineImporter.apply(try #require(watch.item(for: ref)), context: context) }
        let start = watch.startedAt
        let fetch = FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })
        OpenWorkouts.sweep(in: context, now: start.addingTimeInterval(600))
        #expect(try context.fetch(fetch).first?.endedAt == nil, "Sigue abierto: el reloj lo lleva")
        // Ya cerrado por una versión de antes (sin su sesión): el fin del reloj igual se aplica.
        let record = try #require(try context.fetch(fetch).first)
        record.endedAt = start.addingTimeInterval(120)
        record.endedEarly = true
        let end = watch.finish(at: start.addingTimeInterval(1500))
        #expect(WatchOfflineImporter.apply(end, context: context) == .finished)
        #expect(record.endedAt == start.addingTimeInterval(1500))
        #expect(record.session != nil, "Con su sesión, Salud lo puede ligar")
    }

    @Test("Un cierre adelantado no descarta la sesión vacía y se puede reintentar")
    func prematureFinishWaitsForSets() throws {
        let context = try makeContext()
        var watch = try watchWorkout(context)
        let model = try session(context, clock: TestClock(watch.startedAt))
        let ref = try #require(watch.session.logs.first?.ref)
        let set = try #require(watch.item(for: ref))
        let close = watch.finish(at: watch.startedAt.addingTimeInterval(300))
        let order = WatchItemOrder(defaults: nil)
        #expect(model.owns(close))
        #expect(!order.receive(close) { model.applyFromWatch(close) })
        #expect(!model.isDiscarded && !model.isFinished)
        #expect(order.receive(set) { model.applyFromWatch(set) })
        #expect(order.receive(close) { model.applyFromWatch(close) })
        #expect(model.isFinished && !model.isDiscarded)
    }

    @Test("Tras reiniciar, el cierre del reloj respeta las bajas y las ediciones posteriores del iPhone", arguments: [false, true])
    func finishReconcilesRemovalAndTime(edited: Bool) throws {
        let context = try makeContext()
        var watch = try watchWorkout(context, sets: 2)
        let clock = TestClock(watch.startedAt)
        let model = try session(context, clock: clock)
        clock.advance(600)
        for log in watch.session.logs {
            let item = try #require(watch.item(for: log.ref))
            #expect(model.applyFromWatch(item))
        }
        let removed = watch.undoLast()
        #expect(removed != nil)
        let end = watch.startedAt.addingTimeInterval(180)
        let close = watch.finish(at: end)
        let second = try #require(model.session.logs.last?.ref)
        if edited { model.editDoneSet(second, weight: 75, reps: 11, effort: nil) }
        let reopened = ModelContext(context.container)
        let start = watch.startedAt
        let rows = try reopened.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start }))
        let workout = try #require(rows.first)
        let restored = try #require(SessionModel(resuming: workout, context: reopened, clock: clock))
        #expect(restored.applyFromWatch(close))
        let expected = edited ? 2 : 1
        #expect(restored.session.logs.count == expected)
        #expect(workout.sortedSets.count == expected)
        if edited { #expect(restored.session.log(second)?.performance.reps == 11) }
        #expect(restored.session.endedAt == end)
        #expect(restored.healthRange.end == end)
    }

    @Test("El descarte y el cierre sobreviven a purgar los recibos de hace ocho días", arguments: [false, true])
    func discardSurvivesPurge(discarded: Bool) throws {
        let context = try makeContext()
        var watch = try watchWorkout(context)
        let ref = try #require(watch.session.logs.first?.ref)
        let original = try #require(watch.item(for: ref))
        let suite = "purga-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let order = WatchItemOrder(defaults: defaults)
        let terminal = discarded ? watch.discardItem() : watch.finish(at: watch.startedAt.addingTimeInterval(120))
        #expect(order.receive(terminal, now: canvasToday) {
            WatchOfflineImporter.apply(terminal, context: context) != .failed
        })
        var unrelated = original
        unrelated.workoutStart = canvasToday.addingTimeInterval(8 * 86400)
        #expect(order.accept(unrelated, now: unrelated.workoutStart))
        let reopened = WatchItemOrder(defaults: defaults)
        #expect(!reopened.accept(original, now: unrelated.workoutStart))
        var reapplied = false
        let acknowledged = reopened.receive(terminal, now: unrelated.workoutStart) { reapplied = true; return true }
        #expect(acknowledged && !reapplied)
        #expect(reopened.persistedFinish(terminal, context: context) == !discarded)
        if !discarded {
            let discard = watch.discardItem()
            #expect(reopened.accept(discard, now: unrelated.workoutStart))
        }
    }

    @Test("Una escritura fallida conserva el pendiente y un acuse perdido no duplica la serie tras reiniciar")
    func offlineReceiptAfterCommit() throws {
        let suite = "prueba-reloj-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let context = try makeContext()
        let watch = try watchWorkout(context)
        let ref = try #require(watch.session.logs.first?.ref)
        var item = try #require(watch.item(for: ref))
        item.issuedAt = canvasToday
        let order = WatchItemOrder(defaults: defaults)
        #expect(!order.receive(item, now: canvasToday) { false })
        #expect(order.receive(item, now: canvasToday) { WatchOfflineImporter.apply(item, context: context) == .inserted })
        let reopened = WatchItemOrder(defaults: defaults)
        var attempts = 0
        #expect(reopened.receive(item, now: canvasToday) { attempts += 1; return false })
        var stale = item
        stale.id = UUID()
        stale.issuedAt = canvasToday.addingTimeInterval(-1)
        #expect(reopened.receive(stale, now: canvasToday) { attempts += 1; return false })
        #expect(attempts == 0)
        let start = watch.startedAt
        let records = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start }))
        #expect(records.count == 1 && records.first?.sets?.count == 1)
    }

    @Test("M5: un reenvío viejo que llega después de uno nuevo de la misma serie no lo pisa")
    func staleResendIsIgnored() throws {
        let context = try makeContext()
        let watch = try watchWorkout(context)
        let ref = try #require(watch.session.logs.first?.ref)
        var old = try #require(watch.item(for: ref))
        var new = old
        new.id = UUID()
        old.issuedAt = canvasToday
        new.issuedAt = canvasToday.addingTimeInterval(30)
        let order = WatchItemOrder(defaults: nil)
        #expect(order.accept(new, now: canvasToday))
        #expect(!order.accept(old, now: canvasToday), "El viejo llegó tarde")
        var legacy = old
        legacy.issuedAt = nil
        #expect(order.accept(legacy, now: canvasToday), "Un reloj de antes se aplica siempre")
    }

    @Test("M9: restaurar un respaldo no le dice «Descartar» al reloj")
    func releaseKeepsTheWatchWorkout() throws {
        let context = try makeContext()
        let model = try session(context, clock: TestClock(canvasToday))
        let watch = RecordingWatch()
        model.watch = watch
        model.release()
        #expect(watch.ended.isEmpty)
    }

    @Test("m6: la revisión del reloj cae aunque el iPhone se haya reiniciado entre la serie y la revisión")
    func loggedSurvivesARestart() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try session(context, clock: clock)
        let defaults = try #require(UserDefaults(suiteName: "cenit.pruebas.reloj.\(UUID().uuidString)"))
        let ref = try #require(model.current)
        let report = WatchSetReport(ref: ref, start: clock.now.addingTimeInterval(-30), end: clock.now, estimatedReps: 9,
                                    confidence: 0.8, repConfidence: 0.8, mobility: .moving)
        let first = WatchSetReceiver(session: { model }, defaults: defaults)
        #expect(first.handle(.setDetected(report)) == .logged(ref))
        let restarted = WatchSetReceiver(session: { model }, defaults: defaults)
        #expect(restarted.handle(.review(setID: report.id, review: .corrected(reps: 8))) == .reviewed(ref))
        #expect(restarted.handle(.setDetected(report)) == .ignored, "Tampoco se marca dos veces")
    }

    @Test("G8, m8: el entrenamiento del reloj de Cénit dentro de la sesión es el de la sesión; no se propone registrarlo aparte")
    func cenitWatchWorkoutBelongsToTheSession() {
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3600), activeDuration: 3600)
        // El reloj se unió a la mitad: 20 de 60 minutos.
        let joined = HealthWorkoutInfo(id: UUID(), start: canvasToday.addingTimeInterval(2400), end: canvasToday.addingTimeInterval(3600),
                                       isCenit: false, bundleIdentifier: HealthWorkoutInfo.cenitWatchBundle)
        #expect(HealthDuplicates.match(for: range, in: [joined]) == joined)
        var walk = joined
        walk.bundleIdentifier = "com.apple.health"
        #expect(HealthDuplicates.match(for: range, in: [walk]) == nil, "Lo ajeno corto dentro de la sesión sigue sin contar")
        var short = joined
        short.start = canvasToday.addingTimeInterval(3000)
        short.end = canvasToday.addingTimeInterval(4200)
        #expect(HealthForeignWorkouts.suggestion([short], sessions: [DateInterval(start: canvasToday, duration: 3600)], linked: [],
                                                 now: canvasToday.addingTimeInterval(7200)) == nil)
    }

    @Test("m9: el plan dice con qué zona horaria se armaron los días")
    func planCarriesTheTimeZone() throws {
        let context = try makeContext()
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday)
        #expect(plan.timeZoneID == WeekPlan.calendar.timeZone.identifier)
    }
}

@MainActor
@Suite("Reloj sin iPhone: lo elegido en el lienzo 60")
struct WatchDecisionsPhoneTests {
    /// Lo que el reloj lleva solo: la rutina de hoy, empezada a las 10:00 con `sets` series.
    func watchWorkout(_ context: ModelContext, sets: Int = 1) throws -> OfflineWorkout {
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday)
        let start = canvasToday.addingTimeInterval(600)
        var workout = OfflineWorkout(routine: try #require(plan.today), unit: plan.unit, startedAt: start)
        for i in 0..<sets { workout.complete(source: .manual, at: start.addingTimeInterval(TimeInterval(60 * (i + 1)))) }
        workout.endRest()
        return workout
    }

    @Test("IR3: todas tus rutinas bajan al reloj, en su orden, con los pesos de la vez pasada, y caben comprimidas")
    func catalogCarriesEveryRoutine() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.sortOrder)]))
            .filter { !($0.items ?? []).isEmpty }
        let catalog = WatchPlanBuilder.catalog(context: context, now: canvasToday)
        #expect(catalog.routines.map(\.key) == routines.map(\.key))
        #expect(catalog.routines.count >= 3)
        let push = try #require(catalog.routine(key: Seed.pushKey))
        #expect(!push.lastTimes.isEmpty, "La vez pasada viaja: «Antes 32 × 10»")
        #expect(push.session.exercises.flatMap(\.sets).contains { $0.weight > 0 }, "Los pesos planeados viajan")
        // El contexto de la app tiene límite: comprimido cabe con holgura.
        #expect(try catalog.compressed().count < 48_000)
        // Elegir otra en el reloj y entrenarla sin iPhone llega al historial como hoy: una sola sesión.
        let other = try #require(catalog.routines.first { $0.key != Seed.pushKey })
        var workout = OfflineWorkout(routine: other, unit: .kilograms, startedAt: canvasToday.addingTimeInterval(600))
        let marked = workout.complete(source: .manual, at: canvasToday.addingTimeInterval(700))
        let log = try #require(marked)
        WatchOfflineImporter.apply(try #require(workout.item(for: log.ref)), context: context)
        let finish = workout.finish(at: canvasToday.addingTimeInterval(1800))
        #expect(WatchOfflineImporter.apply(finish, context: context) == .finished)
        let start = workout.startedAt
        let found = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start }))
        #expect(found.count == 1)
        #expect(found.first?.routineKey == other.key)
    }

    @Test("GN2: los dos cambiaron la misma serie sin conexión: gana el cambio más reciente y el iPhone lo dice en una línea")
    func newestChangeWins() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        model.primaryAction()
        let ref = try #require(model.session.logs.last?.ref)
        let marked = try #require(model.session.log(ref)).performance
        // Se corta la conexión: el reloj sigue con su copia y corrige las reps de esa serie.
        var watch = OfflineWorkout(snapshot: try #require(model.watchSnapshot))
        clock.advance(30)
        watch.review(ref, .corrected(reps: marked.reps - 2))
        var fromWatch = try #require(watch.item(for: ref))
        fromWatch.issuedAt = clock.now
        // Después, en el iPhone corriges el peso de la misma serie.
        clock.advance(30)
        model.editDoneSet(ref, weight: marked.weight - 5, reps: marked.reps, effort: nil)
        #expect(!model.applyFromWatch(fromWatch), "El cambio del iPhone es más nuevo: se queda")
        #expect(model.session.log(ref)?.performance == SetPerformance(weight: marked.weight - 5, reps: marked.reps))
        let notice = try #require(model.watchMerge)
        #expect(notice.kept == .phone)
        #expect(model.watchMergeLine == "Usamos tu cambio del iPhone · \(MassText.number(marked.weight)) × \(marked.reps - 2) en el reloj")
        // Solo el peso distinto: «80 en el reloj», como en el lienzo.
        var weightOnly = notice
        weightOnly.repsDiffer = false
        weightOnly.other = SetPerformance(weight: 80, reps: 8)
        #expect(SessionModel.watchMergeLine(weightOnly, unit: .kilograms) == "Usamos tu cambio del iPhone · 80 en el reloj")
        // Se va sola.
        clock.advance(WatchMerge.Notice.visibleFor + 1)
        model.tick()
        #expect(model.watchMergeLine == nil)

        // Al revés: el reloj cambió después que el iPhone.
        clock.advance(10)
        var later = try #require(watch.item(for: ref))
        later.id = UUID()
        later.issuedAt = clock.now
        #expect(model.applyFromWatch(later))
        #expect(model.session.log(ref)?.performance.reps == marked.reps - 2)
        #expect(model.watchMerge?.kept == .watch)
        let line = SessionModel.watchMergeLine(try #require(model.watchMerge))
        #expect(line.hasPrefix("Usamos tu cambio del reloj · ") && line.hasSuffix(" en el iPhone"))
    }

    @Test("GN2: si solo el reloj la cambió, se aplica sin aviso")
    func onlyWatchChanged() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        model.primaryAction()
        let ref = try #require(model.session.logs.last?.ref)
        var watch = OfflineWorkout(snapshot: try #require(model.watchSnapshot))
        watch.review(ref, .corrected(reps: 3))
        #expect(model.applyFromWatch(try #require(watch.item(for: ref))))
        #expect(model.session.log(ref)?.performance.reps == 3)
        #expect(model.watchMerge == nil)
    }

    @Test("IR3: «Descartar» en el reloj quita del historial lo que ya había llegado, y un reenvío tardío no lo revive")
    func discardRemovesWhatArrived() throws {
        let context = try makeContext()
        var watch = try watchWorkout(context, sets: 2)
        let order = WatchItemOrder(defaults: nil)
        let items = watch.session.logs.compactMap { watch.item(for: $0.ref) }
        for item in items {
            #expect(order.accept(item))
            WatchOfflineImporter.apply(item, context: context)
        }
        let start = watch.startedAt
        let fetch = FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })
        #expect(try context.fetch(fetch).count == 1)
        let discard = watch.discardItem()
        #expect(order.accept(discard))
        #expect(WatchOfflineImporter.apply(discard, context: context) == .discarded)
        #expect(try context.fetch(fetch).isEmpty)
        var late = try #require(items.first)
        late.id = UUID()
        #expect(!order.accept(late), "Un reenvío de una serie de ese entrenamiento ya no se aplica")
        _ = watch.finish(at: start.addingTimeInterval(1200))
    }
}
