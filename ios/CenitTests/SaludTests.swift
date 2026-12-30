import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Un `HKHealthStore` falso: lo que hay en "Salud" y lo que Cénit guardó.
final class FakeHealthStore: HealthStoring, @unchecked Sendable {
    private let lock = NSLock()
    var isAvailable = true
    var statuses: [HealthShareKind: HealthShareStatus] = [.workouts: .authorized, .activeEnergy: .authorized, .effort: .authorized,
                                                          .bodyMass: .authorized]
    var samples: [HeartRateSample] = []
    var otherEnergy: Double?
    var existing: [HealthWorkoutInfo] = []
    var estimate: Int?
    var bodyMass: Double?
    var height: Double?
    var zones: HeartRateZones?
    private var continuation: AsyncStream<[HeartRateSample]>.Continuation?
    private(set) var drafts: [HealthWorkoutDraft] = []
    /// Cuántas veces un guardado reemplazó a otro con la misma identidad.
    private(set) var replaced = 0
    private(set) var deleted: [UUID] = []
    private(set) var related: [(score: Int, workout: UUID)] = []

    /// Todo negado: no se lee nada y guardar falla.
    static func denied() -> FakeHealthStore {
        let store = FakeHealthStore()
        store.statuses = [.workouts: .denied, .activeEnergy: .denied, .effort: .denied, .bodyMass: .denied]
        return store
    }

    private var isDenied: Bool { statuses.values.allSatisfy { $0 == .denied } }

    func shareStatus(_ kind: HealthShareKind) -> HealthShareStatus { statuses[kind] ?? .notDetermined }

    func heartRateUpdates(since date: Date) -> AsyncStream<[HeartRateSample]> {
        AsyncStream { continuation in
            let initial = lock.withLock { () -> [HeartRateSample] in
                self.continuation = continuation
                return isDenied ? [] : samples.filter { $0.date >= date }
            }
            if !initial.isEmpty { continuation.yield(initial) }
        }
    }

    /// Llega una muestra nueva (como si la escribiera el reloj).
    func push(_ batch: [HeartRateSample]) {
        let continuation = lock.withLock { () -> AsyncStream<[HeartRateSample]>.Continuation? in
            samples += batch
            return self.continuation
        }
        continuation?.yield(batch)
    }

    func heartRates(from start: Date, to end: Date) async -> [HeartRateSample] {
        lock.withLock { isDenied ? [] : samples.filter { $0.date >= start && $0.date <= end } }
    }

    func activeEnergyFromOtherSources(from start: Date, to end: Date) async -> Double? { isDenied ? nil : otherEnergy }

    /// Salud falla al leer (bloqueada, por ejemplo): no es lo mismo que «no hay nada».
    var failsReading = false
    var failsDeleting = false
    /// Sin permiso de leer: Salud contesta sin error, pero solo con lo de Cénit.
    var hidesOthers = false
    /// Salud tarda en contestar hasta que se apaga; `isWaiting` avisa que alguien ya está esperando.
    var waits = false
    private(set) var isWaiting = false
    /// Cuántos entrenamientos deja guardar antes de fallar: la app que se cierra a la mitad.
    var savesLeft = Int.max
    var duringReport: (@MainActor @Sendable () -> Void)?
    var duringSave: (@MainActor @Sendable () -> Void)?

    func readWorkouts(from start: Date, to end: Date) async throws -> [HealthWorkoutInfo] {
        while waits {
            isWaiting = true
            try await Task.sleep(for: .milliseconds(5))
        }
        isWaiting = false
        if failsReading { throw HealthError.notReadable }
        return await workouts(from: start, to: end)
    }

    func workouts(from start: Date, to end: Date) async -> [HealthWorkoutInfo] {
        lock.withLock { isDenied ? [] : existing.filter { $0.end > start && $0.start < end && ($0.isCenit || !hidesOthers) } }
    }

    func estimatedEffort(from start: Date, to end: Date) async -> Int? { isDenied ? nil : estimate }

    func saveWorkout(_ draft: HealthWorkoutDraft) async throws -> UUID {
        guard shareStatus(.workouts) == .authorized, savesLeft > 0 else { throw HealthError.notSaved }
        await duringSave?()
        savesLeft -= 1
        let id = UUID()
        lock.withLock {
            // Como HealthKit con `HKMetadataKeySyncIdentifier`: guardar otra vez la misma identidad reemplaza al anterior.
            if let index = drafts.firstIndex(where: { $0.syncIdentifier == draft.syncIdentifier }) {
                let old = drafts.remove(at: index)
                existing.removeAll { $0.isCenit && $0.start == old.start && $0.end == old.end }
                replaced += 1
            }
            drafts.append(draft)
            existing.append(HealthWorkoutInfo(id: id, start: draft.start, end: draft.end, isCenit: true,
                                              activeKilocalories: draft.activeKilocalories, syncIdentifier: draft.syncIdentifier,
                                              metadata: draft.metadata))
        }
        return id
    }

