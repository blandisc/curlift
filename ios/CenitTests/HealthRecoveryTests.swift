import Testing
import Foundation
import SwiftData
import SwiftUI
import UIKit
import CenitCore
import CenitDesign
@testable import Cenit

/// Recuperar en Salud lo que «Empezar» dejó solo en Cénit, con entrenamientos inventados: sin duplicar, sin inventar cifras
/// y con vuelta atrás.
@MainActor
@Suite("Salud: recuperar los que faltan")
struct HealthRecoveryTests {
    /// `count` sesiones terminadas en días seguidos, guardadas solo en Cénit (o no, con `phoneOnly: false`).
    private func setup(_ count: Int = 1, phoneOnly: Bool = true) async throws -> (FakeHealthStore, ModelContext, [Workout], DateInterval) {
        let store = FakeHealthStore(), context = try makeContext()
        let routine = try pushRoutine(context)
        store.bodyMass = 80
        for day in 0..<count {
            let clock = TestClock(canvasToday.addingTimeInterval(Double(day) * 86_400))
            // Sin Salud a la mano al terminar, para que tampoco se guarde la que no es solo del iPhone.
            store.isAvailable = false
            let model = SessionModel(routine: routine, context: context, clock: clock,
                                     heartRate: HealthKitHeartRateSource(store: store), health: HealthKitHealthSource(store: store))
            if phoneOnly { model.keepOnlyInCenit() }
            for _ in 0..<4 {
                clock.advance(90)
                if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
            }
            clock.advance(600)
            model.finish()
            await model.healthTask?.value
        }
        store.isAvailable = true
        let start = canvasToday.addingTimeInterval(-60), end = canvasToday.addingTimeInterval(Double(count) * 86_400)
        let workouts = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil && $0.startedAt >= start },
                                                                  sortBy: [SortDescriptor(\.startedAt)]))
        try #require(workouts.count == count)
        // Uno viejo de otra app: la seña de que Salud sí deja leer.
        store.existing.append(HealthWorkoutInfo(id: Self.old, start: start.addingTimeInterval(-10 * 86_400),
                                                end: start.addingTimeInterval(-10 * 86_400 + 3600), isCenit: false, sourceName: "Apple Watch"))
        return (store, context, workouts, DateInterval(start: start, end: end))
    }

    private static let old = UUID()

    /// Solo lo que se puede comparar fuera de la pantalla.
    private func statuses(_ context: ModelContext, _ store: FakeHealthStore, _ dates: DateInterval) async throws -> [HealthRecovery.Status] {
        try await HealthRecovery.find(in: context, store: store, affected: dates).map(\.status)
    }

    private func overlapping(_ workout: Workout, isCenit: Bool = false, source: String = "Apple Watch") throws -> HealthWorkoutInfo {
        // Solo comparten el último minuto: con eso basta para no agregarlo.
        let end = try #require(workout.endedAt)
        return HealthWorkoutInfo(id: UUID(), start: end.addingTimeInterval(-60), end: end.addingTimeInterval(1800), isCenit: isCenit,
                                 sourceName: source)
    }

    @Test("Buscar no escribe; agregar pone el que falta, sin calorías, y repetirlo no agrega nada")
    func addsTheMissingOne() async throws {
        let (store, context, workouts, dates) = try await setup()
        workouts[0].effort = .hard
        let items = try await HealthRecovery.find(in: context, store: store, affected: dates)
        #expect(items.map(\.status) == [.missing])
        #expect(store.drafts.isEmpty && workouts[0].healthWorkoutID == nil)

        #expect(await HealthRecovery.add(items.map(\.workout), context: context, store: store) == .init(added: 1))
        let draft = try #require(store.drafts.first)
        #expect(draft.activeKilocalories == nil)
        #expect(draft.start == workouts[0].startedAt && draft.end == workouts[0].endedAt)
        #expect(draft.metadata[CenitHealthMetadata.recovered] == "1")
        #expect(store.related.map(\.score) == [EffortLevel.hard.healthEffortScore])
        #expect(workouts[0].healthWorkoutID != nil)

        #expect(try await statuses(context, store, dates).isEmpty)
        #expect(await HealthRecovery.add(workouts, context: context, store: store) == .init())
        #expect(store.drafts.count == 1 && store.replaced == 0)
    }

    @Test("Sin esfuerzo elegido no se manda ninguno")
    func sendsNoEffort() async throws {
        let (store, context, workouts, _) = try await setup()
        workouts[0].effort = nil
        _ = await HealthRecovery.add(workouts, context: context, store: store)
        #expect(store.drafts.count == 1 && store.related.isEmpty)
    }

    @Test("Si a esa hora ya hay uno, del reloj o de Cénit, no se agrega otro", arguments: [false, true])
    func skipsOverlaps(isCenit: Bool) async throws {
        let (store, context, workouts, dates) = try await setup()
        store.existing.append(try overlapping(workouts[0], isCenit: isCenit))
        #expect(try await statuses(context, store, dates) == [.overlaps(source: "Apple Watch")])
        #expect(await HealthRecovery.add(workouts, context: context, store: store) == .init(skipped: 1))
        #expect(store.drafts.isEmpty && store.deleted.isEmpty)
    }

    @Test("Uno del reloj que llega después de ver la lista también cuenta")
    func checksAgainBeforeWriting() async throws {
        let (store, context, workouts, dates) = try await setup()
        let items = try await HealthRecovery.find(in: context, store: store, affected: dates)
        store.existing.append(try overlapping(workouts[0]))
        #expect(await HealthRecovery.add(items.map(\.workout), context: context, store: store) == .init(skipped: 1))
        #expect(store.drafts.isEmpty)
    }

    @Test("Si se interrumpe a la mitad, la siguiente vez agrega solo los que faltan")
    func resumes() async throws {
        let (store, context, workouts, dates) = try await setup(3)
        store.savesLeft = 1
        #expect(await HealthRecovery.add(workouts, context: context, store: store) == .init(added: 1, failed: 2))
        // La app se cerró después de guardar en Salud y antes de anotarlo.
        let saved = try #require(workouts[0].healthWorkoutID)
        workouts[0].healthWorkoutID = nil
        store.savesLeft = .max
        let items = try await HealthRecovery.find(in: context, store: store, affected: dates)
        #expect(items.map(\.status) == [.alreadySaved(try #require(UUID(uuidString: saved))), .missing, .missing])
        #expect(await HealthRecovery.add(items.map(\.workout), context: context, store: store) == .init(added: 2, skipped: 1))
        #expect(store.drafts.count == 3 && store.replaced == 0)
        #expect(workouts[0].healthWorkoutID == saved)
    }

    @Test("Si Salud no se puede leer, no se escribe nada")
    func needsToRead() async throws {
        let (store, context, workouts, dates) = try await setup()
        store.failsReading = true
        await #expect(throws: HealthError.self) { _ = try await HealthRecovery.find(in: context, store: store, affected: dates) }
        #expect(await HealthRecovery.add(workouts, context: context, store: store) == .init(failed: 1))
        #expect(store.drafts.isEmpty && workouts[0].healthWorkoutID == nil)
    }

    @Test("Sin permiso de leer, Salud solo enseña lo de Cénit: no se ofrece ni se agrega nada")
    func needsToSeeOthers() async throws {
        let (store, context, workouts, dates) = try await setup(2)
        store.existing.append(try overlapping(workouts[0]))
        store.hidesOthers = true
        let model = HealthRecoveryModel(context: context, store: store, affected: dates)
        await model.load()
        #expect(model.phase == .blind && model.items.isEmpty && model.entry == .missing(nil))
        #expect(await HealthRecovery.add(workouts, context: context, store: store) == .init(failed: 2))
        #expect(store.drafts.isEmpty)
        // Lo del reloj de Cénit tampoco sirve de seña.
        store.hidesOthers = false
        store.existing = store.existing.map { var one = $0; one.bundleIdentifier = HealthWorkoutInfo.cenitWatchBundle; return one }
        await model.load()
        #expect(model.phase == .blind)
    }

    @Test("El renglón de Ajustes cuenta solo, dice lo mismo que la hoja y se va cuando no queda nada")
    func settingsRow() async throws {
        let (store, context, workouts, dates) = try await setup(3)
        store.existing.append(try overlapping(workouts[1]))
        let model = HealthRecoveryModel(context: context, store: store, affected: dates)
        #expect(model.entry == .none)
        let sheet = HealthSheet(recovery: model).modelContainer(context.container).background(CenitColor.sheet)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: sheet)
        window.isHidden = false
        // Nadie llama a `load`: lo tiene que hacer la hoja al abrirse.
        for _ in 0..<100 where model.phase == .loading { try await Task.sleep(for: .milliseconds(50)) }
        window.isHidden = true
        #expect(model.entry == .missing(2))
        _ = try LibraryLayoutTests().render(sheet, name: "salud-ajustes", size: CGSize(width: 402, height: 760), regular: false)

        await model.add()
        #expect(model.entry == .added(2))
        _ = try LibraryLayoutTests().render(sheet, name: "salud-ajustes-agregados", size: CGSize(width: 402, height: 760), regular: false)
        await model.undo()
        #expect(model.entry == .missing(2))
        for workout in workouts { context.delete(workout) }
        try context.save()
        await model.load()
        #expect(model.entry == .none)
    }

    @Test("Mientras se vuelve a leer Salud, marcar y agregar valen igual, una sola vez")
    func tapsWhileReading() async throws {
        let (store, context, workouts, dates) = try await setup(2)
        let model = HealthRecoveryModel(context: context, store: store, affected: dates)
        await model.load()
        store.waits = true
        let reading = Task { await model.load() }
        while !store.isWaiting { await Task.yield() }
        model.toggle(model.missing[0])
        #expect(model.selected.count == 1)
        // El toque espera a que termine de leer: el botón se ve ocupado y otro toque no lo hace dos veces.
        let adding = Task { await model.add() }
        while !model.isWorking { await Task.yield() }
        #expect(store.drafts.isEmpty && model.isReading)
        #expect(model.operation == .add)
        model.toggle(model.missing[0])
        #expect(model.selected.count == 1)
        await model.add()
        store.waits = false
        await reading.value
        await adding.value
        #expect(!model.isWorking && !model.isReading)
        #expect(store.drafts.count == 1 && workouts[0].healthWorkoutID == nil && model.result?.added == 1)

        store.waits = true
        let undoing = Task { await model.undo() }
        for _ in 0..<200 where !store.isWaiting { try await Task.sleep(for: .milliseconds(5)) }
        #expect(model.operation == .undo)
        store.waits = false
        await undoing.value
        #expect(model.operation == nil && model.recovered == 0)
    }

    @Test("Los que Cénit ya tenía en Salud se anotan y no se quedan en la lista")
    func settlesSaved() async throws {
        let (store, context, workouts, dates) = try await setup()
        _ = await HealthRecovery.add(workouts, context: context, store: store)
        workouts[0].healthWorkoutID = nil
        let model = HealthRecoveryModel(context: context, store: store, affected: dates)
        await model.load()
        #expect(model.items.isEmpty && workouts[0].healthWorkoutID != nil && model.entry == .added(1))
    }

    @Test("Si Salud deja de contestar después de agregar, lo agregado se sigue diciendo")
    func keepsResult() async throws {
        let (store, context, _, dates) = try await setup()
        let model = HealthRecoveryModel(context: context, store: store, affected: dates)
        await model.load()
        await model.add()
        store.failsReading = true
        await model.load()
        #expect(model.phase == .unreadable && model.result?.added == 1)
    }

    @Test("Quitar borra solo los agregados y las sesiones siguen en Cénit")
    func undoes() async throws {
        let (store, context, workouts, dates) = try await setup(2)
        let foreign = try overlapping(workouts[1])
        store.existing.append(foreign)
        _ = await HealthRecovery.add(workouts, context: context, store: store)
        // Uno normal de Cénit, a otra hora, no se toca.
        let normal = HealthWorkoutInfo(id: UUID(), start: dates.start.addingTimeInterval(-7200), end: dates.start.addingTimeInterval(-3600), isCenit: true)
        store.existing.append(normal)
        #expect(try await HealthRecovery.undo(context: context, store: store, affected: dates) == 1)
        #expect(Set(store.existing.map(\.id)) == [foreign.id, normal.id, Self.old])
        #expect(workouts.allSatisfy { $0.healthWorkoutID == nil && !$0.sortedSets.isEmpty })
        #expect(try await HealthRecovery.undo(context: context, store: store, affected: dates) == 0)
    }

    @Test("La hoja abierta sigue siendo la misma al agregar el último, al quitar y al volver a agregar")
    func sheetStaysOpen() async throws {
        let (store, context, _, dates) = try await setup(2)
        let model = HealthRecoveryModel(context: context, store: store, affected: dates)
        await model.load()
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: HealthSheet(recovery: model, showsRecovery: true).modelContainer(context.container))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        for _ in 0..<100 where host.presentedViewController == nil { try await Task.sleep(for: .milliseconds(50)) }
        let sheet = try #require(host.presentedViewController)
        func stays(_ step: String) async throws {
            for _ in 0..<20 {
                try await Task.sleep(for: .milliseconds(50))
                #expect(host.presentedViewController === sheet && !sheet.isBeingDismissed, "\(step)")
            }
        }
        try await stays("abierta")
        await model.add()
        #expect(model.missing.isEmpty && model.entry == .added(2))
        try await stays("agregados todos")
        await model.undo()
        #expect(model.recovered == 0)
        try await stays("quitados")
        await model.add()
        #expect(model.recovered == 2)
        try await stays("agregados otra vez")
    }

    @Test("La pantalla: elegir, agregar, quitar y no poder leer; con capturas", arguments: [false, true])
    func screen(duo: Bool) async throws {
        let (store, context, workouts, dates) = try await setup(4)
        store.existing.append(try overlapping(workouts[1]))
        let model = HealthRecoveryModel(context: context, store: store, affected: dates)
        let size = duo ? CGSize(width: 466, height: 620) : CGSize(width: 402, height: 760)
        func capture(_ name: String, style: UIUserInterfaceStyle = .light, typeSize: UIContentSizeCategory = .large) throws {
            let view = HealthRecoverySheet(model: model).environment(\.cenitShort, duo).background(CenitColor.sheet)
            let image = try LibraryLayoutTests().render(view, name: "salud-\(name)-\(duo ? "duo" : "iphone")", size: size, regular: false,
                                                        style: style, typeSize: typeSize)
            #expect(image.size == size)
        }
        await model.load()
        #expect(model.items.count == 4 && model.missing.count == 3 && model.selected.count == 3)
        #expect(store.drafts.isEmpty)
        try capture("lista")
        try capture("lista-oscuro", style: .dark)
        try capture("lista-grande", typeSize: .accessibilityLarge)

        // El que se desmarca no se agrega; el que ya está en Salud no se puede marcar.
        model.toggle(model.missing[0])
        model.toggle(try #require(model.items.first { $0.status != .missing }))
        #expect(model.selected.count == 2)
        try capture("sin-marcar")
        await model.add()
        #expect(store.drafts.count == 2 && model.recovered == 2 && model.result?.added == 2)
        #expect(workouts[0].healthWorkoutID == nil)
        // El que se desmarcó sigue desmarcado: otro toque no lo agrega sin querer.
        #expect(model.selected.isEmpty && model.missing.count == 1)
        await model.add()
        #expect(store.drafts.count == 2 && workouts[0].healthWorkoutID == nil)
        try capture("agregados")

        // Marcarlo otra vez quita el aviso de lo que se agregó.
        model.toggle(model.missing[0])
        #expect(model.result == nil && model.selected.count == 1)
        model.toggle(model.missing[0])
        try capture("ninguno")

        await model.undo()
        #expect(model.recovered == 0 && model.missing.count == 3 && model.result == nil)
        store.hidesOthers = true
        await model.load()
        try capture("sin-permiso")
        store.hidesOthers = false
        store.failsReading = true
        await model.load()
        #expect(model.phase == .unreadable)
        try capture("sin-leer")
        store.failsReading = false
        await model.load()
        model.toggle(model.missing[0])
        await model.add()
        #expect(model.missing.isEmpty && model.recovered == 3)
        try capture("listo")
    }

    @Test("No entran las de otras fechas ni las que se guardan en Salud por su cuenta")
    func onlyTheAffected() async throws {
        let (_, context, workouts, dates) = try await setup()
        #expect(HealthRecovery.candidates(in: context, affected: dates).count == 1)
        #expect(HealthRecovery.candidates(in: context, affected: DateInterval(start: dates.end, duration: 86_400)).isEmpty)
        // Justo al corte ya no entra: después, «Solo en el iPhone» es a propósito.
        #expect(HealthRecovery.candidates(in: context, affected: DateInterval(start: dates.start, end: workouts[0].startedAt)).isEmpty)
        let (_, other, _, otherDates) = try await setup(phoneOnly: false)
        #expect(HealthRecovery.candidates(in: other, affected: otherDates).isEmpty)
    }

    @Test("El corte: del 20 de diciembre a la hora en que se instaló la versión que arranca con el reloj")
    func affectedDates() throws {
        let start = try Date("2026-12-20T00:00:00-06:00", strategy: .iso8601), end = try Date("2026-12-25T14:13:03-06:00", strategy: .iso8601)
        #expect(HealthRecovery.affected == DateInterval(start: start, end: end))
    }

    /// Con HealthKit de verdad, en un simulador con Salud encendida y el permiso dado: la
    /// Salud inventada de las demás pruebas no dice si iOS acepta, enseña y borra lo que se escribe.
    @Test("En Salud de verdad: agrega, se lee de vuelta, no se repite y quitar solo borra los agregados",
          .enabled(if: ProcessInfo.processInfo.environment["CENIT_SALUD_REAL"] == "1", "Necesita un simulador con Salud y permiso"))
    func realHealthRoundTrip() async throws {
        let (_, context, workouts, dates) = try await setup(2)
        workouts[0].effort = .hard
        let store = RealHealthWithAnotherApp(other: dates.start.addingTimeInterval(-10 * 86_400))
        try #require(store.shareStatus(.workouts) == .authorized, "Falta el permiso de Salud en este simulador")
        _ = try await HealthRecovery.undo(context: context, store: store, affected: dates)

        // Uno que Cénit guardó como siempre, dentro de las mismas fechas y sin cruzarse: quitar no debe tocarlo.
        let ownStart = try #require(workouts[0].endedAt).addingTimeInterval(3 * 3600)
        let own = try await store.saveWorkout(HealthWorkoutDraft(start: ownStart, end: ownStart.addingTimeInterval(1200), pauses: [],
                                                                 activeKilocalories: nil, syncIdentifier: "prueba-\(UUID().uuidString)",
                                                                 metadata: [:]))
        func inHealth() async throws -> [HealthWorkoutInfo] {
            try await store.real.readWorkouts(from: dates.start, to: dates.end).filter(\.isCenit)
        }
        #expect(try await inHealth().map(\.id) == [own])

        let items = try await HealthRecovery.find(in: context, store: store, affected: dates)
        #expect(items.map(\.status) == [.missing, .missing])
        #expect(try await inHealth().count == 1, "Buscar no escribe")
        #expect(await HealthRecovery.add(items.map(\.workout), context: context, store: store) == .init(added: 2))

        let added = try await HealthRecovery.recovered(store: store, affected: dates).sorted { $0.start < $1.start }
        #expect(added.map(\.id.uuidString) == workouts.compactMap(\.healthWorkoutID))
        for (saved, workout) in zip(added, workouts) {
            #expect(abs(saved.start.timeIntervalSince(workout.startedAt)) < 1)
            let end = try #require(workout.endedAt)
            #expect(abs(saved.end.timeIntervalSince(end)) < 1)
        }

        // Como si Cénit hubiera olvidado que ya los agregó: los reconoce y no los repite.
        for workout in workouts { workout.healthWorkoutID = nil }
        #expect(await HealthRecovery.add(workouts, context: context, store: store) == .init(skipped: 2))
        #expect(try await inHealth().count == 3)

        #expect(try await HealthRecovery.undo(context: context, store: store, affected: dates) == 2)
        #expect(try await inHealth().map(\.id) == [own], "Quitar borra solo los agregados")
        #expect(workouts.allSatisfy { $0.healthWorkoutID == nil && !$0.sortedSets.isEmpty })
        try await store.deleteWorkout(own)
        #expect(try await inHealth().isEmpty)
    }
}

