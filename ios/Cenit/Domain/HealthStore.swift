import Foundation
import HealthKit
import CenitCore

/// Una lectura de pulso de Salud.
struct HeartRateSample: Hashable, Sendable {
    var date: Date
    var bpm: Double
}

/// Una lectura de peso corporal de Salud (Peso corporal en Progreso), o una que anotaste en Cénit (`isOwn`).
struct BodyMassReading: Hashable, Sendable {
    var date: Date
    var kilograms: Double
    /// La anotaste tú en Cénit (`BodyWeightEntry`): se puede corregir o quitar.
    var isOwn = false
    /// Es una muestra de Salud que escribió Cénit (tu peso anotado también va a Salud). El día que tienes tu anotación es la
    /// misma lectura: no cuenta dos veces (`BodyWeightLog.merged`).
    var fromCenit = false
}

/// Lo que Cuerpo lee de Apple Salud: el peso y la composición corporal.
enum BodyMetric: CaseIterable, Hashable, Sendable {
    case bodyMass, bodyFat, leanMass, bmi

    var identifier: HKQuantityTypeIdentifier {
        switch self {
        case .bodyMass: .bodyMass
        case .bodyFat: .bodyFatPercentage
        case .leanMass: .leanBodyMass
        case .bmi: .bodyMassIndex
        }
    }

    /// Kilos, porcentaje (0 a 100) o el índice tal cual.
    var unit: HKUnit {
        switch self {
        case .bodyMass, .leanMass: .gramUnit(with: .kilo)
        case .bodyFat: .percent()
        case .bmi: .count()
        }
    }

    /// Salud da el porcentaje de 0 a 1; Cénit lo muestra de 0 a 100.
    var scale: Double { self == .bodyFat ? 100 : 1 }
}

/// Un entrenamiento que ya está en Salud.
struct HealthWorkoutInfo: Hashable, Sendable {
    var id: UUID
    var start: Date
    var end: Date
    /// Lo guardó Cénit (fuente = esta app).
    var isCenit: Bool
    /// Sus calorías activas, si las tiene.
    var activeKilocalories: Double?
    /// Su identidad (`HKMetadataKeySyncIdentifier`), si la tiene: guardar otro con la misma lo reemplaza.
    var syncIdentifier: String? = nil
    /// De qué app viene (para reconocer entrenamientos ajenos y depurarlos en el registro).
    var sourceName: String = ""
    var bundleIdentifier: String = ""
    /// Es de fuerza (`traditionalStrengthTraining` o `functionalStrengthTraining`).
    var isStrength: Bool = true
    /// Sus metadatos, como texto (solo para el registro).
    var metadata: [String: String] = [:]

    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }

    /// Lo guardó la app de Cénit en el Apple Watch (m8): es de Cénit, no ajeno.
    var isCenitWatch: Bool { bundleIdentifier == Self.cenitWatchBundle }
    static let cenitWatchBundle = "com.cenit.app.watchkitapp"
}

/// Tu peso anotado, como muestra de Salud. Uno por día: la identidad (`HKMetadataKeySyncIdentifier`) es el día, así
/// corregirlo reemplaza la muestra y quitarlo la borra.
struct HealthBodyMassDraft: Hashable, Sendable {
    var date: Date
    var kilograms: Double
    var syncIdentifier: String
}

/// Lo que se guarda en Salud al terminar.
struct HealthWorkoutDraft: Hashable, Sendable {
    var start: Date
    var end: Date
    var pauses: [DateInterval]
    /// Solo calorías estimadas por Cénit; las del reloj ya están en Salud y no se repiten.
    var activeKilocalories: Double?
    var syncIdentifier: String
    /// Metadatos de Cénit (claves `Cenit…`).
    var metadata: [String: String]
}

/// Los permisos de escritura que importan (Salud sí dice estos; los de lectura nunca).
enum HealthShareKind: CaseIterable, Sendable {
    case workouts, activeEnergy, effort
    /// Tu peso anotado en Cénit también va a Salud.
    case bodyMass
}

enum HealthShareStatus: Hashable, Sendable {
    case notDetermined, denied, authorized
}

