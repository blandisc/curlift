import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitActivity
@testable import Cenit

/// Anota lo que la sesión le manda a la Live Activity.
@MainActor
final class RecordingSink: SessionActivitySink {
    var started: [CenitActivityAttributes.ContentState] = []
    var updates: [(state: CenitActivityAttributes.ContentState, alert: Bool)] = []
    var ended = 0
    var hasLive = false

    func start(_ attributes: CenitActivityAttributes, state: CenitActivityAttributes.ContentState) { started.append(state) }
    func resume() -> Bool { hasLive }
    func update(_ state: CenitActivityAttributes.ContentState, alert: Bool) { updates.append((state, alert)) }
    func end() { ended += 1 }
}

@MainActor
private func pushSession(_ context: ModelContext, clock: TestClock) throws -> SessionModel {
    SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
}

/// Marca series (saltando descansos) hasta llegar a un ejercicio.
@MainActor
private func advance(_ model: SessionModel, to exerciseID: String, clock: TestClock) {
    var guardCount = 0
    while model.currentExercise?.exerciseID != exerciseID, guardCount < 60 {
        if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
        clock.advance(30)
        guardCount += 1
    }
    if model.isResting { model.endRest(ready: false) }
}

@MainActor
@Suite("Subflujos de la sesión")
struct SessionSubflowTests {
    @Test func skippingWarmupsKeepsTheFirstWorkingSet() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        let first = try #require(model.currentExercise)
        let working = try #require(first.sets.firstIndex { $0.kind.isWorking })
        let count = model.pendingWorkCount
        model.setSuggestedWarmup(false)
        #expect(model.current == SetRef(slot: first.id, index: working))
        #expect(model.pendingWorkCount == count && model.session.logs.isEmpty)
    }

    @Test func reorderingCannotRecordOrSkipRest() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        let first = model.current
        model.isReordering = true
        model.primaryAction()
        #expect(model.current == first && model.session.logs.isEmpty)
        model.isReordering = false
        model.primaryAction()
        #expect(model.isResting)
        model.isReordering = true
        model.primaryAction()
        #expect(model.isResting && model.session.logs.count == 1)
    }

    @Test func twoTapsCannotSkipRestAndLogTheNextSet() {
        let first = ContinuousClock().now
        #expect(SessionView.acceptsPrimaryTap(at: first, after: nil))
        #expect(!SessionView.acceptsPrimaryTap(at: first.advanced(by: .milliseconds(100)), after: first))
        #expect(SessionView.acceptsPrimaryTap(at: first.advanced(by: .milliseconds(400)), after: first))
    }

    @Test func estimatesAndRestScopesExplainTheirOrigin() {
        #expect(ReplaceSheet.estimateExplanation(.noData) == nil)
        #expect(ReplaceSheet.estimateExplanation(.curatedRatio(ratio: 0.8)) != nil)
        #expect(ReplaceSheet.estimateExplanation(.curatedRatio(ratio: 0.8)) !=
                ReplaceSheet.estimateExplanation(.lineageRatio(ratio: 0.8)))
        #expect(Set(RestScope.allCases.map { RestSheet.scopeDescription($0) }).count == 3)
    }

    // MARK: Reemplazar

    @Test func alternativesComeFromTheLibraryWithTheirWeight() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        advance(model, to: "incline-db-press", clock: clock)
        let alternatives = model.alternatives(for: "incline-db-press", reason: .busy)
        #expect(alternatives.prefix(3).map(\.key) == ["incline-machine-press", "incline-barbell-press", "cable-fly"])
        // Con historial propio: "60 kg · tu historial". Sin historial: estimado desde 34 kg en mancuernas.
        #expect(alternatives[0].suggestion.weight == 60)
        #expect(alternatives[0].suggestion.source == .ownHistory(last: SetPerformance(weight: 60, reps: 10)))
        // Press con barra de 20 kg. Los 42.5 kg de discos completan los 62.5 kg de carga total.
        #expect(alternatives[1].suggestion.weight == 42.5)
        #expect(alternatives[1].suggestion.isEstimate)
        #expect(alternatives[2].suggestion.weight == 15)
        #expect(ReplaceSheet.source(alternatives[0]) == String(localized: "tu historial"))
        #expect(ReplaceSheet.source(alternatives[1]) == String(localized: "estimado"))
        // Sin equipo: primero el peso corporal.
        #expect(model.alternatives(for: "incline-db-press", reason: .noEquipment).first?.key == "feet-elevated-push-up")
    }

    @Test func replaceJustToday() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        advance(model, to: "incline-db-press", clock: clock)
        model.primaryAction()
        model.endRest(ready: false)
        let machine = try #require(model.alternatives(for: "incline-db-press", reason: .busy).first)
        let slot = try #require(model.replace("incline-db-press", with: machine, scope: .today, reason: .busy))
        // Lo hecho se queda con el original; lo que falta pasa al nuevo con 60 kg.
        #expect(model.current?.slot == slot)
        #expect(model.currentExercise?.exerciseID == "incline-machine-press")
        #expect(model.draftWeight == 60)
        #expect(model.session.exercise("incline-db-press")?.sets.count == 1)
        #expect(model.session.replacements.last?.scope == .today)
        let item = try #require(try pushRoutine(context).sortedItems.first { $0.order == 1 })
        #expect(item.exercise?.key == "incline-db-press")
    }

    @Test func replaceAlwaysChangesTheRoutine() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        let barbell = try #require(model.alternatives(for: "incline-db-press", reason: .busy).first { $0.key == "incline-barbell-press" })
        model.replace("incline-db-press", with: barbell, scope: .always, reason: .busy)
        let routine = try pushRoutine(context)
        let item = try #require(routine.sortedItems.first { $0.order == 1 })
        #expect(item.exercise?.key == "incline-barbell-press")
        #expect(item.sortedSets.allSatisfy { $0.weight == 42.5 })
        #expect(model.session.exercises[1].exerciseID == "incline-barbell-press")
    }

    // MARK: Quitar, mover, empezar desde

    @Test func removeAndUndo() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        advance(model, to: "incline-db-press", clock: clock)
        model.primaryAction()
        model.endRest(ready: false)
        let before = model.progress
        model.removeExercise("incline-db-press")
        #expect(model.session.exercise("incline-db-press") == nil)
        #expect(model.currentExercise?.exerciseID == "lateral-raise")
        #expect(model.progress.total == before.total - 3)
        guard case .removed(let name, _, _) = model.undo?.kind else { Issue.record("Falta el aviso de quitado"); return }
        #expect(name == "Press inclinado")
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })).first)
        #expect(!(workout.sets ?? []).contains { $0.slot == "incline-db-press" })
        model.performUndo()
        #expect(model.session.exercise("incline-db-press") != nil)
        #expect(model.progress == before)
        #expect((workout.sets ?? []).contains { $0.slot == "incline-db-press" })
        #expect(model.undo == nil)
    }

    @Test func moveABlockOnlyToday() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        let current = model.current
        model.moveBlock(at: 4, to: 1)
        #expect(model.session.blocks.map { $0[0] } == ["bench-press", "triceps-pushdown", "incline-db-press", "lateral-raise", "dips"])
        #expect(model.current == current)
        model.moveBlock(["triceps-pushdown"], by: 1)
        #expect(model.session.blocks[2] == ["triceps-pushdown"])
        // La rutina no cambia.
        #expect(try pushRoutine(context).sortedItems.map { $0.exercise?.key } ==
                ["bench-press", "incline-db-press", "lateral-raise", "face-pull", "dips", "triceps-pushdown"])
    }

    @Test func startFromAnotherExercise() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        model.start(from: "dips")
        #expect(model.currentExercise?.exerciseID == "dips")
        #expect(model.draftWeight == 10)
        #expect(model.session.status(of: SetRef(slot: "bench-press", index: 0)) == .pending)
    }

    // MARK: Editar una serie hecha

    @Test func editADoneSetManually() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        advance(model, to: "incline-db-press", clock: clock)
        model.primaryAction()
        let ref = SetRef(slot: "incline-db-press", index: 0)
        model.editDoneSet(ref, weight: 32, reps: 9, effort: .hard)
        let log = try #require(model.session.log(ref))
        #expect(log.performance == SetPerformance(weight: 32, reps: 9))
        #expect(log.rpe == EffortLevel.hard.rpe)
        #expect(log.source == .manual)
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })).first)
        let saved = try #require(workout.sets?.first { $0.slot == "incline-db-press" && $0.setIndex == 0 })
        #expect(saved.weight == 32 && saved.reps == 9 && saved.rpe == EffortLevel.hard.rpe)
        // Borrar la serie la vuelve pendiente.
        model.deleteDoneSet(ref)
        #expect(model.session.status(of: ref) == .pending)
        #expect(!(workout.sets ?? []).contains { $0.slot == "incline-db-press" && $0.setIndex == 0 })
    }

    @Test func editingAWatchSetMarksItCorrected() throws {
        let context = try makeContext()
        let plan = Planner.plan(for: try pushRoutine(context), history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
        var session = WorkoutSession(routineName: "Empuje B", exercises: plan.exercises, startedAt: canvasToday)
        session.logCurrent(SetEntry(weight: 60, reps: 10, source: .watchAutomatic), at: canvasToday)
        let model = SessionModel(session: session, info: plan.info, type: .empuje, routineKey: Seed.pushKey, store: nil,
                                 clock: TestClock(canvasToday))
        let ref = SetRef(slot: "bench-press", index: 0)
        // "Guardar" sin cambiar nada es confirmar: deja de estar sin revisar.
        model.editDoneSet(ref, weight: 60, reps: 10, effort: nil)
        #expect(model.session.log(ref)?.source == .watchConfirmed)
        model.editDoneSet(ref, weight: 60, reps: 8, effort: nil)
        #expect(model.session.log(ref)?.source == .watchCorrected)
    }

    // MARK: Descanso

    @Test func restScopeIsSavedWhereItBelongs() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        let ref = try #require(model.current)
        model.applyRest(.fixed(seconds: 90), scope: .thisSet, for: ref)
        #expect(model.session.restPreferences.bySet[ref] == .fixed(seconds: 90))
        #expect(model.restSetting(for: SetRef(slot: "bench-press", index: 1)) == .defaultRecovery)

        model.applyRest(.manual, scope: .thisExercise, for: ref)
        #expect(model.restSetting(for: SetRef(slot: "bench-press", index: 3)) == .manual)
        let bench = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "bench-press" })).first)
        #expect(bench.restSetting == .manual)

        model.applyRest(.heartRateBelow(bpm: 110), scope: .always, for: ref)
        #expect(Preferences.current(in: context).restSetting == .heartRateBelow(bpm: 110))
        #expect(bench.restSetting == nil)
        #expect(model.restSetting(for: SetRef(slot: "dips", index: 0)) == .heartRateBelow(bpm: 110))
        // La siguiente sesión arranca con el modo general guardado.
        let next = try pushSession(context, clock: TestClock(canvasToday.addingTimeInterval(86_400)))
        #expect(next.session.restPreferences.always == .heartRateBelow(bpm: 110))
    }

    // MARK: Salir

    @Test func pauseStopsTheClockAndTheRest() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        model.applyRest(.automatic, scope: .always)
        model.primaryAction()
        clock.advance(20); model.tick()
        let elapsed = model.elapsed
        let restElapsed = model.restElapsed
        model.pause()
        clock.advance(600); model.tick()
        #expect(model.isPaused)
        #expect(model.elapsed == elapsed)
        #expect(model.restElapsed == restElapsed)
        #expect(model.isResting)
        #expect(SessionText.primary(model: model) == String(localized: "Reanudar"))
        model.primaryAction()
        #expect(!model.isPaused)
        clock.advance(10); model.tick()
        #expect(model.elapsed == elapsed + 10)
        #expect(model.restElapsed == restElapsed + 10)
    }

    @Test func discardSavesNothing() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        let sink = RecordingSink()
        model.activity = sink
        model.primaryAction(); model.endRest(ready: false); model.primaryAction()
        model.discard()
        #expect(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })).isEmpty)
        #expect(try context.fetch(FetchDescriptor<WorkoutSet>()).allSatisfy { $0.workout?.endedAt != nil })
        #expect(sink.ended == 1)
    }

    // MARK: Nota, agregar y plan

    @Test("Guardar solo la nota de hoy mantiene la herencia de la nota general")
    func todayNoteKeepsInheritedNote() throws {
        let context = try makeContext()
        let routine = try pushRoutine(context)
        let item = try #require(routine.uniqueItem(for: "bench-press"))
        let exercise = try #require(item.exercise)
        item.pinnedNote = nil
        item.pinnedNoteEN = nil
        exercise.note = "General A"
        try context.save()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        let slot = exercise.key
        let initial = try #require(model.info[slot]?.note)
        #expect(initial == "General A")
        model.saveNote(slot: slot, pinned: initial, today: nil, free: "Solo de hoy")
        #expect(model.todayNote(slot: slot) == "Solo de hoy")
        #expect(item.pinnedNote == nil && item.pinnedNoteEN == nil)
        FichaNotes.save("General B", exercise: exercise, origin: .library(.chest), routines: [routine], context: context)
        model.saveNote(slot: slot, pinned: nil, today: "Agarre cerrado")
        #expect(exercise.note == "General B")
        #expect(item.pinnedNote == nil && item.pinnedNoteEN == nil)
        let plan = Planner.plan(for: routine, history: TrainingHistory(workouts: []), now: canvasToday)
        #expect(plan.info[slot]?.note == "General B")
        model.saveNote(slot: slot, pinned: "Personal", today: nil)
        #expect(item.localizedNote == "Personal")
        model.saveNote(slot: slot, pinned: "", today: nil)
        #expect(item.localizedNote == nil)
        #expect(model.info[slot]?.note == "General B")
        #expect(exercise.note == "General B")
    }

    @Test func notesGoToTheRoutineAndToTodaysSets() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        model.saveNote(slot: "bench-press", pinned: "Banca 3", today: "Me molestó el hombro")
        #expect(model.info["bench-press"]?.note == "Banca 3")
        let item = try #require(try pushRoutine(context).sortedItems.first)
        #expect(item.pinnedNote == "Banca 3")
        model.primaryAction()
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })).first)
        #expect(workout.sets?.first?.note == "Me molestó el hombro")
        #expect(model.todayNote(slot: "bench-press") == "Me molestó el hombro")
    }

    @Test func addAnExerciseAtTheEnd() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        let suggestions = AddExerciseSheet.results(model.catalog(), query: "", excluded: Set(model.session.exercises.map(\.exerciseID)),
                                                   type: .empuje)
        #expect(suggestions.map(\.key) == ["cable-fly", "db-shoulder-press", "overhead-triceps-extension", "machine-row", "barbell-curl"])
        #expect(AddExerciseSheet.results(model.catalog(), query: "extension", excluded: [], type: .empuje).first?.key
                == "overhead-triceps-extension")
        let slot = try #require(model.addExercise(key: "cable-fly"))
        #expect(model.session.exercises.last?.id == slot)
        #expect(model.session.exercises.last?.sets.count == 3)
        #expect(model.progress.total == 24)
    }

    /// Agregar ejercicio busca como la Biblioteca (nombre, sinónimos, palabras sueltas en cualquier orden y el músculo), no
    /// el texto pegado dentro del nombre.
    @Test func addExerciseSearchesLikeTheLibrary() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        let catalog = model.catalog()
        let keys = { (query: String) in AddExerciseSheet.results(catalog, query: query, excluded: [], type: .empuje).map(\.key) }
        #expect(keys("press de pecho").contains("bench-press"), "\(keys("press de pecho"))")
        #expect(keys("banca press").contains("bench-press"))
        #expect(keys("bench").first == "bench-press")
        let chest = Set(catalog.filter { $0.muscle == .chest }.map(\.key))
        #expect(!chest.isEmpty && chest.isSubset(of: Set(keys("pecho"))), "Todos los de pecho salen al buscar «pecho»")
        #expect(keys("zzqx").isEmpty)
    }

    /// zona, equipo y los tuyos filtran Agregar ejercicio (con y sin texto); sin filtros, lo de siempre.
    @Test func addExerciseFilters() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        let catalog = model.catalog()
        let chestMachine = ExerciseFilter(zone: .chest, equipment: .machine)
        let all = AddExerciseSheet.results(catalog, query: "", excluded: [], type: .empuje, filter: chestMachine)
        #expect(!all.isEmpty)
        #expect(all.allSatisfy { LibraryGroup($0.muscle) == .chest && $0.loadKind == .machine })
        let pressed = AddExerciseSheet.results(catalog, query: "press", excluded: [], type: .empuje, filter: chestMachine)
        #expect(pressed.allSatisfy { $0.loadKind == .machine })
        let mine = AddExerciseSheet.results(catalog, query: "", excluded: [], type: .empuje, filter: ExerciseFilter(onlyMine: true))
        #expect(mine.allSatisfy { $0.sessions > 0 })
        #expect(AddExerciseSheet.results(catalog, query: "", excluded: [], type: .empuje).count == 5, "Sin filtros: las 5 sugerencias")
    }

    /// Al agregar sin buscar se ve todo, no solo 5; de pecho salen todos y, en empuje, pecho va primero.
    @Test func addExerciseBrowsesEverything() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        LibraryCatalog.ensure(in: context)
        let catalog = model.catalog()
        let suggested = Set(AddExerciseSheet.results(catalog, query: "", excluded: [], type: .empuje).map(\.key))
        let groups = AddExerciseSheet.browse(catalog, excluded: suggested, type: .empuje)
        let shown = suggested.union(groups.flatMap { $0.entries.map(\.key) })
        #expect(shown == Set(catalog.map(\.key)), "Sugerencias más la lista por músculo: todo el catálogo")
        #expect(groups.first?.muscle.trainingType == .empuje)
        #expect(catalog.filter { $0.muscle == .chest }.count >= 20)
    }

    @Test func warmupAndBenchModeArePreferences() throws {
        let context = try makeContext()
        let model = try pushSession(context, clock: TestClock(canvasToday))
        model.setSuggestedWarmup(false)
        #expect(model.currentSpec?.kind == .normal)
        #expect(model.progress.total == 19)
        model.setBenchMode(true)
        #expect(Preferences.current(in: context).benchMode)
        let next = try pushSession(context, clock: TestClock(canvasToday.addingTimeInterval(86_400)))
        #expect(next.benchMode && !next.suggestedWarmup)
        #expect(next.progress.total == 19)
    }
}

