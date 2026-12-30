import Foundation
import CenitCore

/// De dónde sale el pulso durante la sesión. En la app, `HealthKitHeartRateSource` (las muestras recientes de Salud, que
/// escribe el Apple Watch); en las demos y las pruebas, `SimulatedHeartRate`. Una sola fábrica decide: `HealthServices`.
protocol HeartRateSource: Sendable {
    /// Pulso en `date`. `restStartedAt` es el inicio del descanso en curso, si lo hay. Nil: sin señal (el descanso por
    /// pulso vuelve al tiempo automático, regla de `RestClock`).
    func heartRate(at date: Date, restStartedAt: Date?) -> Double?
    /// Pico de la última serie (de donde se mide la recuperación).
    func peak(restStartedAt: Date?) -> Double?
    /// Las zonas de pulso de Salud (iOS 27), para el modo "zona de Salud". Nil: no hay (el descanso cae a tiempo).
    var zones: HeartRateZones? { get }
    /// Empieza a escuchar el pulso desde el inicio de la sesión.
    func start(at date: Date)
    /// Deja de escuchar (al terminar o descartar).
    func stop()
}

extension HeartRateSource {
    var zones: HeartRateZones? { nil }
    func start(at date: Date) {}
    func stop() {}

    /// Las lecturas de la bajada del descanso por pulso (`PulseDescent`): el pico en 0 y luego una cada
    /// `PulseReadingGrid.step` segundos, cada una en su momento, hasta `date`. Un momento sin señal no se inventa: falta.
    func timedReadings(from start: Date, to date: Date) -> [(time: TimeInterval, bpm: Double)] {
        let seconds = max(0, date.timeIntervalSince(start))
        let step = PulseReadingGrid.step
        var values: [(time: TimeInterval, bpm: Double)] = peak(restStartedAt: start).map { [(0, $0)] } ?? []
        var i = 1
        while Double(i) * step <= seconds {
            let t = Double(i) * step
            if let v = heartRate(at: start.addingTimeInterval(t), restStartedAt: start) { values.append((t, v)) }
            i += 1
        }
        return values
    }

    /// Lecturas cada 5 s desde el inicio del descanso hasta `date`, para la curva.
    func readings(from start: Date, to date: Date) -> [Double] {
        let seconds = max(0, date.timeIntervalSince(start))
        let count = Int(seconds / 5)
        var values: [Double] = peak(restStartedAt: start).map { [$0] } ?? []
        for i in 1...max(1, count) {
            if let v = heartRate(at: start.addingTimeInterval(min(Double(i) * 5, seconds)), restStartedAt: start) { values.append(v) }
        }
        return values
    }
}

/// Cada cuánto se toma una lectura para la curva del descanso (en un entrenamiento, el reloj manda una cada ~5 s).
enum PulseReadingGrid {
    static let step: TimeInterval = 5
}

/// Pulso simulado: 138 lpm al trabajar; en el descanso baja de 160 hacia 95 (a 1:24 marca 118, como el diseño).
struct SimulatedHeartRate: HeartRateSource {
    static let working = 138.0
    static let peakValue = 160.0
    static let floor = 95.0
    /// Constante de tiempo de la bajada, en segundos.
    static let tau = 81.0

    func heartRate(at date: Date, restStartedAt: Date?) -> Double? {
        guard let start = restStartedAt else { return Self.working }
        return Self.value(after: date.timeIntervalSince(start))
    }

    func peak(restStartedAt: Date?) -> Double? { restStartedAt == nil ? nil : Self.peakValue }

    /// Zonas de ejemplo, como las de Salud en iOS 27: 138 lpm al trabajar cae en la zona 3 (el marco del pulso de la
    /// sesión se ve con tres pastillas llenas).
    var zones: HeartRateZones? { HeartRateZones(upperBounds: [118, 136, 153, 170, .infinity]) }