/// Lo que Cénit le pide a `HKHealthStore`, con tipos propios para que las pruebas usen un almacén falso.
protocol HealthStoring: Sendable {
    var isAvailable: Bool { get }
    func shareStatus(_ kind: HealthShareKind) -> HealthShareStatus
    /// Las muestras de pulso desde `date`, y luego cada una nueva que llegue (`HKAnchoredObjectQuery`).
    func heartRateUpdates(since date: Date) -> AsyncStream<[HeartRateSample]>
    func heartRates(from start: Date, to end: Date) async -> [HeartRateSample]
    /// Calorías activas de otras fuentes (no de Cénit) en el rango. Nil: no hay muestras.
    func activeEnergyFromOtherSources(from start: Date, to end: Date) async -> Double?
    /// Entrenamientos que se cruzan con el rango, de cualquier fuente.
    func workouts(from start: Date, to end: Date) async -> [HealthWorkoutInfo]
    /// Lo mismo, pero dice si Salud no se pudo leer en lugar de contestar que no hay nada (`HealthRecovery`).
    func readWorkouts(from start: Date, to end: Date) async throws -> [HealthWorkoutInfo]
    /// El esfuerzo que estimó el reloj (`estimatedWorkoutEffortScore`) en ese rango.
    func estimatedEffort(from start: Date, to end: Date) async -> Int?
    func saveWorkout(_ draft: HealthWorkoutDraft) async throws -> UUID
    func deleteWorkout(_ id: UUID) async throws
    /// Guarda el esfuerzo (`workoutEffortScore`, 1 a 10) ligado al entrenamiento.
    func relateEffort(_ score: Int, toWorkout id: UUID) async throws
    func latestBodyMass() async -> Double?
    /// Guarda tu peso anotado. Con la misma identidad, reemplaza al anterior.
    func saveBodyMass(_ draft: HealthBodyMassDraft) async throws
    /// Borra la muestra de peso que Cénit guardó con esa identidad (solo se pueden borrar las propias).
    func deleteBodyMass(syncIdentifier: String) async throws
    /// Las lecturas de peso corporal del rango, de la más vieja a la más nueva. Sin permiso de lectura, Salud no dice nada:
    /// vacío.
    func bodyMassReadings(from start: Date, to end: Date) async -> [BodyMassReading]
    func latestHeight() async -> Double?
    /// Tu fecha de nacimiento en Salud. Nil sin permiso o sin dato.
    func dateOfBirth() -> Date?
    /// Las lecturas de una medida del cuerpo (Cuerpo), de la más vieja a la más nueva, en kilos, porcentaje (0 a 100) o
    /// el índice. Sin permiso o sin datos: vacío.
    func bodyReadings(_ metric: BodyMetric, from start: Date, to end: Date) async -> [BodyMassReading]
    /// Las zonas de pulso de Salud. Solo iOS 27 (`preferredWorkoutZoneConfiguration`); antes, nil.
    func heartRateZones() async -> HeartRateZones?
}

extension HealthStoring {
    func dateOfBirth() -> Date? { nil }
    func bodyReadings(_ metric: BodyMetric, from start: Date, to end: Date) async -> [BodyMassReading] {
        metric == .bodyMass ? await bodyMassReadings(from: start, to: end) : []
    }
}

enum HealthError: Error {
    case notFound
    case notSaved
    /// Salud no está disponible o falta el permiso.
    case notReadable
    /// Salud contesta, pero solo se ve lo de Cénit: casi siempre es que falta el permiso de leer, y Salud no lo dice.
    case onlyOwnVisible
}

/// Las claves de metadatos de Cénit en el `HKWorkout`.
enum CenitHealthMetadata {
    static let routine = "CenitRutina"
    static let sets = "CenitSeries"
    static let volume = "CenitVolumenKg"
    static let version = "CenitVersion"
    /// Lo agregó después `HealthRecovery`: sirve para poder quitar esos y ningún otro.
    static let recovered = "CenitRecuperado"
}

/// `HKHealthStore` de verdad.
final class SystemHealthStore: HealthStoring, @unchecked Sendable {
    let store = HKHealthStore()

    private static let heartRateType = HKQuantityType(.heartRate)
    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func shareStatus(_ kind: HealthShareKind) -> HealthShareStatus {
        let type: HKObjectType = switch kind {
        case .workouts: HKObjectType.workoutType()
        case .activeEnergy: HKQuantityType(.activeEnergyBurned)
        case .effort: HKQuantityType(.workoutEffortScore)
        case .bodyMass: HKQuantityType(.bodyMass)
        }
        switch store.authorizationStatus(for: type) {
        case .sharingAuthorized: return .authorized
        case .sharingDenied: return .denied
        default: return .notDetermined
        }
    }

