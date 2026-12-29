import Foundation
import os
import CenitCore

let healthLog = Logger(subsystem: "com.cenit.app", category: "Salud")

/// El pulso en vivo desde Salud. Escucha con `HKAnchoredObjectQuery` (por `HealthStoring.heartRateUpdates`) las muestras
/// de frecuencia cardiaca que llegan durante la sesión; las escribe el Apple Watch (o cualquier sensor que guarde en Salud).
///
/// **Decisión: sin `HKWorkoutSession` en el iPhone.** En iOS 26 el iPhone puede abrir su propia sesión, pero esa sesión
/// junta lo que miden el iPhone y los sensores conectados a él; no recibe el pulso del Apple Watch (el espejo solo va del
/// reloj al iPhone, y para eso hace falta la app del reloj). Además duplicaría el entrenamiento si el reloj también
/// registra uno. Cuando exista la app del reloj, ella abrirá la `HKWorkoutSession` y la reflejará en el iPhone; esta fuente
/// se cambia entonces por una que lea el `HKLiveWorkoutBuilder` reflejado, con la misma interfaz.
///
/// Sin una muestra en los últimos `maxSampleAge` segundos no hay señal (nil): el descanso por pulso cae a tiempo
/// (`RestClock`) y la UI lo dice como ya lo hace.
final class HealthKitHeartRateSource: HeartRateSource, @unchecked Sendable {
    /// Una muestra vale como "ahora" hasta 60 s (durante un entrenamiento el reloj escribe cada ~5 s; fuera, cada varios minutos).
    static let maxSampleAge: TimeInterval = 60
    /// El pico de la serie se busca desde 90 s antes de empezar el descanso hasta 15 s después.
    static let peakLookback: TimeInterval = 90
    static let peakLookahead: TimeInterval = 15

    private let store: any HealthStoring
    private let lock = NSLock()
    private var samples: [HeartRateSample] = []
    private var loadedZones: HeartRateZones?
    private var listener: Task<Void, Never>?

    init(store: any HealthStoring) {
        self.store = store
    }

    deinit { listener?.cancel() }

    func start(at date: Date) {
        let alreadyListening = lock.withLock { listener != nil }
        guard !alreadyListening else { return }
        let store = store
        let task = Task { [weak self] in
            let zones = await store.heartRateZones()
            self?.setZones(zones)
            for await batch in store.heartRateUpdates(since: date.addingTimeInterval(-Self.peakLookback)) {
                guard let self else { return }
                self.ingest(batch)
            }
        }
        lock.withLock { listener = task }
    }

    func stop() {
        lock.withLock {
            listener?.cancel()
            listener = nil
        }
    }

    /// Agrega muestras (las del almacén o las de una prueba).
    func ingest(_ batch: [HeartRateSample]) {
        lock.withLock {
            samples.append(contentsOf: batch)
            samples.sort { $0.date < $1.date }
        }
    }

    var zones: HeartRateZones? { lock.withLock { loadedZones } }

    var sampleCount: Int { lock.withLock { samples.count } }

    func heartRate(at date: Date, restStartedAt: Date?) -> Double? {
        lock.withLock {
            guard let last = samples.last(where: { $0.date <= date }), date.timeIntervalSince(last.date) <= Self.maxSampleAge else {
                return nil
            }
            return last.bpm
        }
    }

    func peak(restStartedAt: Date?) -> Double? {
        guard let start = restStartedAt else { return nil }
        let from = start.addingTimeInterval(-Self.peakLookback), to = start.addingTimeInterval(Self.peakLookahead)
        return lock.withLock { samples.filter { $0.date >= from && $0.date <= to }.map(\.bpm).max() }
    }

    private func setZones(_ zones: HeartRateZones?) {
        lock.withLock { loadedZones = zones }
    }
}

/// Lo que Salud dice del entrenamiento y lo que se guarda en Salud, sobre `HealthStoring`.
struct HealthKitHealthSource: HealthSource {
    let store: any HealthStoring

    func immediateReport(for range: HealthWorkoutRange) -> HealthReport? { nil }