/// La Salud del simulador, más un entrenamiento viejo de otra app: ahí no hay quien guarde uno, y sin él Cénit no agrega nada.
private final class RealHealthWithAnotherApp: HealthStoring, @unchecked Sendable {
    let real = SystemHealthStore()
    let other: Date
    init(other: Date) { self.other = other }

    var isAvailable: Bool { real.isAvailable }
    func shareStatus(_ kind: HealthShareKind) -> HealthShareStatus { real.shareStatus(kind) }
    func heartRateUpdates(since date: Date) -> AsyncStream<[HeartRateSample]> { real.heartRateUpdates(since: date) }
    func heartRates(from start: Date, to end: Date) async -> [HeartRateSample] { await real.heartRates(from: start, to: end) }
    func activeEnergyFromOtherSources(from start: Date, to end: Date) async -> Double? {
        await real.activeEnergyFromOtherSources(from: start, to: end)
    }
    func workouts(from start: Date, to end: Date) async -> [HealthWorkoutInfo] { await real.workouts(from: start, to: end) }
    func readWorkouts(from start: Date, to end: Date) async throws -> [HealthWorkoutInfo] {
        let found = try await real.readWorkouts(from: start, to: end)
        guard start <= other, end >= other else { return found }
        return found + [HealthWorkoutInfo(id: UUID(), start: other, end: other.addingTimeInterval(3600), isCenit: false, sourceName: "Otra app")]
    }
    func estimatedEffort(from start: Date, to end: Date) async -> Int? { await real.estimatedEffort(from: start, to: end) }
    func saveWorkout(_ draft: HealthWorkoutDraft) async throws -> UUID { try await real.saveWorkout(draft) }
    func deleteWorkout(_ id: UUID) async throws { try await real.deleteWorkout(id) }
    func relateEffort(_ score: Int, toWorkout id: UUID) async throws { try await real.relateEffort(score, toWorkout: id) }
    func latestBodyMass() async -> Double? { await real.latestBodyMass() }
    func saveBodyMass(_ draft: HealthBodyMassDraft) async throws { try await real.saveBodyMass(draft) }
    func deleteBodyMass(syncIdentifier: String) async throws { try await real.deleteBodyMass(syncIdentifier: syncIdentifier) }
    func bodyMassReadings(from start: Date, to end: Date) async -> [BodyMassReading] { await real.bodyMassReadings(from: start, to: end) }
    func latestHeight() async -> Double? { await real.latestHeight() }
    func heartRateZones() async -> HeartRateZones? { await real.heartRateZones() }
}