    func heartRateUpdates(since date: Date) -> AsyncStream<[HeartRateSample]> {
        let predicate = HKQuery.predicateForSamples(withStart: date, end: nil)
        let descriptor = HKAnchoredObjectQueryDescriptor(predicates: [.quantitySample(type: Self.heartRateType, predicate: predicate)],
                                                         anchor: nil)
        let store = store
        return AsyncStream { continuation in
            let task = Task {
                do {
                    for try await update in descriptor.results(for: store) {
                        let samples = update.addedSamples.map(Self.sample)
                        if !samples.isEmpty { continuation.yield(samples) }
                    }
                } catch {}
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func heartRates(from start: Date, to end: Date) async -> [HeartRateSample] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: Self.heartRateType, predicate: predicate)],
                                                 sortDescriptors: [SortDescriptor(\.startDate)])
        return ((try? await descriptor.result(for: store)) ?? []).map(Self.sample)
    }

    func activeEnergyFromOtherSources(from start: Date, to end: Date) async -> Double? {
        let notMine = NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(from: HKSource.default()))
        let range = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [range, notMine])
        let descriptor = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(.activeEnergyBurned), predicate: predicate),
                                                     options: .cumulativeSum)
        guard let sum = try? await descriptor.result(for: store)?.sumQuantity() else { return nil }
        return sum.doubleValue(for: .kilocalorie())
    }

    func workouts(from start: Date, to end: Date) async -> [HealthWorkoutInfo] {
        (try? await readWorkouts(from: start, to: end)) ?? []
    }

    func readWorkouts(from start: Date, to end: Date) async throws -> [HealthWorkoutInfo] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(predicate)], sortDescriptors: [SortDescriptor(\.startDate)])
        let mine = HKSource.default().bundleIdentifier
        return try await descriptor.result(for: store).map { workout in
            let kcal = workout.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
            let source = workout.sourceRevision.source
            return HealthWorkoutInfo(id: workout.uuid, start: workout.startDate, end: workout.endDate,
                                     isCenit: source.bundleIdentifier == mine, activeKilocalories: kcal,
                                     syncIdentifier: workout.metadata?[HKMetadataKeySyncIdentifier] as? String,
                                     sourceName: source.name, bundleIdentifier: source.bundleIdentifier,
                                     isStrength: [.traditionalStrengthTraining, .functionalStrengthTraining].contains(workout.workoutActivityType),
                                     metadata: (workout.metadata ?? [:]).mapValues { "\($0)" })
        }
    }

    func estimatedEffort(from start: Date, to end: Date) async -> Int? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.estimatedWorkoutEffortScore), predicate: predicate)],
                                                 sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 1)
        guard let sample = try? await descriptor.result(for: store).first else { return nil }
        return Int(sample.quantity.doubleValue(for: .appleEffortScore()).rounded())
    }

    func saveWorkout(_ draft: HealthWorkoutDraft) async throws -> UUID {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        try await builder.beginCollection(at: draft.start)
        if let kcal = draft.activeKilocalories, kcal > 0 {
            let energy = HKQuantitySample(type: HKQuantityType(.activeEnergyBurned), quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal),
                                          start: draft.start, end: draft.end)
            try await builder.addSamples([energy])
        }
        let events = draft.pauses.flatMap { pause in
            [HKWorkoutEvent(type: .pause, dateInterval: DateInterval(start: pause.start, duration: 0), metadata: nil),
             HKWorkoutEvent(type: .resume, dateInterval: DateInterval(start: pause.end, duration: 0), metadata: nil)]
        }
        if !events.isEmpty { try await builder.addWorkoutEvents(events) }
        var metadata: [String: Any] = draft.metadata
        metadata[HKMetadataKeyIndoorWorkout] = true
        metadata[HKMetadataKeyWorkoutBrandName] = "Curlift"
        metadata[HKMetadataKeySyncIdentifier] = draft.syncIdentifier
        metadata[HKMetadataKeySyncVersion] = Int(Date.now.timeIntervalSince1970)
        try await builder.addMetadata(metadata)
        try await builder.endCollection(at: draft.end)
        guard let workout = try await builder.finishWorkout() else { throw HealthError.notSaved }
        return workout.uuid
    }

    func deleteWorkout(_ id: UUID) async throws {
        try await store.delete(try await workout(id))
    }

    func relateEffort(_ score: Int, toWorkout id: UUID) async throws {
        let workout = try await workout(id)
        let sample = HKQuantitySample(type: HKQuantityType(.workoutEffortScore),
                                      quantity: HKQuantity(unit: .appleEffortScore(), doubleValue: Double(min(10, max(1, score)))),
                                      start: workout.startDate, end: workout.endDate)
        try await store.relateWorkoutEffortSample(sample, with: workout, activity: nil)
    }

    func latestBodyMass() async -> Double? { await latest(.bodyMass, unit: .gramUnit(with: .kilo)) }

    func saveBodyMass(_ draft: HealthBodyMassDraft) async throws {
        let metadata: [String: Any] = [HKMetadataKeySyncIdentifier: draft.syncIdentifier,
                                       HKMetadataKeySyncVersion: Int(Date.now.timeIntervalSince1970 * 1000),
                                       HKMetadataKeyWasUserEntered: true]
        let sample = HKQuantitySample(type: HKQuantityType(.bodyMass), quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: draft.kilograms),
                                      start: draft.date, end: draft.date, metadata: metadata)
        try await store.save(sample)
    }

    func deleteBodyMass(syncIdentifier: String) async throws {
        // `deleteObjects` solo borra lo que guardó esta app: las lecturas de la báscula o de otra app no se tocan.
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [syncIdentifier])
        _ = try await store.deleteObjects(of: HKQuantityType(.bodyMass), predicate: predicate)
    }

    func bodyMassReadings(from start: Date, to end: Date) async -> [BodyMassReading] {
        await bodyReadings(.bodyMass, from: start, to: end)
    }

    func bodyReadings(_ metric: BodyMetric, from start: Date, to end: Date) async -> [BodyMassReading] {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(metric.identifier), predicate: predicate)],
                                                 sortDescriptors: [SortDescriptor(\.startDate)])
        let mine = HKSource.default().bundleIdentifier
        return ((try? await descriptor.result(for: store)) ?? []).map {
            BodyMassReading(date: $0.startDate, kilograms: $0.quantity.doubleValue(for: metric.unit) * metric.scale,
                            fromCenit: $0.sourceRevision.source.bundleIdentifier == mine)
        }
    }

    func latestHeight() async -> Double? { await latest(.height, unit: .meterUnit(with: .centi)) }

    func dateOfBirth() -> Date? {
        guard let components = try? store.dateOfBirthComponents() else { return nil }
        return Calendar(identifier: .gregorian).date(from: components)
    }

    func heartRateZones() async -> HeartRateZones? {
        guard #available(iOS 27, *) else { return nil }
        guard let configuration = try? await store.preferredWorkoutZoneConfiguration(for: Self.heartRateType) else { return nil }
        return HeartRateZones(healthKit: configuration.zones.sorted { $0.index < $1.index }
            .map { ($0.minimum?.doubleValue(for: Self.bpm), $0.maximum?.doubleValue(for: Self.bpm)) })
    }

    // MARK: Privado

    private static func sample(_ sample: HKQuantitySample) -> HeartRateSample {
        HeartRateSample(date: sample.startDate, bpm: sample.quantity.doubleValue(for: bpm))
    }

    private func latest(_ id: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        let descriptor = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(id))],
                                                 sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        return try? await descriptor.result(for: store).first?.quantity.doubleValue(for: unit)
    }

    private func workout(_ id: UUID) async throws -> HKWorkout {
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForObject(with: id))], sortDescriptors: [], limit: 1)
        guard let workout = try await descriptor.result(for: store).first else { throw HealthError.notFound }
        return workout
    }
}

extension HeartRateZones {
    /// Desde las zonas de Salud: cada zona con su mínimo y su máximo en lpm (la última, sin máximo). Lo de debajo de la
    /// zona 1 cuenta como zona 1.
    init?(healthKit zones: [(minimum: Double?, maximum: Double?)]) {
        guard !zones.isEmpty else { return nil }
        let bounds = zones.enumerated().map { index, zone in
            zone.maximum ?? (index == zones.count - 1 ? .infinity : zones[index + 1].minimum ?? .infinity)
        }
        self.init(upperBounds: bounds)
    }
}