    func deleteWorkout(_ id: UUID) async throws {
        // Como HealthKit: solo se borra lo que guardó esta app (lo del reloj de Cénit es otra fuente).
        let foreign = lock.withLock { existing.contains { $0.id == id && !$0.isCenit } }
        if foreign || failsDeleting { throw HealthError.notSaved }
        lock.withLock {
            deleted.append(id)
            existing.removeAll { $0.id == id }
        }
    }

    func relateEffort(_ score: Int, toWorkout id: UUID) async throws {
        guard shareStatus(.effort) == .authorized else { throw HealthError.notSaved }
        lock.withLock { related.append((score, id)) }
    }

    func latestBodyMass() async -> Double? {
        await duringReport?()
        return isDenied ? nil : bodyMass
    }
    /// Las muestras de peso que guardó Cénit, por su identidad (como HealthKit: la misma identidad reemplaza).
    private(set) var savedBodyMass: [String: HealthBodyMassDraft] = [:]
    private var weightCalls = 0
    var bodyMassCalls: Int { lock.withLock { weightCalls } }
    private(set) var bodyMassReplaced = 0
    func saveBodyMass(_ draft: HealthBodyMassDraft) async throws {
        lock.withLock { weightCalls += 1 }
        guard shareStatus(.bodyMass) == .authorized else { throw HealthError.notSaved }
        lock.withLock {
            if savedBodyMass[draft.syncIdentifier] != nil { bodyMassReplaced += 1 }
            savedBodyMass[draft.syncIdentifier] = draft
        }
    }
    func deleteBodyMass(syncIdentifier: String) async throws {
        lock.withLock { weightCalls += 1 }
        guard shareStatus(.bodyMass) == .authorized else { throw HealthError.notSaved }
        _ = lock.withLock { savedBodyMass.removeValue(forKey: syncIdentifier) }
    }
    /// Las lecturas de peso corporal que hay en "Salud".
    var bodyMassSamples: [BodyMassReading] = []
    func bodyMassReadings(from start: Date, to end: Date) async -> [BodyMassReading] {
        isDenied ? [] : bodyMassSamples.filter { $0.date >= start && $0.date <= end }
    }
    func latestHeight() async -> Double? { isDenied ? nil : height }
    func heartRateZones() async -> HeartRateZones? { isDenied ? nil : zones }
}

/// Zonas de Salud típicas (iOS 27): techos de 1 a 4; la 5 sin techo.
let healthZones = HeartRateZones(upperBounds: [118, 136, 153, 170, .infinity])

/// Espera a que se cumpla algo que llega por una tarea (el pulso por el flujo del almacén).
@MainActor
func eventually(_ condition: () -> Bool) async {
    for _ in 0..<200 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
}

@MainActor
@Suite("Apple Salud")
struct SaludTests {
    private func pulse(_ start: Date, _ pairs: [(TimeInterval, Double)]) -> [HeartRateSample] {
        pairs.map { HeartRateSample(date: start.addingTimeInterval($0.0), bpm: $0.1) }
    }

    // MARK: Pulso en vivo

    @Test func pulseArrivesFromTheStore() async {
        let store = FakeHealthStore()
        let source = HealthKitHeartRateSource(store: store)
        source.start(at: canvasToday)
        #expect(source.heartRate(at: canvasToday, restStartedAt: nil) == nil)
        store.push(pulse(canvasToday, [(10, 132), (15, 140)]))
        await eventually { source.sampleCount == 2 }
        #expect(source.heartRate(at: canvasToday.addingTimeInterval(20), restStartedAt: nil) == 140)
        // El pico de la serie: lo más alto desde 90 s antes del descanso.
        store.push(pulse(canvasToday, [(60, 161), (90, 150), (150, 110)]))
        await eventually { source.sampleCount == 5 }
        let rest = canvasToday.addingTimeInterval(62)
        #expect(source.peak(restStartedAt: rest) == 161)
        source.stop()
    }

