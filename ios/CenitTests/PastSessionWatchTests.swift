import Testing
import Foundation
import SwiftData
import CenitCore
import CenitMotion
import CenitDesign
@testable import Cenit

@MainActor
private func lastWeekPush(_ context: ModelContext) throws -> Workout {
    let key = Seed.pushKey
    let start = canvasToday
    let pushes = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.routineKey == key && $0.startedAt < start },
                                                            sortBy: [SortDescriptor(\.startedAt)]))
    return try #require(pushes.last)
}

/// El origen del reloj en la Sesión pasada (Agregados v1): el relojito y "La contó tu reloj" (o "· revisada").
@MainActor
@Suite("Sesión pasada: las series que contó el reloj")
struct PastSessionWatchTests {
    @Test("Tras ocho días sin teléfono, una serie antigua no pisa la corrección que acaba de llegar")
    func delayedCorrectionSurvivesRestart() throws {
        let suite = "correccion-tardia-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let plan = WatchPlanBuilder.plan(context: try makeContext(), now: canvasToday)
        var watch = OfflineWorkout(routine: try #require(plan.today), unit: plan.unit, startedAt: canvasToday)
        let completed = watch.complete(source: .manual, at: canvasToday.addingTimeInterval(60))
        let log = try #require(completed)
        var original = try #require(watch.item(for: log.ref))
        original.issuedAt = canvasToday.addingTimeInterval(60)
        var correction = original
        correction.id = UUID()
        correction.issuedAt = canvasToday.addingTimeInterval(120)
        let now = canvasToday.addingTimeInterval(8 * 86_400)
        let order = WatchItemOrder(defaults: defaults)
        let received = order.receive(correction, now: now) { true }
        #expect(received)
        let reopened = WatchItemOrder(defaults: defaults)
        var appliedOld = false
        let acknowledged = reopened.receive(original, now: now) { appliedOld = true; return true }
        #expect(acknowledged)
        #expect(!appliedOld)
    }

    /// Las series 1, 2 y 3 del press inclinado: sin revisar, confirmada y corregida.
    private func markWatch(_ workout: Workout) throws -> (slot: String, refs: [SetRef]) {
        let session = PastSession.session(of: workout)
        let incline = try #require(session.exercises.first { $0.exerciseID == "incline-db-press" })
        let refs = (0..<3).map { SetRef(slot: incline.id, index: $0) }
        let sources: [RepSource] = [.watchAutomatic, .watchConfirmed, .watchCorrected]
        for (ref, source) in zip(refs, sources) {
            try #require(PastSession.workoutSet(for: ref, in: workout)).repSourceRaw = source.rawValue
        }
        return (incline.id, refs)
    }

    @Test("Sin revisar es 'La contó tu reloj'; confirmada o corregida, '· revisada'; lo manual no lleva nada")
    func origins() throws {
        let context = try makeContext()
        let past = try lastWeekPush(context)
        let (slot, refs) = try markWatch(past)
        let origins = PastSession.watchOrigins(of: past)
        #expect(origins[refs[0]] == .counted)
        #expect(origins[refs[1]] == .reviewed)
        #expect(origins[refs[2]] == .reviewed)
        #expect(origins.count == 3, "Las demás series son manuales")
        #expect(PastSession.watchSlots(origins) == [slot])
        #expect(PastSession.watchLine(.counted) == "La contó tu reloj")
        #expect(PastSession.watchLine(.reviewed) == "La contó tu reloj · revisada")
        #expect(PastSession.WatchOrigin(.manual) == nil && PastSession.WatchOrigin(.imported) == nil)
    }

    @Test("Editar una serie del reloj en la sesión pasada la deja revisada: igual confirma, cambiada corrige")
    func editKeepsWatchOrigin() throws {
        let context = try makeContext()
        let past = try lastWeekPush(context)
        let (_, refs) = try markWatch(past)
        let first = try #require(PastSession.workoutSet(for: refs[0], in: past))
        PastSession.editSet(refs[0], of: past, weight: first.weight, reps: first.reps, effort: nil, context: context)
        #expect(first.repSource == .watchConfirmed)
        PastSession.editSet(refs[0], of: past, weight: first.weight, reps: first.reps + 1, effort: nil, context: context)
        #expect(first.repSource == .watchCorrected)
        #expect(PastSession.watchOrigins(of: past)[refs[0]] == .reviewed)
    }

    @Test("En la sesión guardada (con foto) también: el origen sale del registro de la serie")
    func storedSession() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
        let start = canvasToday
        let today = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start }))
            .first { $0.endedAt != nil })
        var session = try #require(today.session)
        let log = try #require(session.logs.first { $0.exerciseID == "incline-db-press" })
        session.editLog(log.ref, performance: log.performance, rpe: .some(nil), source: .watchAutomatic)
        today.sessionData = try JSONEncoder().encode(session)
        #expect(PastSession.watchOrigins(of: today)[log.ref] == .counted)
        PastSession.editSet(log.ref, of: today, weight: log.performance.weight, reps: log.performance.reps, effort: nil, context: context)
        #expect(today.session?.log(log.ref)?.source == .watchConfirmed)
        #expect(PastSession.watchOrigins(of: today)[log.ref] == .reviewed)
    }

    @Test("VoiceOver de Lo que hiciste dice que hay series del reloj")
    func accessibility() throws {
        let context = try makeContext()
        let past = try lastWeekPush(context)
        _ = try markWatch(past)
        let summary = PastSession.summary(of: past, all: [past], routines: [])
        let incline = try #require(summary.exercises.first { $0.exerciseID == "incline-db-press" })
        #expect(FinText.exerciseAccessibility(incline, bodyweight: false, watch: true).hasSuffix(", con series que contó tu reloj"))
        #expect(!FinText.exerciseAccessibility(incline, bodyweight: false).contains("reloj"))
    }
}
