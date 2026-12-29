import Foundation
import SwiftData
import Testing
import CenitCore
import CenitMotion
@testable import Cenit

/// Lo que encontró la revisión de todo el código.
@MainActor
struct RevisionDeBugsTests {
    @Test("Un día movido sigue movido al viajar a otro huso, y no se cuela a la semana de al lado")
    func swapsSurviveTravel() {
        let monday = WeekPlan.week(containing: canvasToday)[0]
        for hours in [-26.0, -2, 0, 3, 14] {
            #expect(HoyData.Swap.isSameWeek(monday.addingTimeInterval(hours * 3_600), monday))
        }
        #expect(!HoyData.Swap.isSameWeek(monday.addingTimeInterval(7 * 86_400), monday))
    }

    @Test("La semana del 28 de diciembre de 2026 al 3 de enero de 2027 es una sola, y las fechas de los archivos no cambian de año")
    func weekAcrossTheYear() throws {
        func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
            try #require(WeekPlan.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 9)))
        }
        let tuesday = try day(2026, 12, 29), eve = try day(2026, 12, 31), saturday = try day(2027, 1, 2), monday = try day(2027, 1, 4)
        #expect(WeekPlan.week(containing: tuesday) == WeekPlan.week(containing: saturday))
        #expect(WeekPlan.weekNumber(of: saturday, firstWorkout: tuesday) == 1)
        #expect(WeekPlan.weekNumber(of: monday, firstWorkout: tuesday) == 2)
        let context = try makeContext()
        let push = try pushRoutine(context)
        let done = [tuesday, eve].map { PastSession.logForgotten(routine: push, start: $0, minutes: 45, now: saturday, context: context) }
        let week = HoyData(now: saturday, routines: [push], workouts: done, program: nil)
        #expect(week.days.filter { $0.kind == .done }.count == 2)
        #expect(CenitBackup.fileName(eve) == "curlift-respaldo-2026-12-31.json")
        #expect(DataExport.csv([done[1]]).contains("\n2026-12-31 09:00:00,"))
    }

    @Test("Las semanas ligeras viajan en el respaldo y se van al borrar")
    func lightWeeksInBackup() throws {
        let defaults = try #require(UserDefaults(suiteName: "cenit.pruebas.ligera"))
        defer { defaults.removePersistentDomain(forName: "cenit.pruebas.ligera") }
        LightWeek.begin("squat", now: canvasToday, defaults: defaults)
        let saved = LightWeek.stored(defaults)
        #expect(saved.count == 1)
        LightWeek.replaceAll([], defaults: defaults)
        #expect(LightWeek.stored(defaults).isEmpty)
        LightWeek.replaceAll(saved, defaults: defaults)
        #expect(LightWeek.active("squat", now: canvasToday, defaults: defaults) != nil)
        var backup = CenitBackup(createdAt: canvasToday, appVersion: "1")
        backup.lightWeeks = saved
        #expect(try CenitBackup.read(try backup.encoded()).lightWeeks == saved)
    }

    private func watchWorkout(_ context: ModelContext, sets: Int) throws -> OfflineWorkout {
        let plan = WatchPlanBuilder.plan(context: context, now: canvasToday)
        let start = canvasToday.addingTimeInterval(600)
        var workout = OfflineWorkout(routine: try #require(plan.today), unit: plan.unit, startedAt: start)
        for i in 0..<sets { workout.complete(source: .manual, at: start.addingTimeInterval(TimeInterval(60 * (i + 1)))) }
        workout.endRest()
        return workout
    }

    @Test("Una serie del reloj que llega cuando ya guardaste en el iPhone aparece en esa sesión y no pisa lo que corregiste")
    func lateWatchSetReachesTheSavedSession() throws {
        let context = try makeContext()
        let watch = try watchWorkout(context, sets: 2)
        let refs = watch.session.logs.map(\.ref)
        let start = watch.startedAt
        WatchOfflineImporter.apply(try #require(watch.item(for: refs[0])), context: context)
        let record = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
        var phone = watch.session
        phone.removeLog(refs[1])
        phone.finish(at: start.addingTimeInterval(300))
        record.sessionData = try JSONEncoder().encode(phone)
        record.endedAt = phone.endedAt
        let corrected = try #require(record.sets?.first)
        let sentBefore = try #require(watch.item(for: refs[0]))
        PastSession.editSet(refs[0], of: record, weight: corrected.weight, reps: 3, effort: nil, context: context)
        #expect(WatchOfflineImporter.apply(try #require(watch.item(for: refs[1])), context: context) == .inserted)
        #expect(record.session?.logs.count == 2 && record.sets?.count == 2)
        #expect(WatchOfflineImporter.apply(sentBefore, context: context) == .unchanged)
        #expect(corrected.reps == 3)
        // «Deshacer» en el reloj, también tarde: se va de los dos lugares.
        let undo = WatchOfflineItem(workoutID: watch.id, workoutStart: start, routineKey: watch.routineKey, routineName: watch.routineName,
                                    trainingType: watch.trainingType, unit: watch.unit, kind: .removed(refs[1]), issuedAt: .now)
        #expect(WatchOfflineImporter.apply(undo, context: context) == .updated)
        #expect(record.session?.logs.map(\.ref) == [refs[0]] && record.sets?.count == 1)
    }

    @Test("Un drop que se quedó a medias cuenta al cerrar un entrenamiento viejo")
    func openDropSurvivesClosing() throws {
        let context = try makeContext()
        let sets = [SetSpec(kind: .drop, weight: 30, reps: 10, dropWeights: [20, 10])]
        var session = WorkoutSession(routineName: "R", exercises: [SessionExercise(exerciseID: "triceps-pushdown", name: "T", sets: sets)],
                                     startedAt: canvasToday)
        session.logCurrent(SetEntry(weight: 30, reps: 10), at: canvasToday.addingTimeInterval(60))
        #expect(session.inProgress != nil)
        let store = SessionStore(context: context, routineName: "R", routineKey: "", type: .empuje, startedAt: canvasToday)
        store.save(session)
        OpenWorkouts.close(store.workout, in: context)
        #expect(!store.workout.isDeleted && store.workout.endedAt != nil)
        #expect(store.workout.sets?.count == 1 && store.workout.sets?.first?.weight == 30)
    }

    @Test("Cambiar cómo se mide un ejercicio cambia sus series en las rutinas, y si no se guarda regresan")
    func measureReachesRoutines() throws {
        let context = try makeContext()
        let routine = try pushRoutine(context)
        let item = routine.sortedItems[0]
        let exercise = try #require(item.exercise)
        let before = item.specs
        var draft = ExerciseDraft(exercise)
        draft.measure = .time
        let restore = ExerciseDraft.restorePoint(for: exercise)
        draft.apply(to: exercise)
        let working = item.specs.filter(\.kind.isWorking)
        #expect(item.specs.count == before.count && working.allSatisfy { $0.kind.isTimed && $0.weight == 0 && ($0.seconds ?? 0) > 0 })
        restore()
        #expect(item.specs == before)
    }

    @Test("Editar una máquina de cardio no la vuelve de peso corporal")
    func cardioStaysAMachine() throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        let cardio = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.loadKind == .machine && $0.measure == .time })
        let equipment = cardio.equipment
        ExerciseDraft(cardio).apply(to: cardio)
        #expect(cardio.loadKind == .machine && cardio.equipment == equipment)
    }

    private func pushSession() throws -> (SessionModel, ModelContext) {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
        model.isVoiceOverRunning = { false }
        for _ in 0..<10 where model.currentSpec?.kind == .warmup {
            model.primaryAction()
            if model.isResting { model.endRest(ready: false) }
        }
        return (model, context)
    }

    private func saved(_ ref: SetRef, _ context: ModelContext) throws -> Int {
        try context.fetch(FetchDescriptor<WorkoutSet>()).filter { $0.slot == ref.slot && $0.setIndex == ref.index && $0.workout?.endedAt == nil }.count
    }

    @Test("En una sesión libre, el ejercicio que agregas trae puesto su peso y sus reps")
    func addedExerciseFillsTheCard() throws {
        let context = try makeContext()
        let model = SessionModel(freeWith: context, clock: TestClock(canvasToday), livePulse: false)
        model.addExercise(key: "squat")
        #expect(model.draftReps > 0 && model.draftWeight == model.currentSpec?.weight)
    }

    @Test("Hacer otro con un drop a medias guarda lo hecho, y deshacer no lo deja dos veces")
    func switchingKeepsTheDrop() throws {
        let (model, context) = try pushSession()
        let ref = try #require(model.current)
        model.setKind(.drop, for: ref)
        model.complete()
        let other = try #require(model.session.exercises.first { model.canDoNow($0.id) })
        model.doNow(other.id, undoable: true)
        #expect(try saved(ref, context) == 1)
        model.performUndo()
        #expect(try saved(ref, context) == 0 && model.session.inProgress?.ref == ref)
    }

    @Test("Borrar una serie quita el aviso: «Deshacer» no se lleva otra")
    func deletingClearsUndo() throws {
        let (model, _) = try pushSession()
        model.complete()
        let ref = try #require(model.session.logs.last?.ref)
        #expect(model.undo != nil)
        let count = model.session.logs.count
        model.deleteDoneSet(ref)
        #expect(model.undo == nil)
        model.performUndo()
        #expect(model.session.logs.count == count - 1)
    }

    @Test("«Deshacer» solo va bajo el nombre del ejercicio si es una serie hecha; lo demás dice qué pasó, sobre el botón")
    func undoNeverSitsUnderAnotherExercise() throws {
        let (model, _) = try pushSession()
        model.complete()
        #expect(model.undoLivesInPlate)
        model.performUndo()
        let slot = try #require(model.current?.slot)

        model.skip(try #require(model.current))
        #expect(model.undo != nil && !model.undoLivesInPlate)
        model.performUndo()
        model.skipWholeExercise(slot)
        #expect(model.undo != nil && model.current?.slot != slot && !model.undoLivesInPlate)
        model.performUndo()
        let other = try #require(model.session.exercises.first { model.canDoNow($0.id) })
        model.doNow(other.id, undoable: true)
        #expect(model.undo != nil && !model.undoLivesInPlate)
        model.performUndo()
        model.removeExercise(slot)
        #expect(model.undo != nil && model.current?.slot != slot && !model.undoLivesInPlate)
        model.performUndo()
        #expect(model.current?.slot == slot && model.session.exercise(slot) != nil)
    }

    @Test("Cambiar un ejercicio cuyo drop era lo último deja al sustituto con una serie por hacer")
    func replacingTheLastDrop() throws {
        let (model, _) = try pushSession()
        let slot = try #require(model.current?.slot)
        while model.session.exercise(slot)?.sets.indices.filter({ model.session.status(of: SetRef(slot: slot, index: $0)) == .pending }).isEmpty == false {
            model.complete()
            if model.isResting { model.endRest(ready: false) }
        }
        let last = try #require(model.current)
        #expect(last.slot == slot)
        model.setKind(.drop, for: last)
        model.complete()
        #expect(model.pendingWorkingSets(of: slot) == 1)
        let alternative = try #require(model.alternatives(for: slot, reason: .busy).first)
        let added = try #require(model.replace(slot, with: alternative, scope: .today, reason: .busy))
        #expect(model.session.exercise(added)?.sets.count == 1)
    }

    @Test("Corregir una serie después de saltar quita «Deshacer», para no regresar también la corrección")
    func correctingAfterSkippingClearsUndo() throws {
        let (model, _) = try pushSession()
        let ref = try #require(model.current)
        model.complete()
        model.endRest(ready: false)
        let other = try #require(model.session.exercises.first { model.canDoNow($0.id) })
        model.doNow(other.id, undoable: true)
        #expect(model.undo != nil)
        #expect(model.adjustFromWatch(ref, reps: 5))
        #expect(model.undo == nil && model.session.log(ref)?.performance.reps == 5)
    }

    @Test("Unir en superserie mientras descansas cambia lo que anuncia el descanso")
    func supersetRetargetsRest() throws {
        let (model, _) = try pushSession()
        let slot = try #require(model.current?.slot)
        model.complete()
        #expect(model.isResting)
        model.supersetWithNext(slot)
        let next = try #require(model.current)
        #expect(next.slot != slot)
        guard case .exercise(let announced, _, _)? = model.rest?.then else { Issue.record("Anuncia la serie vieja"); return }
        #expect(announced == next)
    }
}