    @Test func restByPulseUsesHealthSamples() {
        let source = HealthKitHeartRateSource(store: FakeHealthStore())
        let rest = canvasToday
        source.ingest(pulse(rest, [(-20, 150), (0, 160), (60, 125), (130, 110)]))
        let plan = RestEngine.plan(after: .normal, reps: 10, rpe: 7, setting: .heartRateRecovery(drop: 0.30), durations: .standard)
        // Meta: −30 % desde 160 = 112. A los 60 s va en 125: esperando.
        let waiting = RestClock.status(plan, elapsed: 60, heartRate: source.heartRate(at: rest.addingTimeInterval(60), restStartedAt: rest),
                                       peak: source.peak(restStartedAt: rest))
        #expect(waiting.phase == .waitingForHeartRate)
        #expect(waiting.targetHeartRate == 112)
        let reached = RestClock.status(plan, elapsed: 130, heartRate: source.heartRate(at: rest.addingTimeInterval(130), restStartedAt: rest),
                                       peak: source.peak(restStartedAt: rest))
        #expect(reached.phase == .heartRateReached)
    }

    @Test func withoutRecentSamplesRestFallsBackToTime() {
        let source = HealthKitHeartRateSource(store: FakeHealthStore())
        let rest = canvasToday
        let plan = RestEngine.plan(after: .normal, reps: 10, rpe: 7, setting: .heartRateRecovery(drop: 0.30), durations: .standard)
        // Sin muestras: nil, y el descanso cuenta con el tiempo automático.
        #expect(source.heartRate(at: rest, restStartedAt: rest) == nil)
        let none = RestClock.status(plan, elapsed: 30, heartRate: source.heartRate(at: rest.addingTimeInterval(30), restStartedAt: rest),
                                    peak: source.peak(restStartedAt: rest))
        #expect(none.phase == .fallbackCounting)
        // Una muestra vieja (más de 60 s) tampoco vale.
        source.ingest(pulse(rest, [(-200, 150)]))
        #expect(source.heartRate(at: rest, restStartedAt: rest) == nil)
        #expect(source.heartRate(at: rest.addingTimeInterval(-150), restStartedAt: nil) == 150)
    }