    /// La curva de bajada, `t` segundos después de terminar la serie.
    static func value(after t: TimeInterval) -> Double {
        (floor + (peakValue - floor) * exp(-max(0, t) / tau)).rounded()
    }
}

// MARK: Salud al terminar

/// El entrenamiento como lo ve Salud: el rango, las pausas y cuándo se terminó cada serie.
struct HealthWorkoutRange: Hashable, Sendable {
    var start: Date
    var end: Date
    /// Tiempo activo, sin pausas.
    var activeDuration: TimeInterval
    /// Las pausas que se conocen (las de antes de relanzar la app se pierden: ver `pausesForSaving`).
    var pauses: [DateInterval] = []
    /// Cuándo se terminó cada serie hecha, en orden (para la traza: un pico por serie).
    var setTimes: [Date] = []
    var routineName: String = ""
    var workingSetsDone: Int = 0
    var workingSetsPlanned: Int = 0
    /// Kilos levantados (peso × reps de las series de trabajo).
    var volume: Double = 0
    /// El peso del perfil (Tú), por si Salud no tiene peso: sirve para estimar las calorías.
    var bodyMassKilograms: Double?

    /// Al leer la sesión ya ligada, el intervalo por sí solo no elige otra actividad.
    var linkedID: UUID?
    /// La identidad del entrenamiento en Salud (`HKMetadataKeySyncIdentifier`): volver a guardarlo lo reemplaza.
    var manualID: UUID?
    var syncIdentifier: String {
        if let manualID { return "cenit.workout.\(manualID.uuidString)" }
        return "cenit.workout.\(Int((start.timeIntervalSince1970 * 1000).rounded()))"
    }

    /// Las pausas para Salud: las que se conocen y, si el tiempo activo dice que hubo más, el resto en una pausa al final
    /// (así la duración de Salud es la de la sesión, sin pausas).
    var pausesForSaving: [DateInterval] {
        let known = pauses.filter { $0.start >= start && $0.end <= end && $0.duration > 0 }
        let paused = max(0, end.timeIntervalSince(start) - activeDuration)
        let missing = paused - known.reduce(0) { $0 + $1.duration }
        guard missing > 1 else { return known }
        return known + [DateInterval(start: end.addingTimeInterval(-missing), end: end)]
    }
}

/// De dónde salieron las calorías del Fin.
enum KilocalorieSource: String, Hashable, Sendable {
    /// Del entrenamiento que registró el Apple Watch en el mismo rango.
    case watchWorkout
    /// De las muestras de calorías activas de otras fuentes (el reloj las escribe todo el día).
    case otherSamples
    /// Estimadas con el peso y la duración (3.5 MET). Solo estas se escriben en Salud.
    case estimate
}

/// Lo que Salud dice del entrenamiento: cifras, zonas, la traza del pulso y si el reloj ya lo registró.
struct HealthReport: Hashable, Sendable {
    /// Nil: Salud no dio nada (sin permiso o sin datos). El Fin dice "–".
    var health: WorkoutHealth?
    /// Fracción del tiempo en cada zona de pulso (zona 1 a 5, en %). Nil: sin zonas de Salud o sin pulso.
    var zones: [Double]?
    /// El pulso de la sesión, un pico y un valle por serie hecha.
    var trace: [Double] = []
    var kilocalorieSource: KilocalorieSource?
    /// El entrenamiento del Apple Watch en el mismo rango, si lo hay (no se guarda otro: ver `HealthDuplicates`).
    var watchWorkoutID: UUID?
    /// El que ya guardó Cénit en ese rango, si lo hay.
    var cenitWorkoutID: UUID?
}

/// Qué pasó al guardar en Salud.
enum HealthSaveOutcome: Hashable, Sendable {
    /// Se guardó un `HKWorkout` nuevo (o se reemplazó el de Cénit con la misma identidad).
    case saved(UUID)
    /// El reloj ya lo había registrado: no se guarda otro; el esfuerzo se liga al del reloj.
    case associated(UUID)
    /// No se guardó (simulado, sin permiso o error). La app sigue igual.
    case notSaved
}