    func report(for range: HealthWorkoutRange) async -> HealthReport {
        async let pulse = store.heartRates(from: range.start, to: range.end)
        async let workouts = store.workouts(from: range.start, to: range.end)
        async let zoneBounds = store.heartRateZones()
        let samples = await pulse
        let found = await workouts
        let watch = HealthDuplicates.match(for: range, in: found)
        let cenit = ownWorkout(for: range, in: found)
        // Lo ajeno que se encima con la sesión, al registro (de qué app viene y qué trae). El del reloj de Cénit no (m8).
        for other in HealthForeignWorkouts.overlapping(range.start, range.end, in: found) where !other.isCenitWatch {
            HealthForeignWorkouts.log(other)
        }

        // Calorías: las del entrenamiento del reloj; si no, las de otras fuentes (el reloj las escribe todo el día); si no,
        // un estimado con el peso. Así no se cuentan dos veces.
        var kcal: Double?
        var source: KilocalorieSource?
        if let value = watch?.activeKilocalories, value > 0 {
            (kcal, source) = (value.rounded(), .watchWorkout)
        } else if let value = await store.activeEnergyFromOtherSources(from: range.start, to: range.end), value > 0 {
            (kcal, source) = (value.rounded(), .otherSamples)
        } else {
            var mass = await store.latestBodyMass()
            if mass == nil { mass = range.bodyMassKilograms }
            if let estimate = HealthMath.estimatedKilocalories(activeDuration: range.activeDuration, bodyMassKilograms: mass) {
                (kcal, source) = (estimate, .estimate)
            }
        }
        var estimatedEffort: Int?
        if let watch { estimatedEffort = await store.estimatedEffort(from: watch.start, to: watch.end) }

        let bpm = samples.map(\.bpm)
        let average = bpm.isEmpty ? nil : (bpm.reduce(0, +) / Double(bpm.count)).rounded()
        let health = WorkoutHealth(activeKilocalories: kcal, averageHeartRate: average, peakHeartRate: bpm.max()?.rounded(),
                                   estimatedEffortScore: estimatedEffort)
        let isEmpty = kcal == nil && average == nil && estimatedEffort == nil
        return HealthReport(health: isEmpty ? nil : health,
                            zones: HealthMath.zoneFractions(samples, zones: await zoneBounds, end: range.end),
                            trace: HealthMath.trace(samples, setTimes: range.setTimes, start: range.start, end: range.end),
                            kilocalorieSource: source, watchWorkoutID: watch?.id, cenitWorkoutID: cenit?.id)
    }

    /// Compartir unos minutos no identifica una sesión. Las antiguas sin identificador solo
    /// se reconocen por ambas horas exactas, y solo si hay un único candidato.
    private func ownWorkout(for range: HealthWorkoutRange, in found: [HealthWorkoutInfo], knownID: UUID? = nil) -> HealthWorkoutInfo? {
        let own = found.filter(\.isCenit)
        if let knownID { return own.first { $0.id == knownID } }
        let matches = own.filter { $0.syncIdentifier == range.syncIdentifier }
        if !matches.isEmpty { return matches.count == 1 ? matches.first : nil }
        let legacy = own.filter { $0.syncIdentifier == nil && $0.start == range.start && $0.end == range.end }
        return legacy.count == 1 ? legacy.first : nil
    }

    private func removePhoneCopy(for range: HealthWorkoutRange, in found: [HealthWorkoutInfo], knownID: UUID? = nil) async {
        guard let own = ownWorkout(for: range, in: found, knownID: knownID) else { return }
        do { try await store.deleteWorkout(own.id) }
        catch { healthLog.error("No se retiró la copia del iPhone al asociar el reloj: \(error.localizedDescription, privacy: .public)") }
    }

    func save(_ range: HealthWorkoutRange, report: HealthReport?, effort: EffortLevel?) async -> HealthSaveOutcome {
        guard store.isAvailable else { return .notSaved }
        // Se vuelve a buscar: el entrenamiento del reloj pudo llegar al iPhone después del Fin.
        let found = await store.workouts(from: range.start, to: range.end)
        if let watch = HealthDuplicates.match(for: range, in: found) {
            // El reloj ya lo registró: no se guarda otro. Si Cénit guardó uno antes, se quita.
            await removePhoneCopy(for: range, in: found)
            if let effort { try? await store.relateEffort(effort.healthEffortScore, toWorkout: watch.id) }
            return .associated(watch.id)
        }
        let kcal = report?.kilocalorieSource == .estimate ? report?.health?.activeKilocalories : nil
        let draft = HealthWorkoutDraft(start: range.start, end: range.end, pauses: range.pausesForSaving, activeKilocalories: kcal,
                                       syncIdentifier: range.syncIdentifier, metadata: HealthMath.metadata(for: range))
        let id: UUID
        do {
            id = try await store.saveWorkout(draft)
        } catch {
            healthLog.error("No se guardó el entrenamiento en Salud: \(error.localizedDescription, privacy: .public)")
            return .notSaved
        }
        if let effort {
            do { try await store.relateEffort(effort.healthEffortScore, toWorkout: id) } catch {
                healthLog.error("No se ligó el esfuerzo: \(error.localizedDescription, privacy: .public)")
            }
        }
        healthLog.info("Entrenamiento guardado en Salud: \(id.uuidString, privacy: .public)")
        return .saved(id)
    }

