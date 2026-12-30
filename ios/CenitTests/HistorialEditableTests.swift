import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Historial editable: agregar series y ejercicios a una sesión pasada, borrar un ejercicio, y registrar una sesión que se
/// olvidó con su fecha real (la vez pasada y los récords salen en el orden de las fechas, no del momento en que se anotó).
@MainActor
@Suite("Historial editable (G8)")
struct HistorialEditableTests {
    @Test func recentHealthWorkoutDoesNotRoundIntoFuture() {
        let start = canvasToday.addingTimeInterval(-54 * 60)
        let info = HealthWorkoutInfo(id: UUID(), start: start, end: start.addingTimeInterval(53 * 60 + 40),
                                     isCenit: false, activeKilocalories: nil, sourceName: "Test")
        let minutes = LogForgottenSheet.suggestedMinutes(info)
        #expect(minutes == 53)
        #expect(LogForgottenSheet.suggestionTitle(info, now: canvasToday).contains("53 min"))
        #expect(LogForgottenSheet.canRegister(start: start, minutes: minutes, now: canvasToday))
    }

    @Test func reviewingCopiedSetsDoesNotWrite() throws {
        let context = try makeContext()
        let routine = try pushRoutine(context)
        let previous = try finished(context).count
        let start = LogForgottenSheet.defaultStart(now: canvasToday, day: date(10, 15))
        #expect(calendar.isDate(start, inSameDayAs: date(10, 15)))
        let plan = PastSession.preview(routine: routine, start: start, context: context)
        let exercise = try #require(plan.first?.0)
        let left = SetSpec(kind: .unilateral, weight: 15, reps: 8, side: .left)
        let text = LogForgottenSheet.reviewText(left, exercise: exercise)
        #expect(text == SessionText.perSide(SessionText.load(weight: 15, reps: 8, pair: false,
                                                            bodyweight: exercise.isBodyweight), side: .left))
        let drop = SetSpec(kind: .drop, weight: 15, reps: 8, dropWeights: [10, 5])
        #expect(LogForgottenSheet.reviewText(drop, exercise: exercise).components(separatedBy: " → ").count == 3)
        #expect(try finished(context).count == previous)
        let workout = PastSession.logForgotten(routine: routine, start: start, minutes: 40, now: canvasToday,
                                               context: context, reviewed: plan)
        #expect(workout.sets?.count == plan.reduce(0) { $0 + $1.1.sets.count })
    }

    @Test func durationMustFitBeforeNow() {
        let start = canvasToday.addingTimeInterval(-600)
        #expect(LogForgottenSheet.canRegister(start: start, minutes: 10, now: canvasToday))
        #expect(!LogForgottenSheet.canRegister(start: start, minutes: 60, now: canvasToday))
        #expect(!LogForgottenSheet.canRegister(start: canvasToday, minutes: 5, now: canvasToday))
    }

    private let calendar = WeekPlan.calendar

    private func date(_ month: Int, _ day: Int, hour: Int = 18, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func finished(_ context: ModelContext) throws -> [Workout] {
        try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }, sortBy: [SortDescriptor(\.startedAt)]))
    }

    @Test("Vacía: se registra sin series; agregar un ejercicio, otra serie y borrarlo la deja vacía otra vez")
    func emptyThenFill() throws {
        let context = try makeContext()
        let start = date(10, 21)
        let workout = PastSession.logForgotten(routine: nil, start: start, minutes: 45, now: canvasToday, context: context)
        #expect(workout.endedAt == start.addingTimeInterval(45 * 60))
        #expect(workout.healthWorkoutID == nil, "logForgotten no la manda: la manda sendToHealth (S2)")
        #expect(PastSession.isEmpty(workout))

        let first = try #require(PastSession.addExercise(key: "bench-press", to: workout, context: context))
        let history = TrainingHistory(context: context, before: start)
        let last = try #require(history.lastTop(of: "bench-press"))
        #expect(PastSession.session(of: workout).log(first)?.performance == last, "Llega con lo de la última vez antes de esa fecha")

        let second = try #require(PastSession.addSet(to: first.slot, of: workout, context: context))
        #expect(second == SetRef(slot: first.slot, index: 1))
        #expect(workout.sortedSets.count == 2)
        #expect(workout.sortedSets.allSatisfy { $0.completedAt >= start && $0.completedAt <= workout.endedAt! })
        let summary = PastSession.summary(of: workout, all: try finished(context), routines: [])
        #expect(summary.exercises.first?.sets.filter { $0.status == .done }.count == 2)

        PastSession.deleteExercise(first.slot, of: workout, context: context)
        #expect(PastSession.isEmpty(workout))
        #expect(PastSession.session(of: workout).exercises.isEmpty)
    }

    @Test("Sin foto (sembrada): agregar una serie y un ejercicio, y borrar un ejercicio")
    func withoutPhoto() throws {
        let context = try makeContext()
        let past = try #require(try finished(context).last { $0.session == nil && !($0.sets ?? []).isEmpty })
        let before = PastSession.session(of: past)
        let slot = try #require(before.exercises.first?.id)
        let count = before.logs.filter { $0.ref.slot == slot }.count
        let added = try #require(PastSession.addSet(to: slot, of: past, context: context))
        #expect(added == SetRef(slot: slot, index: count))
        #expect(PastSession.workoutSet(for: added, in: past) != nil)
        #expect(PastSession.session(of: past).logs.filter { $0.ref.slot == slot }.count == count + 1)

        let plank = try #require(PastSession.addExercise(key: "plank", to: past, context: context))
        #expect(PastSession.session(of: past).exercises.last?.exerciseID == "plank")
        #expect(PastSession.session(of: past).log(plank)?.seconds != nil, "La plancha llega por tiempo")

        PastSession.deleteExercise(slot, of: past, context: context)
        #expect(!PastSession.session(of: past).exercises.contains { $0.id == slot })
    }

    @Test("Con rutina: trae sus ejercicios hechos con lo de la última vez antes de esa fecha")
    func fromRoutine() throws {
        let context = try makeContext()
        let routine = try pushRoutine(context)
        let key = routine.key
        let pushes = try finished(context).filter { $0.routineKey == key }
        let latest = try #require(pushes.last)
        // Se olvidó una sesión un día antes de la última de Empuje B.
        let start = latest.startedAt.addingTimeInterval(-24 * 3600)
        let forgotten = PastSession.logForgotten(routine: routine, start: start, minutes: 60, now: canvasToday, context: context)
        let session = PastSession.session(of: forgotten)
        #expect(session.exercises.map(\.exerciseID) == routine.sortedItems.compactMap { $0.exercise?.key })
        #expect(session.logs.count == routine.sortedItems.reduce(0) { $0 + ($1.sets ?? []).count })
        #expect(!forgotten.endedEarly)
        let before = TrainingHistory(context: context, before: start)
        let bench = try #require(session.logs.first { $0.exerciseID == "bench-press" && $0.kind.isWorking })
        #expect(bench.performance == before.lastTop(of: "bench-press"))
    }

    @Test("Una sesión olvidada con fecha anterior no queda como la vez pasada si hay otra después")
    func lastTimeFollowsDates() throws {
        let context = try makeContext()
        let routine = try pushRoutine(context)
        let latest = try #require(try finished(context).last { $0.routineKey == routine.key })
        let expected = TrainingHistory(context: context, before: canvasToday).lastTop(of: "bench-press")
        let forgotten = PastSession.logForgotten(routine: routine, start: latest.startedAt.addingTimeInterval(-2 * 24 * 3600),
                                                 minutes: 60, now: canvasToday, context: context)
        // Esa vez hizo algo distinto, para reconocerlo.
        let ref = try #require(PastSession.session(of: forgotten).logs.first { $0.exerciseID == "bench-press" && $0.kind.isWorking }?.ref)
        PastSession.editSet(ref, of: forgotten, weight: 41.5, reps: 3, effort: nil, context: context)
        let history = TrainingHistory(context: context, before: canvasToday)
        #expect(history.lastTop(of: "bench-press") == expected)
        #expect(PastSession.previous(of: latest, all: try finished(context))?.date == forgotten.startedAt,
                "Para la de después, la olvidada sí es su vez anterior")
    }

    @Test("Un récord viejo no le quita la fecha a uno ya logrado; uno más fuerte y más viejo sí se vuelve el primero")
    func recordsFollowDates() throws {
        let context = try makeContext()
        func benchRecords() throws -> [Date] {
            let logged = try finished(context).map(ProgresoData.logged)
            return RecordTimeline(workouts: logged).entries.filter { $0.record.exerciseID == "bench-press" }.map(\.date)
        }
        let original = try benchRecords()
        let latestRecord = try #require(original.last)
        // Una sesión olvidada de hace mucho, más ligera: la primera vez no es récord, y no mueve el de ahora.
        let old = PastSession.logForgotten(routine: nil, start: date(1, 5, year: 2025), minutes: 30, now: canvasToday, context: context)
        let oldRef = try #require(PastSession.addExercise(key: "bench-press", to: old, context: context))
        PastSession.editSet(oldRef, of: old, weight: 20, reps: 5, effort: nil, context: context)
        let withOld = try benchRecords()
        #expect(withOld.last == latestRecord, "El récord de ahora conserva su fecha")
        #expect(!withOld.contains(old.startedAt))
        // Una más fuerte y anterior al récord de ahora: ese ya no es récord (se logró antes).
        let strong = PastSession.logForgotten(routine: nil, start: latestRecord.addingTimeInterval(-3 * 24 * 3600), minutes: 30,
                                              now: canvasToday, context: context)
        let strongRef = try #require(PastSession.addExercise(key: "bench-press", to: strong, context: context))
        PastSession.editSet(strongRef, of: strong, weight: 300, reps: 10, effort: nil, context: context)
        let withStrong = try benchRecords()
        #expect(withStrong.last == strong.startedAt)
        #expect(!withStrong.contains(latestRecord))
    }

    @Test("La duración no pasa de ahora y el inicio de ayer a la misma hora es el que se propone")
    func clampsAndDefault() throws {
        let context = try makeContext()
        let workout = PastSession.logForgotten(routine: nil, start: canvasToday.addingTimeInterval(-600), minutes: 60,
                                               now: canvasToday, context: context)
        #expect(workout.endedAt == canvasToday)
        let proposed = LogForgottenSheet.defaultStart(now: canvasToday)
        #expect(calendar.component(.hour, from: proposed) == 9 && calendar.component(.minute, from: proposed) == 0)
        #expect(calendar.isDate(proposed, inSameDayAs: canvasToday.addingTimeInterval(-24 * 3600)))
    }
}

