import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitActivity
import CenitMotion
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

    @Test(arguments: [false, true])
    func miniBarDoubleTap(startInRest: Bool) throws {
        let model = try pushSession(makeContext(), clock: TestClock(canvasToday))
        if startInRest { model.primaryAction() }
        let bar = SessionBar(model: model, onOpen: {})
        bar.miniBar.onDone()
        bar.miniBar.onDone()
        #expect(model.isResting == !startInRest)
        #expect(model.session.logs.count == 1)
    }

    @Test func twoTapsCannotSkipRestAndLogTheNextSet() throws {
        let model = try pushSession(makeContext(), clock: TestClock(canvasToday))
        let first = ContinuousClock().now
        model.primaryTap(at: first)
        #expect(model.isResting && model.session.logs.count == 1)
        model.primaryTap(at: first.advanced(by: .milliseconds(100)))
        model.primaryTap(at: first.advanced(by: .milliseconds(350)))
        #expect(model.isResting && model.session.logs.count == 1)
        model.primaryTap(at: first.advanced(by: .milliseconds(500)))
        #expect(!model.isResting && model.session.logs.count == 1)
    }

    @Test func leavingRestProtectsOnlyTheFirstHalfSecond() throws {
        let model = try pushSession(makeContext(), clock: TestClock(canvasToday))
        let first = ContinuousClock.now
        model.primaryTap(at: first)
        let exit = first.advanced(by: .seconds(2))
        model.primaryTap(at: exit)
        model.primaryTap(at: exit.advanced(by: .milliseconds(350)))
        #expect(model.session.logs.count == 1)
        model.primaryTap(at: exit.advanced(by: .milliseconds(500)))
        #expect(model.session.logs.count == 2)
    }

    @Test(arguments: [0.0, 1.0, 1.1, 120.0])
    func automaticRestEnd(late: Double) throws {
        let clock = TestClock(canvasToday)
        let model = try pushSession(makeContext(), clock: clock)
        // Por tiempo: el de pulso no tiene una hora fija de término. Va antes de marcar la serie, que es cuando se decide.
        model.applyRest(.fixed(seconds: 120), scope: .thisSet)
        model.primaryAction()
        let remaining = try #require(model.restStatus?.remaining)
        clock.advance(remaining + late)
        let before = ContinuousClock.now
        model.tick()
        let after = ContinuousClock.now
        #expect(!model.isResting)
        model.primaryTap(at: before.advanced(by: .milliseconds(250)))
        if late <= 1 {
            #expect(model.session.logs.count == 1)
            model.primaryTap(at: after.advanced(by: .milliseconds(300)))
        }
        #expect(model.session.logs.count == 2)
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

@MainActor
@Suite("Sesión guardada y retomada")
struct SavedSessionTests {
    private struct NoPulse: HeartRateSource {
        func heartRate(at date: Date, restStartedAt: Date?) -> Double? { nil }
        func peak(restStartedAt: Date?) -> Double? { nil }
    }

    private let clock = TestClock(canvasToday)
    private let container: ModelContainer

    init() throws {
        container = try CenitSchema.makeContainer(inMemory: true)
    }

    private func start(_ sets: [SetSpec], timed: Bool = false) throws -> SessionModel {
        let context = ModelContext(container)
        let press = Exercise(key: "press", name: "Press", nameEN: "Press", muscle: .chest, load: .machine)
        let plank = Exercise(key: "plank", name: "Plancha", nameEN: "Plancha", muscle: .core, load: .bodyweight, isBodyweight: true)
        plank.measure = .time
        let carry = Exercise(key: "carry", name: "Paseo", nameEN: "Carry", muscle: .core, load: .dumbbells)
        carry.measure = .weightAndTime
        for exercise in [press, plank, carry] { context.insert(exercise) }
        let routine = Routine(key: "test", name: "Test", nameEN: "Test", type: .full, estimatedMinutes: 5)
        context.insert(routine)
        let item = RoutineExercise(order: 0, exercise: timed ? carry : press)
        context.insert(item)
        item.routine = routine
        for (index, spec) in sets.enumerated() {
            let set = RoutineSet(order: index, spec: spec)
            context.insert(set)
            set.item = item
        }
        Preferences.current(in: context).suggestedWarmup = false
        try context.save()
        let other = ModelContext(container)
        let saved = try #require(try other.fetch(FetchDescriptor<Routine>()).first)
        return SessionModel(routine: saved, context: other, clock: clock, heartRate: NoPulse(), livePulse: true)
    }

    private func workout(_ context: ModelContext) throws -> Workout {
        try #require(try context.fetch(FetchDescriptor<Workout>()).first)
    }

    private func resume() throws -> SessionModel {
        let context = ModelContext(container)
        let saved = try workout(context)
        return try #require(SessionModel(resuming: saved, context: context, clock: clock))
    }

    @Test(arguments: WeightUnit.allCases, [true, false])
    func mixedShortcut(unit: WeightUnit, timedFirst: Bool) throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(unit)) {
            let model = try start(Array(repeating: .work(20, reps: 8), count: 2))
            let first = try #require(model.current)
            model.setKind(.timed, for: SetRef(slot: first.slot, index: timedFirst ? 0 : 1))
            model.primaryAction()
            model.skipRest()
            model.openKeypad()
            #expect(!model.hasPreviousSet)
            model.sameAsPrevious()
            model.primaryAction()
            let context = ModelContext(container)
            let sets = try workout(context).sortedSets
            #expect(sets.map(\.weight) == [20, 20])
            #expect(sets.map(\.seconds) == (timedFirst ? [45, nil] : [nil, 45]))
        }
    }

    @Test(arguments: WeightUnit.allCases)
    func timedPlan(unit: WeightUnit) throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(unit)) {
            let loads = (unit == .kilograms ? [20.0, 10.0] : [40.0, 20.0]).map(unit.kilograms)
            let model = try start(loads.map { .timed(seconds: 45, weight: $0) }, timed: true)
            model.primaryAction()
            model.skipRest()
            #expect(model.draftLoad == loads[1])
            model.primaryAction()
            let context = ModelContext(container)
            let sets = try workout(context).sortedSets
            #expect(sets.map(\.weight) == loads)
            #expect(sets.map(\.seconds) == [45, 45])
        }
    }

    @Test func timedShortcutCopiesSecondsAndLoadSeparately() throws {
        let model = try start([.timed(seconds: 35, weight: 20), .timed(seconds: 45, weight: 10)], timed: true)
        model.primaryAction()
        model.skipRest()
        model.openKeypad()
        #expect(model.hasPreviousSet)
        model.draftLoad = 12
        model.sameAsPrevious()
        model.primaryAction()
        let context = ModelContext(container)
        let last = try #require(try workout(context).sortedSets.last)
        #expect(last.seconds == 35 && last.weight == 20)
    }

    @Test func shortenEndsRest() throws {
        let model = try start(Array(repeating: .work(20, reps: 8), count: 3))
        model.applyRest(.fixed(seconds: 120), scope: .thisSet)
        model.primaryAction()
        clock.advance(110)
        model.tick()
        let before = ContinuousClock.now
        model.extendRest(by: -30)
        let after = ContinuousClock.now
        #expect(!model.isResting)
        model.primaryTap(at: before.advanced(by: .milliseconds(350)))
        #expect(try workout(ModelContext(container)).sortedSets.count == 1)
        model.primaryTap(at: after.advanced(by: .milliseconds(500)))
        #expect(try workout(ModelContext(container)).sortedSets.count == 2)
    }

    @Test func miniBarAsksDuringAutomaticBlock() throws {
        let model = try start([.work(20, reps: 8), .work(0, reps: 8)])
        model.applyRest(.fixed(seconds: 120), scope: .thisSet)
        model.primaryAction()
        var opened = false
        let bar = SessionBar(model: model, onOpen: { opened = true }).miniBar
        clock.advance(120)
        model.tick()
        bar.onDone()
        #expect(opened && model.editor == .keypad)
        #expect(try workout(ModelContext(container)).sortedSets.count == 1)
    }

    @Test(arguments: [5.0, 6.0, 15.0])
    func fallbackAlert(late: Double) throws {
        let model = try start([.work(20, reps: 8), .work(20, reps: 8)])
        model.applyRest(.defaultRecovery, scope: .thisSet)
        model.primaryAction()
        #expect(model.restStatus?.phase == .fallbackCounting && model.restStatus?.remaining == 120)
        clock.advance(120 + late)
        model.tick()
        #expect(model.readyCount == (late <= 5 ? 1 : 0))
        let saved = try resume()
        #expect(!saved.isResting && saved.session.logs.count == 1)
    }

    @Test(arguments: [false, true])
    func stoppedTime(restart: Bool) throws {
        let model = try start(Array(repeating: .timed(seconds: 45), count: 3), timed: true)
        model.primaryAction()
        model.skipRest()
        model.startStopwatch()
        clock.advance(23)
        model.stopStopwatch()
        clock.advance(600)
        let back = try resume()
        #expect(!back.isStopwatchRunning && back.draftWeight == 23 && back.currentSpec?.seconds == 45)
        if restart {
            back.startStopwatch()
            clock.advance(7)
        }
        back.primaryAction()
        let next = try resume()
        #expect(next.draftWeight == 45)
        let context = ModelContext(container)
        #expect(try workout(context).sortedSets.map(\.seconds) == [45, restart ? 7 : 23])
    }

    @Test func removedTimerDoesNotFollowReusedSlot() throws {
        let model = try start([.timed(seconds: 45)], timed: true)
        let slot = try #require(model.current?.slot)
        model.startStopwatch()
        clock.advance(23)
        model.stopStopwatch()
        model.removeExercise(slot)
        let added = model.addExercise(key: "carry")
        #expect(added == slot)
        let back = try resume()
        #expect(back.draftWeight == 45 && !back.isStopwatchRunning)
        back.primaryAction()
        let context = ModelContext(container)
        #expect(try workout(context).sortedSets.first?.seconds == 45)
    }

    @Test(arguments: [false, true], [ReplaceScope.today, .always])
    func replaceWithPlank(started: Bool, scope: ReplaceScope) throws {
        let model = try start(Array(repeating: .work(20, reps: 10), count: 3))
        let slot = try #require(model.current?.slot)
        model.saveNote(slot: slot, pinned: nil, today: nil, free: "Banco 3")
        if started { model.primaryAction(); model.skipRest() }
        let plank = try #require(model.searchAlternatives(for: slot, query: "Plancha").first)
        let count = started ? 2 : 3
        #expect(ReplaceSheet.load(plank, sets: count) == String(localized: "\(count) × \(SessionText.seconds(45))"))
        let new = try #require(model.replace(slot, with: plank, scope: scope, reason: .busy))
        #expect(model.offersStopwatch && model.draftWeight == 45)
        #expect(model.todayNote(slot: new) == nil && model.todayNoteParts[new] == nil)
        model.primaryAction()
        model.finish()
        let context = ModelContext(container)
        let saved = try workout(context)
        let last = try #require(saved.sortedSets.last)
        #expect(last.exercise?.key == "plank" && last.seconds == 45 && last.reps == 0 && last.note == nil)
        #expect(saved.session?.exerciseNotes?[new] == nil && model.todayNotes[new] == nil)
        #expect(saved.session?.exercise(new)?.sets.count == count)
        if started {
            #expect(saved.sortedSets.first?.note == "Banco 3" && saved.sortedSets.first?.exercise?.key == "press")
            #expect(saved.session?.exerciseNotes?[slot] == "Banco 3")
        }
        let item = try #require(try context.fetch(FetchDescriptor<Routine>()).first?.sortedItems.first)
        #expect(item.exercise?.key == (scope == .always ? "plank" : "press"))
        let expected: SetSpec = scope == .always ? .timed(seconds: 45) : .work(20, reps: 10)
        #expect(item.specs == Array(repeating: expected, count: 3))
    }

    @Test func replaceLoadedCarryWithPlank() throws {
        let model = try start([.warmup(5, reps: 6), .timed(seconds: 30, weight: 20)], timed: true)
        let slot = try #require(model.current?.slot)
        let plank = try #require(model.searchAlternatives(for: slot, query: "Plancha").first)
        let new = try #require(model.replace(slot, with: plank, scope: .always, reason: .busy))
        let back = try resume()
        #expect(back.session.exercise(new)?.sets == [.timed(seconds: 45)])
        #expect(back.offersStopwatch && !back.weighsTimed)
        let context = ModelContext(container)
        let item = try #require(try context.fetch(FetchDescriptor<Routine>()).first?.sortedItems.first)
        #expect(item.exercise?.key == "plank" && item.specs == [.timed(seconds: 45)])
    }

    @Test func replaceTimedWithPress() throws {
        let model = try start([.timed(seconds: 30), .timed(seconds: 40)], timed: true)
        let slot = try #require(model.current?.slot)
        let press = try #require(model.searchAlternatives(for: slot, query: "Press").first)
        model.replace(slot, with: press, scope: .always, reason: .busy)
        let back = try resume()
        #expect(!back.offersStopwatch && back.draftReps == 10)
        back.setWeight(20)
        back.primaryAction()
        let context = ModelContext(container)
        let first = try #require(try workout(context).sortedSets.first)
        #expect(first.seconds == nil && first.reps == 10 && first.weight == 20)
        let item = try #require(try context.fetch(FetchDescriptor<Routine>()).first?.sortedItems.first)
        #expect(item.specs == [.work(0, reps: 10), .work(0, reps: 10)])
    }

    @Test func watchReplacementDoesNotInheritNote() throws {
        let model = try start([.work(20, reps: 10), .work(20, reps: 10)])
        let slot = try #require(model.current?.slot)
        model.saveNote(slot: slot, pinned: nil, today: "Banco 3")
        var watch = model.session
        watch.replaceExercise(slot, with: "plank", name: "Plancha", sets: [.timed(seconds: 45)], scope: .today)
        let result = watch.logCurrent(SetEntry(weight: 0, reps: 0, seconds: 30), at: clock.now)
        let log = try #require(result?.log)
        var item = WatchOfflineItem(workoutID: UUID(), workoutStart: watch.startedAt, routineKey: model.routineKey,
                                    routineName: watch.routineName, trainingType: model.type.rawValue, unit: .kilograms,
                                    kind: .set(log, target: watch.spec(log.ref)))
        item.plan = watch.exercises
        let placed = model.receivePlan(item, for: log)
        model.complete(offlineLog: placed)
        let context = ModelContext(container)
        let saved = try workout(context)
        let set = try #require(saved.sortedSets.first)
        #expect(set.exercise?.key == "plank" && set.note == nil && saved.session?.exerciseNotes?[slot] == nil)
    }
}
