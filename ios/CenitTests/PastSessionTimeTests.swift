import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Editar → Hora en la Sesión pasada: el inicio y el fin, la duración y Salud.
@MainActor
@Suite("Sesión pasada: corregir la hora")
struct PastSessionTimeTests {
    /// La sesión de hoy (Empuje B del Fin del diseño), terminada y con su foto.
    private func todayPush(_ context: ModelContext) throws -> Workout {
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
        let start = canvasToday
        return try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start }))
            .first { $0.endedAt != nil })
    }

    @Test("Guardar la hora mueve el inicio y el fin, recorre las series y recalcula la duración")
    func setTime() throws {
        let context = try makeContext()
        let workout = try todayPush(context)
        let oldStart = workout.startedAt
        let firstSet = try #require(workout.sortedSets.first).completedAt
        let start = oldStart.addingTimeInterval(-3600)
        let end = start.addingTimeInterval(40 * 60)
        let before = try #require(PastSession.setTime(of: workout, start: start, end: end, context: context))
        #expect(before.start == oldStart)
        #expect(workout.startedAt == start && workout.endedAt == end)
        #expect(workout.session?.startedAt == start && workout.session?.endedAt == end)
        #expect(try #require(workout.sortedSets.first).completedAt == firstSet.addingTimeInterval(-3600))
        #expect(workout.sortedSets.allSatisfy { $0.completedAt >= start && $0.completedAt <= end })
        let summary = PastSession.summary(of: workout, all: [workout], routines: [])
        #expect(summary.duration <= 40 * 60 && summary.duration > 0)
        #expect(PastSession.duration(of: workout) == summary.duration)
        #expect(PastSession.durationLine(from: start, to: end) == "Duración 40 min")
        // Sin cambios no hace nada.
        #expect(PastSession.setTime(of: workout, start: start, end: end, context: context) == nil)
    }

    @Test func failedTimeEditRestoresSessionAndAllowsRetry() throws {
        let context = try makeContext()
        let workout = try todayPush(context)
        try context.save()
        let old = workout.startedAt, end = try #require(workout.endedAt)
        let sets = workout.sortedSets.map(\.completedAt)
        let snapshot = workout.sessionData
        let start = old.addingTimeInterval(-600)
        let disk = FailingSaveTarget()
        let previous = SaveProblems.current
        SaveProblems.current = SaveProblems()
        defer { SaveProblems.current = previous }
        let failed = PastSession.setTime(of: workout, start: start, end: end, context: context, target: disk)
        #expect(failed == nil && disk.attempts == 1)
        #expect(workout.startedAt == old && workout.endedAt == end)
        #expect(workout.sessionData == snapshot && workout.sortedSets.map(\.completedAt) == sets)
        #expect(!context.hasChanges)
        let retry = PastSession.setTime(of: workout, start: start, end: end, context: context)
        #expect(retry?.start == old && workout.startedAt == start)
    }

    @Test("Sin foto (sembrada): también, con sus series")
    func setTimeWithoutPhoto() throws {
        let context = try makeContext()
        let key = Seed.pushKey
        let start = canvasToday
        let past = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.routineKey == key && $0.startedAt < start },
                                                                         sortBy: [SortDescriptor(\.startedAt)])).last)
        #expect(past.session == nil)
        let newStart = past.startedAt.addingTimeInterval(30 * 60)
        PastSession.setTime(of: past, start: newStart, end: newStart.addingTimeInterval(45 * 60), context: context)
        #expect(PastSession.duration(of: past) == 45 * 60)
        #expect(PastSession.session(of: past).startedAt == newStart)
    }

    @Test("Si el entrenamiento de Salud es de Cénit se reemplaza con la misma identidad y la hora nueva")
    func healthCenitWorkout() async throws {
        let context = try makeContext()
        let workout = try todayPush(context)
        let store = FakeHealthStore()
        let source = HealthKitHealthSource(store: store)
        // Lo que Cénit guardó al terminar.
        let original = PastSession.healthRange(of: workout)
        guard case .saved(let id) = await source.save(original, report: nil, effort: .good) else {
            Issue.record("No se guardó"); return
        }
        workout.healthWorkoutID = id.uuidString
        let start = workout.startedAt.addingTimeInterval(-1800)
        let before = try #require(PastSession.setTime(of: workout, start: start, end: start.addingTimeInterval(50 * 60), context: context))
        await PastSession.updateHealthTime(of: workout, from: before, context: context, health: source)
        #expect(store.replaced == 1, "Misma identidad (HKMetadataKeySyncIdentifier): Salud reemplaza al anterior")
        #expect(store.drafts.count == 1)
        let draft = try #require(store.drafts.last)
        #expect(draft.start == start && draft.end == start.addingTimeInterval(50 * 60))
        #expect(draft.syncIdentifier == original.syncIdentifier)
        #expect(store.existing.count == 1)
        #expect(workout.healthWorkoutID == store.existing.first?.id.uuidString)
        #expect(workout.healthWorkoutID != id.uuidString)
    }

    @Test("Si es del reloj (otra fuente), Salud no se toca")
    func healthWatchWorkout() async throws {
        let context = try makeContext()
        let workout = try todayPush(context)
        let store = FakeHealthStore()
        let watchID = UUID()
        let range = PastSession.healthRange(of: workout)
        store.existing = [HealthWorkoutInfo(id: watchID, start: range.start, end: range.end, isCenit: false, activeKilocalories: 300)]
        workout.healthWorkoutID = watchID.uuidString
        let before = try #require(PastSession.setTime(of: workout, start: workout.startedAt.addingTimeInterval(600),
                                                      end: (workout.endedAt ?? .now).addingTimeInterval(600), context: context))
        await PastSession.updateHealthTime(of: workout, from: before, context: context, health: HealthKitHealthSource(store: store))
        #expect(store.drafts.isEmpty && store.deleted.isEmpty)
        #expect(workout.healthWorkoutID == watchID.uuidString)
    }
}