    func update(after outcome: HealthSaveOutcome?, range: HealthWorkoutRange, report: HealthReport?, effort: EffortLevel?) async -> HealthSaveOutcome {
        guard let outcome, outcome != .notSaved else { return await save(range, report: report, effort: effort) }
        guard store.isAvailable else { return outcome }
        var current = outcome
        if case .saved(let knownID) = outcome {
            // El del reloj pudo llegar al iPhone después de que Cénit guardó el suyo: se queda el del reloj.
            let found = await store.workouts(from: range.start, to: range.end)
            if let watch = HealthDuplicates.match(for: range, in: found) {
                await removePhoneCopy(for: range, in: found, knownID: knownID)
                current = .associated(watch.id)
            }
        }
        if let effort {
            switch current {
            case .saved(let id), .associated(let id):
                do { try await store.relateEffort(effort.healthEffortScore, toWorkout: id) } catch {
                    healthLog.error("No se ligó el esfuerzo: \(error.localizedDescription, privacy: .public)")
                }
            case .notSaved: break
            }
        }
        return current
    }

    func retime(_ id: UUID, from old: HealthWorkoutRange, to new: HealthWorkoutRange, effort: EffortLevel?) async -> HealthSaveOutcome? {
        guard store.isAvailable else { return nil }
        let found = await store.workouts(from: old.start, to: old.end)
        guard let own = found.first(where: { $0.id == id }), own.isCenit else { return nil }
        // Las calorías que Cénit escribió (su estimado) se quedan; las del reloj nunca se escriben aquí.
        var metadata = HealthMath.metadata(for: new)
        // Si lo agregó `HealthRecovery`, sigue marcado: así todavía se puede quitar.
        metadata[CenitHealthMetadata.recovered] = own.metadata[CenitHealthMetadata.recovered]
        let draft = HealthWorkoutDraft(start: new.start, end: new.end, pauses: new.pausesForSaving,
                                       activeKilocalories: own.activeKilocalories,
                                       syncIdentifier: own.syncIdentifier ?? old.syncIdentifier, metadata: metadata)
        let saved: UUID
        do {
            saved = try await store.saveWorkout(draft)
        } catch {
            healthLog.error("No se cambió la hora en Salud: \(error.localizedDescription, privacy: .public)")
            return .notSaved
        }
        // Con la misma identidad Salud ya quitó el anterior; si no la tenía, se quita aquí para no dejar dos.
        if saved != id, await store.workouts(from: old.start, to: old.end).contains(where: { $0.id == id }) {
            try? await store.deleteWorkout(id)
        }
        if let effort { try? await store.relateEffort(effort.healthEffortScore, toWorkout: saved) }
        return .saved(saved)
    }

    func bodyMeasurements() async -> BodyMeasurements {
        async let mass = store.latestBodyMass()
        async let height = store.latestHeight()
        return await BodyMeasurements(bodyMassKilograms: mass, heightCentimeters: height, birthDate: store.dateOfBirth())
    }

    func bodyMassHistory(from start: Date, to end: Date) async -> [BodyMassReading] {
        guard store.isAvailable else { return [] }
        return await store.bodyMassReadings(from: start, to: end).sorted { $0.date < $1.date }
    }

    func bodyHistory(_ metric: BodyMetric, from start: Date, to end: Date) async -> [BodyMassReading] {
        guard store.isAvailable else { return [] }
        return await store.bodyReadings(metric, from: start, to: end).sorted { $0.date < $1.date }
    }

    func otherWorkouts(from start: Date, to end: Date) async -> [DateInterval] {
        guard store.isAvailable else { return [] }
        return await store.workouts(from: start, to: end).filter { !$0.isCenit && $0.end > $0.start }
            .map { DateInterval(start: $0.start, end: $0.end) }
    }