/// Peso y estatura de Salud (para Tú).
struct BodyMeasurements: Hashable, Sendable {
    var bodyMassKilograms: Double?
    var heightCentimeters: Double?
    var birthDate: Date?
}

/// El estado de Apple Salud para Ajustes y Tú.
enum HealthConnection: Hashable, Sendable {
    /// Este equipo no tiene Salud (iPad sin Salud, por ejemplo).
    case unavailable
    /// Nunca se pidió permiso o se negó todo.
    case notConnected
    /// Se dio permiso a una parte (por ejemplo, entrenamientos sí, esfuerzo no).
    case partial
    case connected
}

/// Lo que Salud dice del entrenamiento al terminar y lo que se guarda en Salud. En la app, `HealthKitHealthSource`;
/// en las demos y las pruebas, `SimulatedHealth`.
protocol HealthSource: Sendable {
    /// Lo que se sabe sin esperar. El simulado lo sabe todo; Salud nunca (hay que leer): nil.
    func immediateReport(for range: HealthWorkoutRange) -> HealthReport?
    /// Lee de Salud las calorías, el pulso promedio, el pico, las zonas y la traza de ese rango.
    func report(for range: HealthWorkoutRange) async -> HealthReport
    /// Guarda el entrenamiento de fuerza (si el reloj no lo registró ya) con su esfuerzo. `effort` solo si el usuario lo eligió.
    func save(_ range: HealthWorkoutRange, report: HealthReport?, effort: EffortLevel?) async -> HealthSaveOutcome
    /// Después de guardar (al terminar la sesión): liga el esfuerzo al que ya está, sin guardar otro, y si el del reloj
    /// llegó después, se queda el del reloj. Si antes no se pudo guardar (o no se intentó), guarda.
    func update(after outcome: HealthSaveOutcome?, range: HealthWorkoutRange, report: HealthReport?, effort: EffortLevel?) async -> HealthSaveOutcome
    /// Una sesión pasada cambió de hora (Editar → Hora). Si el entrenamiento de Salud ligado (`id`) es de Cénit, se
    /// reemplaza con el rango nuevo: misma identidad (`HKMetadataKeySyncIdentifier`) y versión nueva. Si es de otra fuente
    /// (el reloj) o no está, no se toca: nil.
    func retime(_ id: UUID, from old: HealthWorkoutRange, to new: HealthWorkoutRange, effort: EffortLevel?) async -> HealthSaveOutcome?
    /// El peso y la estatura más recientes de Salud.
    func bodyMeasurements() async -> BodyMeasurements
    /// Las lecturas de peso corporal del rango, de la más vieja a la más nueva (Peso corporal). Vacío sin permiso o sin datos.
    func bodyMassHistory(from start: Date, to end: Date) async -> [BodyMassReading]
    /// Lo mismo para cualquier medida de Cuerpo (el valor va en `kilograms`: kilos, porcentaje o el índice).
    func bodyHistory(_ metric: BodyMetric, from start: Date, to end: Date) async -> [BodyMassReading]
    /// El estado del permiso (lo que Salud deja saber: el de escritura; el de lectura nunca se dice).
    var connection: HealthConnection { get }
    /// Los entrenamientos de Salud que no guardó Cénit (otra app, el reloj), del rango: sus horas. Esta semana los suma a
    /// tus minutos.
    func otherWorkouts(from start: Date, to end: Date) async -> [DateInterval]
    /// Borra de Salud el entrenamiento `id` si lo guardó Cénit en el iPhone (o, si iOS lo deja, el del reloj de Cénit). El
    /// de otra app nunca se toca. `range` es dónde buscarlo. Devuelve si se borró.
    func removeWorkout(_ id: UUID, range: HealthWorkoutRange) async -> Bool
    /// De quién es el entrenamiento de Salud de una sesión: el ligado (`id`) o, si no tiene, el del reloj de Cénit que
    /// coincide con su rango. Para decirlo en la hoja de borrar y saber quién lo borra.
    func owner(of id: UUID?, range: HealthWorkoutRange) async -> HealthWorkoutOwner
    /// Los entrenamientos de fuerza de otras apps (el reloj, la app de las máquinas del gimnasio) del rango, con su fuente y
    /// sus metadatos (se anotan en el registro "Salud" para depurar).
    func foreignStrengthWorkouts(from start: Date, to end: Date) async -> [HealthWorkoutInfo]
    /// Con el Apple Watch midiendo la sesión, el entrenamiento es el del reloj y Cénit no guarda otro. Si el del reloj ya
    /// está en Salud, se liga (con el esfuerzo) y se quita el de Cénit si había; si todavía no llega, nil.
    func associateWithWatch(_ range: HealthWorkoutRange, effort: EffortLevel?) async -> HealthSaveOutcome?
}