extension HistorialEditableTests {
    @Test func additionsStayInEditorUntilSaved() throws {
        let context = try makeContext(), start = date(10, 21)
        let row = PastSession.logForgotten(routine: nil, start: start, minutes: 45, now: canvasToday, context: context)
        func read() throws -> (session: WorkoutSession?, weights: [Double]) {
            let other = ModelContext(context.container)
            let saved = try #require(try finished(other).first { $0.persistentModelID == row.persistentModelID })
            return (saved.session, saved.sortedSets.map(\.weight))
        }
        let exercise = try #require(PastSession.draftExercise(key: "bench-press", of: row, context: context))
        try context.save()
        #expect(try read().session?.exercises.isEmpty == true)
        let first = DoneSetChange(weight: 100, reps: 6, effort: nil, seconds: nil)
        let ref = try #require(PastSession.saveAddition(exercise, change: first, to: row, context: context))
        let draft = try #require(PastSession.draftSet(to: ref.slot, of: row))
        try context.save()
        #expect(try read().session?.logs.map(\.performance) == [SetPerformance(weight: 100, reps: 6)])
        let edited = DoneSetChange(weight: 80, reps: 7, effort: .hard, seconds: nil)
        let added = try #require(PastSession.saveAddition(draft, change: edited, to: row, context: context))
        let saved = try read()
        #expect(saved.weights == [100, 80])
        #expect(saved.session?.log(added)?.performance == SetPerformance(weight: 80, reps: 7))
        #expect(saved.session?.log(added)?.rpe == EffortLevel.hard.rpe)
        let custom = PastSession.draftExercise(ExerciseDraft.canvasExample, of: row)
        let disk = FailingSaveTarget()
        let previous = SaveProblems.current
        SaveProblems.current = SaveProblems()
        defer { SaveProblems.current = previous }
        let count = try context.fetchCount(FetchDescriptor<Exercise>())
        #expect(PastSession.saveAddition(custom, change: edited, to: row, context: context, target: disk) == nil)
        #expect(try read().weights == [100, 80])
        #expect(try ModelContext(context.container).fetchCount(FetchDescriptor<Exercise>()) == count)
        #expect(PastSession.saveAddition(custom, change: edited, to: row, context: context) != nil)
        #expect(try read().weights == [100, 80, 80])
        #expect(try ModelContext(context.container).fetchCount(FetchDescriptor<Exercise>()) == count + 1)
    }
}
