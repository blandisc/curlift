import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Al abrir la app se reintenta guardar en Salud lo que no llegó (la app se cerró a la fuerza en el Fin), sin duplicar.
@MainActor
@Suite("Salud: reintentar al abrir")
struct HealthBackfillTests {
    /// Una sesión corta terminada con el almacén falso. `reachable`: si Salud estaba disponible al terminar.
    private func finished(_ store: FakeHealthStore, reachable: Bool = true,
                          phoneOnly: Bool = false) async throws -> (Workout, ModelContext) {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        store.isAvailable = reachable
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock,
                                 heartRate: HealthKitHeartRateSource(store: store), health: HealthKitHealthSource(store: store))
        if phoneOnly { model.keepOnlyInCenit() }
        for _ in 0..<4 {
            clock.advance(90)
            if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
        }
        clock.advance(600)
        model.finish()
        await model.healthTask?.value
        store.isAvailable = true
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                                             sortBy: [SortDescriptor(\.startedAt, order: .reverse)])).first)
        return (workout, context)
    }

    private var later: Date { canvasToday.addingTimeInterval(3 * 3600) }

    @Test("Lo que no llegó se guarda al abrir, una sola vez, con el esfuerzo elegido")
    func savesWhatDidNotArrive() async throws {
        let store = FakeHealthStore()
        let (workout, context) = try await finished(store, reachable: false)
        #expect(store.drafts.isEmpty && workout.healthWorkoutID == nil)
        workout.effort = .hard
        #expect(HealthBackfill.pending(in: context, now: later).map(\.startedAt) == [workout.startedAt])

        let linked = await HealthBackfill.run(context: context, health: HealthKitHealthSource(store: store), now: later)
        #expect(linked == 1)
        #expect(store.drafts.count == 1)
        #expect(store.drafts.first?.syncIdentifier == workout.session?.healthRange().syncIdentifier)
        #expect(workout.healthWorkoutID != nil)
        #expect(store.related.map(\.score) == [EffortLevel.hard.healthEffortScore])
        // Abrir otra vez no vuelve a guardar.
        #expect(await HealthBackfill.run(context: context, health: HealthKitHealthSource(store: store), now: later) == 0)
        #expect(store.drafts.count == 1)
    }

    @Test("Solo en iPhone conserva las series y evita duplicar el entrenamiento de Salud")
    func skipsExportForPhoneOnly() async throws {
        let store = FakeHealthStore()
        let (workout, context) = try await finished(store, phoneOnly: true)
        #expect(workout.session?.recordsOnlyInCenit == true)
        #expect(!workout.sortedSets.isEmpty)
        #expect(HealthBackfill.pending(in: context, now: later).isEmpty)
        #expect(await HealthBackfill.run(context: context, health: HealthKitHealthSource(store: store), now: later) == 0)
        #expect(store.drafts.isEmpty && workout.healthWorkoutID == nil)
    }

    @Test("Si Cénit ya lo había guardado (se cerró antes de anotarlo), se liga ese sin guardar otro")
    func linksTheOneAlreadySaved() async throws {
        let store = FakeHealthStore()
        let (workout, context) = try await finished(store)
        let saved = try #require(workout.healthWorkoutID)
        workout.healthWorkoutID = nil
        let linked = await HealthBackfill.run(context: context, health: HealthKitHealthSource(store: store), now: later)
        #expect(linked == 1)
        #expect(store.drafts.count == 1)
        #expect(store.replaced == 0)
        #expect(workout.healthWorkoutID == saved)
    }

    @Test("Si el reloj lo registró, se liga al del reloj")
    func associatesWithTheWatch() async throws {
        let store = FakeHealthStore()
        let (workout, context) = try await finished(store, reachable: false)
        let end = try #require(workout.endedAt)
        let watch = HealthWorkoutInfo(id: UUID(), start: workout.startedAt.addingTimeInterval(-30), end: end.addingTimeInterval(20),
                                      isCenit: false, activeKilocalories: 300)
        store.existing.append(watch)
        await HealthBackfill.run(context: context, health: HealthKitHealthSource(store: store), now: later)
        #expect(store.drafts.isEmpty)
        #expect(workout.healthWorkoutID == watch.id.uuidString)
    }

    @Test("Sin permiso de Salud no se intenta; lo viejo y lo importado no se mandan")
    func skips() async throws {
        let store = FakeHealthStore()
        let (workout, context) = try await finished(store, reachable: false)
        store.isAvailable = false
        #expect(await HealthBackfill.run(context: context, health: HealthKitHealthSource(store: store), now: later) == 0)
        store.isAvailable = true
        // Más de 14 días después ya no se manda.
        #expect(HealthBackfill.pending(in: context, now: later.addingTimeInterval(15 * 86_400)).isEmpty)
        // Sin la sesión guardada (importado o sembrado), tampoco.
        workout.sessionData = nil
        #expect(HealthBackfill.pending(in: context, now: later).isEmpty)
    }
}