extension HealthSource {
    func otherWorkouts(from start: Date, to end: Date) async -> [DateInterval] { [] }
    func removeWorkout(_ id: UUID, range: HealthWorkoutRange) async -> Bool { false }
    func owner(of id: UUID?, range: HealthWorkoutRange) async -> HealthWorkoutOwner { .none }
    func foreignStrengthWorkouts(from start: Date, to end: Date) async -> [HealthWorkoutInfo] { [] }
    func associateWithWatch(_ range: HealthWorkoutRange, effort: EffortLevel?) async -> HealthSaveOutcome? { nil }

    func bodyHistory(_ metric: BodyMetric, from start: Date, to end: Date) async -> [BodyMassReading] {
        metric == .bodyMass ? await bodyMassHistory(from: start, to: end) : []
    }

    func retime(_ id: UUID, from old: HealthWorkoutRange, to new: HealthWorkoutRange, effort: EffortLevel?) async -> HealthSaveOutcome? {
        nil
    }
}

struct SimulatedHealth: HealthSource {
    func immediateReport(for range: HealthWorkoutRange) -> HealthReport? { simulated(range) }

    func report(for range: HealthWorkoutRange) async -> HealthReport { simulated(range) }

    func save(_ range: HealthWorkoutRange, report: HealthReport?, effort: EffortLevel?) async -> HealthSaveOutcome { .notSaved }

    func update(after outcome: HealthSaveOutcome?, range: HealthWorkoutRange, report: HealthReport?, effort: EffortLevel?) async -> HealthSaveOutcome {
        outcome ?? .notSaved
    }

    func bodyMeasurements() async -> BodyMeasurements { BodyMeasurements() }

    /// El peso del diseño (de 79.6 a 78.4 kg en 3 meses), terminando en `end`. `-cenitScreen peso-vacio` lo apaga para ver
    /// el estado sin datos.
    func bodyMassHistory(from start: Date, to end: Date) async -> [BodyMassReading] {
        #if DEBUG
        // `-cenitSaludTarda 2` (pruebas): Salud tarda esos segundos en cada lectura.
        let wait = LaunchFlags.double("cenitSaludTarda")
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        #endif
        guard Self.simulatesBodyMass else { return [] }
        return Self.bodyMassSample(endingAt: end).filter { $0.date >= start && $0.date <= end }
    }

    /// La composición del diseño a la par del peso: grasa de 19.8 a 18.4 %, la masa magra que resulta y el IMC con 1.78 m.
    func bodyHistory(_ metric: BodyMetric, from start: Date, to end: Date) async -> [BodyMassReading] {
        let mass = await bodyMassHistory(from: start, to: end)
        guard metric != .bodyMass else { return mass }
        let count = max(1, mass.count - 1)
        return mass.enumerated().map { index, reading in
            let fat = 19.8 - 1.4 * Double(index) / Double(count)
            let value: Double = switch metric {
            case .bodyMass: reading.kilograms
            case .bodyFat: fat
            case .leanMass: (reading.kilograms * (1 - fat / 100) * 10).rounded() / 10
            case .bmi: (reading.kilograms / (1.78 * 1.78) * 10).rounded() / 10
            }
            return BodyMassReading(date: reading.date, kilograms: value)
        }
    }