    @Test func sessionRestFallsBackWithoutWatch() throws {
        let context = try makeContext()
        let store = FakeHealthStore()
        let source = HealthKitHeartRateSource(store: store)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday),
                                 heartRate: source, health: HealthKitHealthSource(store: store))
        model.applyRest(.heartRateRecovery(drop: 0.30), scope: .always)
        while model.currentSpec?.kind == .warmup { model.primaryAction(); if model.isResting { model.endRest(ready: false) } }
        model.primaryAction()
        #expect(model.isResting)
        #expect(model.currentHeartRate == nil)
        #expect(model.restStatus?.phase == .fallbackCounting)
        // Llega el pulso del reloj: el descanso pasa a esperar el pulso.
        source.ingest(pulse(canvasToday, [(-10, 158), (0, 140)]))
        #expect(model.currentHeartRate == 140)
        #expect(model.restStatus?.phase == .waitingForHeartRate)
        model.discard()
    }

    // MARK: Guardar en Salud

    @Test func finishReadsHealthAndSavesTheWorkout() async throws {
        let context = try makeContext()
        UserProfile.current(in: context).bodyMassKilograms = 80
        let store = FakeHealthStore()
        store.zones = healthZones
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock,
                                 heartRate: HealthKitHeartRateSource(store: store), health: HealthKitHealthSource(store: store))
        store.push(pulse(canvasToday, (0..<120).map { (Double($0) * 30, $0 % 4 == 0 ? 158 : 112) }))
        clock.advance(600)
        model.pause()
        clock.advance(120)
        model.resume()
        for _ in 0..<6 {
            clock.advance(90)
            if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
        }
        clock.advance(1800)
        model.finish()
        // El Fin aparece ya, sin cifras de Salud ("–"), y luego llegan.
        #expect(FinView.figure(model.summary?.health?.activeKilocalories, mode: .justFinished) == "–")
        await model.healthTask?.value
        let health = try #require(model.summary?.health)
        #expect(health.peakHeartRate == 158)
        #expect(health.averageHeartRate != nil)
        // Sin calorías de otras fuentes: estimado con 80 kg (2.5 × 80 × horas activas).
        let hours = model.session.activeDuration(at: model.session.endedAt!) / 3600
        #expect(health.activeKilocalories == (2.5 * 80 * hours).rounded())
        #expect(model.healthReport?.kilocalorieSource == .estimate)
        #expect(model.healthReport?.zones?.count == 5)
        #expect(model.healthReport?.trace.isEmpty == false)

        model.setSessionEffort(.hard)
        model.save()
        await model.healthTask?.value
        let draft = try #require(store.drafts.first)
        #expect(store.drafts.count == 1)
        #expect(draft.start == model.session.startedAt && draft.end == model.session.endedAt)
        // La duración sin pausas: rango − pausas = tiempo activo.
        let paused = draft.pauses.reduce(0) { $0 + $1.duration }
        #expect(abs(draft.end.timeIntervalSince(draft.start) - paused - model.session.activeDuration(at: draft.end)) < 1)
        #expect(draft.pauses.first?.duration == 120)
        #expect(draft.activeKilocalories == health.activeKilocalories)
        #expect(draft.metadata[CenitHealthMetadata.routine] == model.session.routineName)
        #expect(draft.syncIdentifier.hasPrefix("cenit.workout."))
        #expect(store.related.map(\.score) == [EffortLevel.hard.healthEffortScore])
        guard case .saved(let id) = model.healthSaveOutcome else { Issue.record("No se guardó"); return }
        let saved = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                                                 sortBy: [SortDescriptor(\.startedAt, order: .reverse)])).first)
        #expect(saved.healthWorkoutID == id.uuidString)
        #expect(saved.peakHeartRate == 158)
    }

    // MARK: Guardar solo al terminar

    /// Una sesión corta con HealthKit falso, terminada y con Salud ya leído y guardado.
    private func finishedSession(_ store: FakeHealthStore) async throws -> (SessionModel, ModelContext) {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock,
                                 heartRate: HealthKitHeartRateSource(store: store), health: HealthKitHealthSource(store: store))
        for _ in 0..<4 {
            clock.advance(90)
            if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
        }
        clock.advance(600)
        model.finish()
        await model.healthTask?.value
        return (model, context)
    }

    private func savedWorkout(_ context: ModelContext) throws -> Workout {
        try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                               sortBy: [SortDescriptor(\.startedAt, order: .reverse)])).first)
    }

    @Test func finishSavesToHealthWithoutTappingSave() async throws {
        let store = FakeHealthStore()
        let (model, context) = try await finishedSession(store)
        // Sin tocar "Guardar" (la persona cerró la app en el Fin): ya está en Salud, sin esfuerzo.
        #expect(store.drafts.count == 1)
        #expect(store.related.isEmpty)
        guard case .saved(let id) = model.healthSaveOutcome else { Issue.record("No se guardó solo"); return }
        #expect(try savedWorkout(context).healthWorkoutID == id.uuidString)
        #expect(store.drafts.first?.syncIdentifier.hasPrefix("cenit.workout.") == true)
    }

    @Test func saveAfterwardsOnlyAddsTheEffort() async throws {
        let store = FakeHealthStore()
        let (model, context) = try await finishedSession(store)
        guard case .saved(let id) = model.healthSaveOutcome else { Issue.record("No se guardó solo"); return }
        model.setSessionEffort(.hard)
        model.save()
        await model.healthTask?.value
        // No se guarda otro entrenamiento: el esfuerzo se liga al que ya está.
        #expect(store.drafts.count == 1)
        #expect(store.related.map(\.workout) == [id])
        #expect(store.related.map(\.score) == [EffortLevel.hard.healthEffortScore])
        #expect(model.healthSaveOutcome == .saved(id))
        #expect(try savedWorkout(context).effort == .hard)
        // Guardar sin esfuerzo elegido no liga nada.
        let (plain, _) = try await finishedSession(FakeHealthStore())
        plain.save()
        await plain.healthTask?.value
        #expect(plain.healthSaveOutcome != .notSaved)
    }

    @Test func backgroundOnFinKeepsTheChosenEffort() async throws {
        let store = FakeHealthStore()
        let (model, context) = try await finishedSession(store)
        model.setSessionEffort(.veryHard)
        await model.persistForBackground()?.value
        #expect(store.related.map(\.score) == [8])
        #expect(try savedWorkout(context).effort == .veryHard)
        // Si después toca "Guardar", no se liga dos veces el mismo esfuerzo ni se guarda otro entrenamiento.
        model.save()
        await model.healthTask?.value
        #expect(store.related.count == 1)
        #expect(store.drafts.count == 1)
    }

    @Test("Descartar después de guardar automáticamente retira el entrenamiento propio de Salud")
    func discardAfterAutoSave() async throws {
        let store = FakeHealthStore()
        let (model, _) = try await finishedSession(store)
        guard case .saved(let own) = model.healthSaveOutcome else { Issue.record("Faltó el autoguardado"); return }
        model.discard()
        await model.healthTask?.value
        #expect(store.deleted == [own])
        #expect(store.existing.isEmpty)
    }

    @Test("El esfuerzo guardado en segundo plano sigue al entrenamiento del reloj si llega tarde")
    func backgroundEffortFollowsWatch() async throws {
        let store = FakeHealthStore()
        let (model, _) = try await finishedSession(store)
        guard case .saved(let own) = model.healthSaveOutcome else { Issue.record("Faltó el autoguardado"); return }
        model.setSessionEffort(.hard)
        await model.persistForBackground()?.value
        #expect(store.related.map(\.workout) == [own])
        let watchID = UUID()
        let range = model.healthRange
        store.existing.append(HealthWorkoutInfo(id: watchID, start: range.start, end: range.end, isCenit: false, activeKilocalories: 300))
        model.save()
        await model.healthTask?.value
        await model.persistForBackground()?.value
        #expect(model.healthSaveOutcome == .associated(watchID))
        #expect(store.deleted == [own])
        #expect(store.related.filter { $0.workout == watchID }.map(\.score) == [EffortLevel.hard.healthEffortScore])
        model.discard()
        await model.healthTask?.value
        #expect(store.deleted == [own])
        #expect(store.existing.map(\.id) == [watchID])
    }

    @Test func watchWorkoutArrivingAfterTheAutoSaveWins() async throws {
        let store = FakeHealthStore()
        let (model, _) = try await finishedSession(store)
        guard case .saved(let own) = model.healthSaveOutcome else { Issue.record("No se guardó solo"); return }
        let watchID = UUID()
        let range = model.healthRange
        store.existing.append(HealthWorkoutInfo(id: watchID, start: range.start, end: range.end, isCenit: false, activeKilocalories: 300))
        model.setSessionEffort(.good)
        model.save()
        await model.healthTask?.value
        #expect(model.healthSaveOutcome == .associated(watchID))
        #expect(store.deleted == [own])
        #expect(store.related.map(\.workout) == [watchID])
        #expect(store.drafts.count == 1)
    }

    @Test func caloriesFromOtherSourcesAreNotWrittenAgain() async {
        let store = FakeHealthStore()
        store.otherEnergy = 287.4
        let source = HealthKitHealthSource(store: store)
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3000), activeDuration: 3000,
                                       bodyMassKilograms: 80)
        let report = await source.report(for: range)
        #expect(report.health?.activeKilocalories == 287)
        #expect(report.kilocalorieSource == .otherSamples)
        _ = await source.save(range, report: report, effort: nil)
        #expect(store.drafts.first?.activeKilocalories == nil)
        #expect(store.related.isEmpty)
    }

    // MARK: Permiso negado

    @Test func deniedKeepsTheAppWorking() async throws {
        let context = try makeContext()
        let store = FakeHealthStore.denied()
        let source = HealthKitHealthSource(store: store)
        #expect(source.connection == .notConnected)
        #expect(HealthStatus(source.connection).value == inRunLanguage("Sin conectar", en: "Not connected"))
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday),
                                 heartRate: HealthKitHeartRateSource(store: store), health: source)
        model.primaryAction()
        model.finish()
        await model.healthTask?.value
        #expect(model.summary?.health == nil)
        #expect(FinView.figure(model.summary?.health?.averageHeartRate, mode: .justFinished) == "–")
        model.setSessionEffort(.good)
        model.save()
        await model.healthTask?.value
        #expect(model.healthSaveOutcome == .notSaved)
        #expect(store.drafts.isEmpty)
        let saved = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                                                 sortBy: [SortDescriptor(\.startedAt, order: .reverse)])).first)
        #expect(saved.effort == .good)
        #expect(saved.healthWorkoutID == nil)
    }

    @Test func connectionStates() {
        let store = FakeHealthStore()
        #expect(HealthKitHealthSource(store: store).connection == .connected)
        store.statuses[.effort] = .denied
        #expect(HealthKitHealthSource(store: store).connection == .partial)
        store.statuses = [:]
        #expect(HealthKitHealthSource(store: store).connection == .notConnected)
        store.isAvailable = false
        #expect(HealthKitHealthSource(store: store).connection == .unavailable)
        #expect(HealthStatus.connected.value == inRunLanguage("Conectado", en: "Connected"))
        #expect(HealthStatus.partial.value == inRunLanguage("Faltan permisos", en: "Missing access"))
        // Las demos y las pruebas: simulado, "Sin conectar" como antes.
        #expect(SimulatedHealth().connection == .notConnected)
    }

    // MARK: Zonas

    @Test func zonesWithIOS27() async {
        let store = FakeHealthStore()
        store.zones = healthZones
        let source = HealthKitHeartRateSource(store: store)
        source.start(at: canvasToday)
        await eventually { source.zones != nil }
        #expect(source.zones == healthZones)
        // "Zona de Salud": listo al volver a la zona 1 (debajo de 118).
        let rest = canvasToday
        source.ingest(pulse(rest, [(0, 150), (125, 115)]))
        let plan = RestEngine.plan(after: .normal, reps: 10, rpe: 7, setting: .heartRateZone(zone: 1), durations: .standard)
        let status = RestClock.status(plan, elapsed: 125, heartRate: source.heartRate(at: rest.addingTimeInterval(125), restStartedAt: rest),
                                      peak: source.peak(restStartedAt: rest), zones: source.zones)
        #expect(status.targetHeartRate == 118)
        #expect(status.phase == .heartRateReached)
        // Las fracciones del Fin.
        let fractions = HealthMath.zoneFractions(pulse(rest, [(0, 100), (30, 125), (60, 140), (90, 160), (120, 180)]),
                                                 zones: healthZones, end: rest.addingTimeInterval(150))
        #expect(fractions == [20, 20, 20, 20, 20])
        source.stop()
        // Desde la configuración de HealthKit (mínimo y máximo por zona).
        #expect(HeartRateZones(healthKit: [(nil, 118), (118, 136), (136, 153), (153, 170), (170, nil)]) == healthZones)
    }

    @Test func zonesBeforeIOS27FallBackToTime() async {
        let store = FakeHealthStore()
        store.zones = nil
        let source = HealthKitHeartRateSource(store: store)
        source.start(at: canvasToday)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(source.zones == nil)
        let rest = canvasToday
        store.push(pulse(rest, [(0, 150), (60, 110)]))
        await eventually { source.sampleCount == 2 }
        let plan = RestEngine.plan(after: .normal, reps: 10, rpe: 7, setting: .heartRateZone(zone: 1), durations: .standard)
        let status = RestClock.status(plan, elapsed: 60, heartRate: source.heartRate(at: rest.addingTimeInterval(60), restStartedAt: rest),
                                      peak: source.peak(restStartedAt: rest), zones: source.zones)
        #expect(status.phase == .fallbackCounting)
        // Y el Fin no dibuja la barra de zonas.
        let report = await HealthKitHealthSource(store: store)
            .report(for: HealthWorkoutRange(start: rest, end: rest.addingTimeInterval(600), activeDuration: 600))
        #expect(report.zones == nil)
        #expect(report.health?.peakHeartRate == 150)
        source.stop()
    }

    // MARK: Sin duplicar

    @Test func watchWorkoutIsNotDuplicated() async {
        let store = FakeHealthStore()
        let watchID = UUID()
        // El reloj registró de 9:43 a 10:40; la sesión de Cénit fue de 9:41 a 10:41.
        store.existing = [HealthWorkoutInfo(id: watchID, start: canvasToday.addingTimeInterval(120), end: canvasToday.addingTimeInterval(3540),
                                            isCenit: false, activeKilocalories: 402)]
        store.estimate = 7
        let source = HealthKitHealthSource(store: store)
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3600), activeDuration: 3600)
        let report = await source.report(for: range)
        #expect(report.watchWorkoutID == watchID)
        #expect(report.health?.activeKilocalories == 402)
        #expect(report.kilocalorieSource == .watchWorkout)
        #expect(report.health?.estimatedEffortScore == 7)
        let outcome = await source.save(range, report: report, effort: .veryHard)
        #expect(outcome == .associated(watchID))
        #expect(store.drafts.isEmpty)
        #expect(store.related.map(\.workout) == [watchID])
        #expect(store.related.map(\.score) == [8])
    }

    @Test("El margen del reloj no une dos entrenamientos sin tiempo en común")
    func watchMustOverlap() {
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3600), activeDuration: 3600)
        var watch = HealthWorkoutInfo(id: UUID(), start: range.start.addingTimeInterval(-240), end: range.start.addingTimeInterval(-60),
                                      isCenit: false, activeKilocalories: nil, bundleIdentifier: HealthWorkoutInfo.cenitWatchBundle)
        #expect(HealthDuplicates.share(range, watch) == 0)
        watch.end = range.start
        #expect(HealthDuplicates.match(for: range, in: [watch]) == nil)
        watch.end = range.start.addingTimeInterval(1)
        #expect(HealthDuplicates.match(for: range, in: [watch]) == nil)
        watch.end = range.start.addingTimeInterval(239)
        #expect(HealthDuplicates.match(for: range, in: [watch]) == nil)
        watch.end = range.start.addingTimeInterval(240)
        #expect(HealthDuplicates.match(for: range, in: [watch]) == watch)
    }

    @Test("Dos copias antiguas ambiguas se conservan y solo se retira la identificada por el teléfono")
    func ambiguousLegacyWorkouts() async {
        let store = FakeHealthStore()
        let source = HealthKitHealthSource(store: store)
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3600), activeDuration: 3600)
        let first = HealthWorkoutInfo(id: UUID(), start: range.start, end: range.end, isCenit: true, activeKilocalories: nil)
        var second = first
        second.id = UUID()
        let watch = HealthWorkoutInfo(id: UUID(), start: range.start, end: range.end, isCenit: false, activeKilocalories: 300)
        store.existing = [first, second, watch]
        let report = await source.report(for: range)
        #expect(report.cenitWorkoutID == nil)
        _ = await source.associateWithWatch(range, effort: nil)
        #expect(store.deleted.isEmpty)
        _ = await source.update(after: .saved(second.id), range: range, report: report, effort: nil)
        #expect(store.deleted == [second.id])
        // El UUID anterior ya no está. Ni siquiera una única sesión de horas idénticas lo sustituye.
        _ = await source.update(after: .saved(second.id), range: range, report: report, effort: nil)
        #expect(store.deleted == [second.id])
        #expect(store.existing == [first, watch])
    }

    @Test("Asociar el reloj conserva las sesiones solapadas y las de otra identidad", arguments: [0, 1, 2])
    func matchingWatchPreservesOtherSessions(_ path: Int) async {
        let store = FakeHealthStore()
        let source = HealthKitHealthSource(store: store)
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3600), activeDuration: 3600)
        let own = HealthWorkoutInfo(id: UUID(), start: range.start, end: range.end, isCenit: true, activeKilocalories: nil,
                                    syncIdentifier: path == 2 ? nil : range.syncIdentifier)
        var partial = own
        partial.id = UUID()
        partial.syncIdentifier = nil
        partial.start = range.start.addingTimeInterval(-3000)
        partial.end = range.start.addingTimeInterval(600)
        var other = own
        other.id = UUID()
        other.syncIdentifier = "otra-sesion"
        let watch = HealthWorkoutInfo(id: UUID(), start: range.start, end: range.end, isCenit: false, activeKilocalories: 340)
        store.existing = [partial, other, watch, own]
        let report = await source.report(for: range)
        #expect(report.cenitWorkoutID == own.id)
        let result: HealthSaveOutcome?
        switch path {
        case 0: result = await source.save(range, report: report, effort: nil)
        case 1: result = await source.update(after: .saved(own.id), range: range, report: report, effort: nil)
        default: result = await source.associateWithWatch(range, effort: nil)
        }
        #expect(result == .associated(watch.id))
        #expect(store.deleted == [own.id])
        #expect(store.existing == [partial, other, watch])
    }

    @Test func lateWatchWorkoutReplacesCenits() async {
        let store = FakeHealthStore()
        let source = HealthKitHealthSource(store: store)
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3600), activeDuration: 3600)
        guard case .saved(let own) = await source.save(range, report: nil, effort: nil) else { Issue.record("No se guardó"); return }
        // El del reloj llega después: al guardar otra vez, se queda el del reloj y se quita el de Cénit.
        let watchID = UUID()
        store.existing.append(HealthWorkoutInfo(id: watchID, start: canvasToday, end: canvasToday.addingTimeInterval(3500),
                                                isCenit: false, activeKilocalories: 380))
        #expect(await source.save(range, report: nil, effort: nil) == .associated(watchID))
        #expect(store.deleted == [own])
        #expect(store.drafts.count == 1)
    }

    @Test func shortOverlapIsNotTheSameWorkout() {
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3600), activeDuration: 3600)
        // Una caminata de 10 minutos dentro de la sesión no es la sesión.
        let walk = HealthWorkoutInfo(id: UUID(), start: canvasToday.addingTimeInterval(600), end: canvasToday.addingTimeInterval(1200),
                                     isCenit: false, activeKilocalories: 40)
        #expect(HealthDuplicates.match(for: range, in: [walk]) == nil)
        // El reloj que se quedó corriendo 30 min de más sí.
        let long = HealthWorkoutInfo(id: UUID(), start: canvasToday, end: canvasToday.addingTimeInterval(5400), isCenit: false,
                                     activeKilocalories: 500)
        #expect(HealthDuplicates.match(for: range, in: [long]) == long)
        // Los de Cénit nunca cuentan como "del reloj".
        let mine = HealthWorkoutInfo(id: UUID(), start: canvasToday, end: canvasToday.addingTimeInterval(3600), isCenit: true,
                                     activeKilocalories: nil)
        #expect(HealthDuplicates.match(for: range, in: [mine]) == nil)
    }

    @Test func savingTwiceKeepsOneSyncIdentity() async {
        let store = FakeHealthStore()
        let source = HealthKitHealthSource(store: store)
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(1800), activeDuration: 1800)
        _ = await source.save(range, report: nil, effort: nil)
        _ = await source.save(range, report: nil, effort: nil)
        // HealthKit reemplaza el de la misma identidad (`HKMetadataKeySyncIdentifier`): la misma en las dos.
        #expect(Set(store.drafts.map(\.syncIdentifier)).count == 1)
    }

    // MARK: Tú

    @Test func profileTakesWeightAndHeightFromHealth() throws {
        let context = try makeContext()
        let defaults = try #require(UserDefaults(suiteName: "salud-\(UUID().uuidString)"))
        let profile = UserProfile.current(in: context)
        profile.bodyMassKilograms = nil
        profile.heightCentimeters = nil
        HealthProfileSync.apply(BodyMeasurements(bodyMassKilograms: 81.26, heightCentimeters: 177.6), to: profile, defaults: defaults)
        #expect(profile.bodyMassKilograms == 81.3)
        #expect(profile.heightCentimeters == 178)
        // Salud cambia: el perfil sigue igual a lo de Salud, así que se actualiza.
        HealthProfileSync.apply(BodyMeasurements(bodyMassKilograms: 80, heightCentimeters: nil), to: profile, defaults: defaults)
        #expect(profile.bodyMassKilograms == 80)
        // El usuario lo cambió a mano: se respeta.
        profile.bodyMassKilograms = 79
        HealthProfileSync.apply(BodyMeasurements(bodyMassKilograms: 82, heightCentimeters: nil), to: profile, defaults: defaults)
        #expect(profile.bodyMassKilograms == 79)
    }

    // MARK: Simulado y textos

    @Test func demosStaySimulated() {
        // Las pruebas (y las demos) usan la versión simulada: una sola fábrica.
        #expect(HealthServices.mode == .simulated)
        #expect(HealthServices.makeHeartRate() is SimulatedHeartRate)
        #expect(HealthServices.health is SimulatedHealth)
        let range = HealthWorkoutRange(start: canvasToday, end: canvasToday.addingTimeInterval(3360), activeDuration: 3360,
                                       workingSetsDone: 19, workingSetsPlanned: 19)
        let report = SimulatedHealth().immediateReport(for: range)
        #expect(report?.health?.activeKilocalories == 412)
        #expect(report?.health?.estimatedEffortScore == 7)
    }

    /// Ninguna clave nueva sin inglés (el catálogo entero lo revisa `LocalizationTests.everyKeyHasEnglish`; aquí, que el
    /// inglés compilado de Salud sí llega).
    @Test func healthTextsHaveEnglish() throws {
        let path = try #require(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let english = try #require(Bundle(path: path))
        func en(_ key: String) -> String { english.localizedString(forKey: key, value: "∅", table: nil) }
        let file = try #require(english.url(forResource: "Localizable", withExtension: "strings"))
        let table = try #require(NSDictionary(contentsOf: file) as? [String: String])
        #expect(en("Faltan permisos") == "Missing access")
        #expect(en("Conectado") == "Connected")
        #expect(en("No disponible") == "Not available")
        #expect(en("Pedir permiso") == "Ask for access")
        #expect(en("Abrir Salud") == "Open Health")
        for status in [HealthStatus.unavailable, .notConnected, .partial, .connected] {
            // En la corrida en inglés ya llega traducido: es un valor del catálogo y no una de sus claves en español.
            if Bundle.main.preferredLocalizations.first == "en" {
                #expect(table.values.contains(status.detail) && table[status.detail] == nil)
            } else {
                let translated = en(status.detail)
                #expect(translated != "∅" && translated != status.detail)
            }
        }
    }
}