// MARK: - Live Activity

@MainActor
@Suite("La sesión en la Live Activity")
struct SessionActivityTests {
    @Test func stateWhileWorking() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        advance(model, to: "incline-db-press", clock: clock)
        let state = model.activityState(now: clock.now)
        #expect(state.phase == .working)
        #expect(state.exercise == "Press inclinado")
        #expect(state.set == 1 && state.setCount == 3)
        #expect(state.load == .init(weight: 34, reps: 10))
        #expect(state.lastTime == .init(weight: 32, reps: 10))
        #expect(state.next == .set(number: 2, exercise: "Press inclinado", load: .init(weight: 34, reps: 10)))
        #expect(state.setsDone == 6 && state.setsTotal == 21)
        #expect(state.currentExercise == 1)
        #expect(state.exercises.first == ActivityExerciseProgress(sets: 6, done: 6))
        #expect(state.rest == nil)
    }

    @Test func stateWhileRestingByTime() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        model.applyRest(.automatic, scope: .always)
        advance(model, to: "incline-db-press", clock: clock)
        model.primaryAction()
        let started = clock.now
        clock.advance(72); model.tick()
        let state = model.activityState(now: clock.now)
        #expect(state.phase == .resting)
        #expect(state.set == 1)
        #expect(state.rest?.kind == .time)
        #expect(state.rest?.startedAt == started)
        #expect(state.rest?.endsAt == started.addingTimeInterval(180))
        #expect(state.next == .set(number: 2, exercise: "Press inclinado", load: .init(weight: 34, reps: 10)))
    }

    @Test func stateWhileRestingByPulse() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        advance(model, to: "incline-db-press", clock: clock)
        model.primaryAction()
        clock.advance(84); model.tick()
        let rest = try #require(model.activityState(now: clock.now).rest)
        #expect(rest.kind == .heartRate)
        #expect(rest.heartRate == 118)
        #expect(rest.heartRateGoal == 112)
        #expect(rest.heartRatePeak == 160)
        #expect(!rest.heartRateSamples.isEmpty && rest.heartRateSamples.count <= CenitActivityAttributes.ContentState.maxPulseSamples)
        #expect(rest.endsAt != nil)
    }

    @Test func buttonsApplyTheAction() async throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let app = AppModel(clock: clock)
        let model = try pushSession(context, clock: clock)
        let sink = RecordingSink()
        model.activity = sink
        model.applyRest(.automatic, scope: .always)
        app.adopt(model, presented: true)
        let bridge = SessionActivityBridge(app: app)

        await bridge.handle(.completeSet)
        #expect(model.progress.done == 1)
        #expect(model.isResting)
        await bridge.handle(.extendRest)
        #expect(model.rest?.plan == .timer(seconds: 90, category: .warmup))
        await bridge.handle(.skipRest)
        #expect(!model.isResting)
        await bridge.handle(.skipSet)
        #expect(model.session.status(of: SetRef(slot: "bench-press", index: 1)) == .skipped)
        #expect(sink.updates.count >= 4)
        #expect(sink.updates.allSatisfy { !$0.alert })
        #expect(sink.updates.last?.state.setsDone == 1)
    }

    @Test func pulseUpdatesAtMostEveryFiveSecondsAndAlertOnlyWhenRestEnds() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try pushSession(context, clock: clock)
        let sink = RecordingSink()
        model.activity = sink
        model.startActivity()
        #expect(sink.started.count == 1)
        model.primaryAction() // descanso por pulso
        let afterSet = sink.updates.count
        for _ in 0..<10 { clock.advance(1); model.tick() }
        // En 10 s de pulso: dos actualizaciones como mucho.
        #expect(sink.updates.count - afterSet <= 2)
        #expect(sink.updates.count - afterSet >= 1)
        // Con la app abierta el reloj corre cada segundo: al terminar, avisa (si terminó hace rato, ya no).
        for _ in 0..<300 where model.isResting { clock.advance(1); model.tick() }
        #expect(!model.isResting)
        #expect(sink.updates.last?.alert == true)
        #expect(sink.updates.dropLast().allSatisfy { !$0.alert })
    }

    @Test func watchPulsePublishesTheMinimumTransitionWithoutAUITick() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let pulses = WatchPulseBuffer()
        let source = WatchHeartRateSource(pulses: pulses, fallback: WatchHeartRateTests.Fixed(value: 145))
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock, heartRate: source)
        let receiver = WatchSetReceiver(session: { model })
        receiver.pulses = pulses
        let sink = RecordingSink()
        model.activity = sink
        advance(model, to: "incline-db-press", clock: clock)
        model.primaryAction()

        let minimum = try #require(model.activityState(now: clock.now).rest?.minimumSeconds)
        clock.advance(Double(minimum) - 1)
        _ = receiver.handle(.heartRate(bpm: 145, at: clock.now))
        #expect(sink.updates.last?.state.rest?.minimumReached == false)
        let count = sink.updates.count

        clock.advance(1)
        _ = receiver.handle(.heartRate(bpm: 145, at: clock.now))
        #expect(sink.updates.count == count + 1)
        #expect(sink.updates.last?.state.rest?.minimumReached == true)
        #expect(sink.updates.last?.state.rest?.heartRate == 145)
        #expect(sink.updates.last?.alert == false)
    }

    @Test func sessionURLOpensTheSession() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.adopt(try pushSession(context, clock: TestClock(canvasToday)), presented: false)
        app.open(try #require(URL(string: "cenit://otra")))
        #expect(!app.isSessionPresented)
        app.open(try #require(URL(string: "cenit://sesion")))
        #expect(app.isSessionPresented)
    }
}