    /// Si lo simulado trae lecturas de peso.
    nonisolated(unsafe) static var simulatesBodyMass = true

    /// Las 14 lecturas del diseño: hoy, hace 3 días, hace 9 y luego una cada 6 días hacia atrás (desde agosto). Pocas
    /// lecturas espaciadas (`-cenitPesoEscaso`).
    nonisolated(unsafe) static var sparseBodyMass = false
    /// Una sola lectura, de hace 20 días (`-cenitPesoUno`).
    nonisolated(unsafe) static var singleBodyMass = false

    static func bodyMassSample(endingAt end: Date, calendar: Calendar = WeekPlan.calendar) -> [BodyMassReading] {
        if singleBodyMass {
            return calendar.date(byAdding: .day, value: -20, to: end).map { [BodyMassReading(date: $0, kilograms: 79.3)] } ?? []
        }
        if sparseBodyMass {
            return zip([80.4, 79.6, 78.9, 79.3], [320, 240, 95, 40]).compactMap { value, days in
                calendar.date(byAdding: .day, value: -days, to: end).map { BodyMassReading(date: $0, kilograms: value) }
            }
            .sorted { $0.date < $1.date }
        }
        let values = [79.6, 79.4, 79.7, 79.3, 79.1, 79.2, 78.9, 79.0, 78.8, 78.7, 78.9, 78.6, 78.5, 78.4]
        let daysBack = [0, 3, 9] + (1...11).map { 9 + 6 * $0 }
        return zip(values.reversed(), daysBack).compactMap { value, days in
            calendar.date(byAdding: .day, value: -days, to: end).map { BodyMassReading(date: $0, kilograms: value) }
        }
        .sorted { $0.date < $1.date }
    }

    var connection: HealthConnection { .notConnected }

    private func simulated(_ range: HealthWorkoutRange) -> HealthReport {
        HealthReport(health: workoutHealth(range), zones: [8, 22, 38, 24, 8], trace: trace(range), kilocalorieSource: .estimate)
    }

    private func workoutHealth(_ range: HealthWorkoutRange) -> WorkoutHealth {
        let minutes = range.activeDuration / 60
        let fraction = range.workingSetsPlanned == 0 ? 0 : Double(range.workingSetsDone) / Double(range.workingSetsPlanned)
        return WorkoutHealth(activeKilocalories: (minutes * 7.36).rounded(), averageHeartRate: (112 + 12 * fraction).rounded(),
                             peakHeartRate: 162, estimatedEffortScore: 7)
    }

    private func trace(_ range: HealthWorkoutRange) -> [Double] {
        let sets = max(range.workingSetsDone, 2)
        var values: [Double] = [100]
        for i in 0..<sets {
            let wobble = Double((i * 7) % 5) * 3
            values.append(150 + wobble - Double(i % 4) * 2)
            values.append(108 + Double((i * 3) % 4) * 4)
        }
        return values
    }
}

extension WorkoutSession {
    /// El rango para Salud de esta sesión (hasta `end`, o hasta su fin).
    func healthRange(end: Date? = nil, pauses: [DateInterval]? = nil, bodyMassKilograms: Double? = nil) -> HealthWorkoutRange {
        let finish = endedAt ?? end ?? startedAt
        let summary = summary(now: finish)
        return HealthWorkoutRange(start: startedAt, end: finish, activeDuration: activeDuration(at: finish),
                                  pauses: pauses ?? pauseIntervals ?? [],
                                  setTimes: logs.filter(\.kind.isWorking).map(\.completedAt).sorted(),
                                  routineName: routineName, workingSetsDone: summary.workingSetsDone,
                                  workingSetsPlanned: summary.workingSetsPlanned, volume: summary.volume,
                                  bodyMassKilograms: bodyMassKilograms)
    }
}