    func associateWithWatch(_ range: HealthWorkoutRange, effort: EffortLevel?) async -> HealthSaveOutcome? {
        guard store.isAvailable else { return nil }
        let found = await store.workouts(from: range.start, to: range.end)
        guard let watch = HealthDuplicates.match(for: range, in: found) else { return nil }
        await removePhoneCopy(for: range, in: found)
        if let effort { try? await store.relateEffort(effort.healthEffortScore, toWorkout: watch.id) }
        return .associated(watch.id)
    }

    func removeWorkout(_ id: UUID, range: HealthWorkoutRange) async -> Bool {
        guard store.isAvailable else { return false }
        // Se busca con un día de margen: la hora pudo corregirse antes de borrar.
        let found = await store.workouts(from: range.start.addingTimeInterval(-86_400), to: range.end.addingTimeInterval(86_400))
        // El del reloj de Cénit se intenta también (HealthKit casi siempre lo niega: es otra fuente; entonces lo borra el
        // reloj). Lo de otra app nunca.
        guard let own = found.first(where: { $0.id == id }), own.isCenit || own.isCenitWatch else { return false }
        do {
            try await store.deleteWorkout(id)
            healthLog.info("Entrenamiento borrado de Salud: \(id.uuidString, privacy: .public)")
            return true
        } catch {
            healthLog.error("No se borró el entrenamiento de Salud: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func owner(of id: UUID?, range: HealthWorkoutRange) async -> HealthWorkoutOwner {
        guard store.isAvailable else { return .none }
        let found = await store.workouts(from: range.start.addingTimeInterval(-86_400), to: range.end.addingTimeInterval(86_400))
        if let id, let linked = found.first(where: { $0.id == id }) { return HealthWorkoutOwner(linked) }
        // Sin ligar todavía (llegó del reloj sin iPhone): el del reloj de Cénit que es el de esta sesión.
        let near = found.filter { HealthDuplicates.overlap(range.start, range.end, $0.start, $0.end) > 0 }
        if let watch = HealthDuplicates.match(for: range, in: near.filter(\.isCenitWatch)) { return .cenitWatch(watch) }
        return .none
    }

    func foreignStrengthWorkouts(from start: Date, to end: Date) async -> [HealthWorkoutInfo] {
        guard store.isAvailable else { return [] }
        let found = await store.workouts(from: start, to: end).filter { !$0.isCenit && $0.isStrength && $0.end > $0.start }
        for workout in found where !workout.isCenitWatch { HealthForeignWorkouts.log(workout) }
        return found
    }

    var connection: HealthConnection {
        HealthConnection(statuses: Dictionary(uniqueKeysWithValues: HealthShareKind.allCases.map { ($0, store.shareStatus($0)) }),
                         isAvailable: store.isAvailable)
    }

    /// Se negó todo lo que se guarda (y nada quedó permitido): el usuario dijo que no en la hoja del sistema.
    var isDenied: Bool {
        guard store.isAvailable else { return false }
        let statuses = HealthShareKind.allCases.map(store.shareStatus)
        return statuses.contains(.denied) && !statuses.contains(.authorized)
    }
}

/// De quién es el entrenamiento de Salud de una sesión.
enum HealthWorkoutOwner: Hashable, Sendable {
    /// No hay ninguno (o Salud no está).
    case none
    /// Lo guardó Cénit en el iPhone: el iPhone lo borra.
    case cenit(UUID)
    /// Lo guardó Cénit en el reloj: para Salud es otra fuente; lo borra el reloj.
    case cenitWatch(HealthWorkoutInfo)
    /// De otra app (Entreno de Apple, la de las máquinas): nunca se toca.
    case other

    init(_ info: HealthWorkoutInfo) {
        self = info.isCenit ? .cenit(info.id) : info.isCenitWatch ? .cenitWatch(info) : .other
    }
}

/// Lo que dice la hoja de borrar una sesión y lo que pasa en Salud.
enum HealthRemovalPlan: Hashable, Sendable {
    /// Sin entrenamiento en Salud.
    case nothing
    /// Se borra también de Salud (lo borra el iPhone o, si es del reloj, el reloj).
    case removesFromHealth
    /// Es del reloj y el reloj no está (otro reloj, sin la app): se queda en Salud y se dice.
    case watchWorkoutStays
    /// Es de otra app: se queda en Salud.
    case otherAppStays

    static func plan(_ owner: HealthWorkoutOwner, canAskWatch: Bool) -> HealthRemovalPlan {
        switch owner {
        case .none: .nothing
        case .cenit: .removesFromHealth
        case .cenitWatch: canAskWatch ? .removesFromHealth : .watchWorkoutStays
        case .other: .otherAppStays
        }
    }
}

/// La regla para no duplicar entrenamientos.
///
/// Si en Salud hay un entrenamiento de **otra fuente** (el Apple Watch, otra app) que comparte al menos la mitad del
/// más largo de los dos rangos (así una caminata corta dentro de la sesión no cuenta), se toma como el mismo: no se guarda otro, sus calorías y su esfuerzo estimado van al
/// Fin, y el esfuerzo que elige el usuario se liga a ese. Si llega después de que Cénit guardó el suyo, Cénit quita el
/// suyo al guardar de nuevo. Los de Cénit se reemplazan solos por su `HKMetadataKeySyncIdentifier`.
enum HealthDuplicates {
    static let minimumShare = 0.5

    static func overlap(_ aStart: Date, _ aEnd: Date, _ bStart: Date, _ bEnd: Date) -> TimeInterval {
        max(0, min(aEnd, bEnd).timeIntervalSince(max(aStart, bStart)))
    }

    static func match(for range: HealthWorkoutRange, in workouts: [HealthWorkoutInfo]) -> HealthWorkoutInfo? {
        workouts.filter { !$0.isCenit }
            .map { ($0, share(range, $0)) }
            .filter { $0.1 >= minimumShare }
            .max { $0.1 < $1.1 }?.0
    }

    static func share(_ range: HealthWorkoutRange, _ workout: HealthWorkoutInfo) -> Double {
        let longer = max(range.end.timeIntervalSince(range.start), workout.end.timeIntervalSince(workout.start))
        let shared = overlap(range.start, range.end, workout.start, workout.end)
        // El margen tolera relojes desfasados solo cuando ambos entrenamientos comparten tiempo real.
        guard longer > 0, shared > 0 else { return 0 }
        // El entrenamiento del reloj de Cénit que cabe dentro de la sesión es el de esa sesión (el reloj se unió a la mitad,
        // o cerró antes): es el mismo, aunque sea corto. Así no quedan dos encimados en Salud.
        let shorter = min(range.end.timeIntervalSince(range.start), workout.end.timeIntervalSince(workout.start))
        if workout.isCenitWatch, shared >= shorter * minimumShare, workout.start >= range.start.addingTimeInterval(-containedSlack),
           workout.end <= range.end.addingTimeInterval(containedSlack) {
            return 1
        }
        return shared / longer
    }

    /// Lo que se acepta de margen al ver si el del reloj cabe dentro de la sesión (relojes y redondeos).
    static let containedSlack: TimeInterval = 5 * 60
}

/// Cuentas puras con las muestras de Salud.
enum HealthMath {
    /// MET de las pesas a intensidad moderada (Compendio de actividades físicas): las activas son (MET − 1) × kg × horas.
    static let strengthMET = 3.5
    /// Un hueco más largo entre muestras no cuenta para las zonas.
    static let maxGap: TimeInterval = 60

    static func estimatedKilocalories(activeDuration: TimeInterval, bodyMassKilograms: Double?) -> Double? {
        guard let mass = bodyMassKilograms, mass > 0, activeDuration > 0 else { return nil }
        return ((strengthMET - 1) * mass * activeDuration / 3600).rounded()
    }

    /// El % del tiempo en cada zona (1 a 5). Cada muestra vale hasta la siguiente (como mucho `maxGap`). Debajo de la zona 1
    /// cuenta como zona 1. Nil sin zonas o sin muestras.
    static func zoneFractions(_ samples: [HeartRateSample], zones: HeartRateZones?, end: Date) -> [Double]? {
        guard let zones, !zones.upperBounds.isEmpty, !samples.isEmpty else { return nil }
        let count = zones.upperBounds.count
        var seconds = Array(repeating: 0.0, count: count)
        let sorted = samples.sorted { $0.date < $1.date }
        for (i, sample) in sorted.enumerated() {
            let next = i + 1 < sorted.count ? sorted[i + 1].date : end
            let span = min(maxGap, max(0, next.timeIntervalSince(sample.date)))
            let zone = zones.upperBounds.firstIndex { sample.bpm < $0 } ?? count - 1
            seconds[zone] += span
        }
        let total = seconds.reduce(0, +)
        guard total > 0 else { return nil }
        return seconds.map { ($0 / total * 100).rounded() }
    }

    /// Un pico por serie y el valle del descanso que sigue: lo que dibuja la traza del Fin.
    static func trace(_ samples: [HeartRateSample], setTimes: [Date], start: Date, end: Date) -> [Double] {
        let sorted = samples.sorted { $0.date < $1.date }
        guard let first = sorted.first else { return [] }
        func values(_ from: Date, _ to: Date) -> [Double] { sorted.filter { $0.date >= from && $0.date <= to }.map(\.bpm) }
        var trace: [Double] = [first.bpm]
        for (i, done) in setTimes.enumerated() {
            let next = i + 1 < setTimes.count ? setTimes[i + 1] : end
            if let peak = values(done.addingTimeInterval(-HealthKitHeartRateSource.peakLookback),
                                 done.addingTimeInterval(HealthKitHeartRateSource.peakLookahead)).max() {
                trace.append(peak)
            }
            if let low = values(done.addingTimeInterval(HealthKitHeartRateSource.peakLookahead), next).min() { trace.append(low) }
        }
        return trace.count > 1 ? trace : sorted.map(\.bpm)
    }

    /// Metadatos de Cénit en el `HKWorkout` (las claves no se traducen; los valores son datos).
    static func metadata(for range: HealthWorkoutRange) -> [String: String] {
        var metadata = [CenitHealthMetadata.sets: "\(range.workingSetsDone)/\(range.workingSetsPlanned)",
                        CenitHealthMetadata.volume: String(Int(range.volume.rounded())),
                        CenitHealthMetadata.version: "1"]
        if !range.routineName.isEmpty { metadata[CenitHealthMetadata.routine] = range.routineName }
        return metadata
    }
}

/// Los entrenamientos de otras apps en Salud (la app Entrenamiento del reloj, la del fabricante de las máquinas del
/// gimnasio…). Nada destructivo: solo se reconocen, se anotan en el registro y sirven para precargar "Registrar una sesión".
enum HealthForeignWorkouts {
    /// Cuántos días atrás se busca un entrenamiento de fuerza sin sesión en Cénit.
    static let lookback: TimeInterval = 7 * 86_400
    /// Lo más corto que cuenta (una prueba de 2 minutos no es una sesión).
    static let minimumDuration: TimeInterval = 10 * 60

    /// Los ajenos (no de Cénit) que se cruzan con el rango, aunque sea un poco.
    static func overlapping(_ start: Date, _ end: Date, in workouts: [HealthWorkoutInfo]) -> [HealthWorkoutInfo] {
        workouts.filter { !$0.isCenit && HealthDuplicates.overlap(start, end, $0.start, $0.end) > 0 }
    }

    /// El entrenamiento de fuerza ajeno más reciente que no tiene sesión en Cénit: ni ligada (`linked`, los
    /// `healthWorkoutID`) ni encimada (comparte al menos la mitad, la regla de `HealthDuplicates`, con alguna de `sessions`).
    static func suggestion(_ workouts: [HealthWorkoutInfo], sessions: [DateInterval], linked: Set<UUID>, now: Date) -> HealthWorkoutInfo? {
        workouts
            .filter { !$0.isCenit && $0.isStrength && $0.duration >= minimumDuration && $0.end <= now && $0.start >= now.addingTimeInterval(-lookback) }
            .filter { !linked.contains($0.id) }
            // m8: el del reloj de Cénit que se cruza con una sesión es de esa sesión, no algo por registrar.
            .filter { workout in
                !(workout.isCenitWatch && sessions.contains { HealthDuplicates.overlap($0.start, $0.end, workout.start, workout.end) > 0 })
            }
            .filter { workout in
                !sessions.contains { session in
                    let longer = max(session.duration, workout.duration)
                    return longer > 0 && HealthDuplicates.overlap(session.start, session.end, workout.start, workout.end) / longer >= HealthDuplicates.minimumShare
                }
            }
            .max { $0.start < $1.start }
    }

    /// Al registro "Salud" (Consola: subsistema com.cenit.app), para saber de qué app vienen y qué metadatos traen.
    static func log(_ workout: HealthWorkoutInfo) {
        let metadata = workout.metadata.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
        healthLog.info("""
            Entrenamiento ajeno: \(workout.sourceName, privacy: .public) (\(workout.bundleIdentifier, privacy: .public)) \
            \(workout.start.formatted(.iso8601), privacy: .public) · \(Int(workout.duration / 60)) min · \
            fuerza: \(workout.isStrength) · metadatos: [\(metadata, privacy: .public)]
            """)
    }
}
