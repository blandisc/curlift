import Foundation

// "Tus marcas" de un ejercicio y su evolución, calculadas del historial guardado. Dominio puro: la app arma las sesiones
// desde SwiftData.

/// Lo que se hizo de un ejercicio en una sesión: sus series de trabajo, en orden.
public struct ExerciseSessionLog: Hashable, Sendable {
    public var date: Date
    public var sets: [EffortSet]
    /// Los segundos no son repeticiones. Cuentan para la actividad, nunca para el 1RM ni el volumen.
    public struct TimedSet: Hashable, Sendable {
        public let seconds: Int
        public let weight: Double

        public init(seconds: Int, weight: Double) {
            self.seconds = seconds
            self.weight = weight
        }
    }

    public var timedSets: [TimedSet]
    public var longest: TimedSet? { timedSets.max { $0.seconds < $1.seconds } }
    /// Series de trabajo que faltan hoy (la sesión sigue abierta). Solo para dibujar los aros del historial.
    public var pending: Int

    /// Los kilos ya contados con `SetLog.volume` (tramos, dos mancuernas, un solo lado). Nil: se suman de `sets`.
    public var loaded: Double?

    public init(date: Date, sets: [EffortSet], timedSets: [TimedSet] = [], pending: Int = 0, loaded: Double? = nil) {
        self.loaded = loaded
        self.date = date
        self.sets = sets
        self.timedSets = timedSets
        self.pending = pending
    }

    /// Series que cuentan para marcas: peso y reps mayores que cero.
    public var valid: [EffortSet] { sets.filter { $0.weight > 0 && $0.reps > 0 } }

    /// La mejor serie de la sesión: la más pesada y, en empate, la de más reps.
    public var top: EffortSet? { sets.filter { $0.reps > 0 }.max { ($0.weight, $0.reps) < ($1.weight, $1.reps) } }

    /// Kilos levantados (peso × reps) en las series de trabajo.
    public var volume: Double { loaded ?? sets.reduce(0) { $0 + max(0, $1.weight) * Double($1.reps) } }

    /// La banda de e1RM de la sesión (`OneRepMax.estimate(sets:)`).
    public func oneRepMax(method: OneRepMaxMethod = .weightedAverage) -> OneRepMaxBand? {
        OneRepMax.estimate(sets: valid, method: method)
    }
}

/// Una marca y cuándo se hizo.
public struct DatedMark<Value: Hashable & Sendable>: Hashable, Sendable {
    public var value: Value
    public var date: Date

    public init(_ value: Value, date: Date) {
        self.value = value
        self.date = date
    }
}

/// Tus marcas: el e1RM (banda suavizada entre sesiones), el peso máximo, más repeticiones y mejor volumen.
public struct ExerciseMarks: Hashable, Sendable {
    /// e1RM suavizado entre sesiones (inventario §3.1). Nil sin series con peso.
    public var oneRepMax: OneRepMaxBand?
    /// La serie más pesada (en empate, la de más reps; en empate, la primera vez que se hizo).
    public var heaviest: DatedMark<SetPerformance>?
    /// La serie con más reps (en empate, la más pesada).
    public var mostReps: DatedMark<SetPerformance>?
    /// La sesión con más kilos levantados.
    public var bestVolume: DatedMark<Double>?
    /// Sesiones con al menos una serie.
    public var sessions: Int
    /// La última vez que se hizo.
    public var lastDate: Date?
    /// La serie más pesada antes de la última sesión (para saber si la última rompió el récord).
    public var heaviestBeforeLast: SetPerformance?

    public var isEmpty: Bool { sessions == 0 }

    /// El peso máximo se hizo en la última sesión ("Récord hoy" si es hoy; halo en la biblioteca).
    public var heaviestIsLatest: Bool {
        guard let heaviest, let lastDate else { return false }
        return heaviest.date == lastDate
    }

    /// La última sesión rompió el récord de peso: hubo una antes y la superó (halo y fecha en color en la biblioteca).
    public var lastSessionSetRecord: Bool {
        guard heaviestIsLatest, let heaviest, let before = heaviestBeforeLast else { return false }
        return (heaviest.value.weight, heaviest.value.reps) > (before.weight, before.reps)
    }
}

public enum ExerciseProgress {
    /// Cuánto pesa la sesión nueva al suavizar el e1RM: la mitad (y la otra mitad, lo que venía).
    public static let smoothing = 0.5

    /// Las marcas de un ejercicio desde sus sesiones (en cualquier orden).
    public static func marks(_ sessions: [ExerciseSessionLog], method: OneRepMaxMethod = .weightedAverage) -> ExerciseMarks {
        let ordered = sessions.filter { !$0.sets.isEmpty || !$0.timedSets.isEmpty }.sorted { $0.date < $1.date }
        var heaviest: DatedMark<SetPerformance>?
        var mostReps: DatedMark<SetPerformance>?
        var bestVolume: DatedMark<Double>?
        var beforeLast: SetPerformance?
        for (index, session) in ordered.enumerated() {
            if index == ordered.count - 1 { beforeLast = heaviest?.value }
            for set in session.sets where set.reps > 0 {
                let performance = SetPerformance(weight: set.weight, reps: set.reps)
                if heaviest.map({ (set.weight, set.reps) > ($0.value.weight, $0.value.reps) }) ?? true {
                    heaviest = DatedMark(performance, date: session.date)
                }
                if mostReps.map({ (set.reps, set.weight) > ($0.value.reps, $0.value.weight) }) ?? true {
                    mostReps = DatedMark(performance, date: session.date)
                }
            }
            let volume = session.volume
            if volume > 0, bestVolume.map({ volume > $0.value }) ?? true { bestVolume = DatedMark(volume, date: session.date) }
        }
        return ExerciseMarks(oneRepMax: smoothedOneRepMax(ordered, method: method), heaviest: heaviest, mostReps: mostReps,
                             bestVolume: bestVolume, sessions: ordered.count, lastDate: ordered.last?.date,
                             heaviestBeforeLast: beforeLast)
    }

    /// e1RM con suavizado exponencial entre sesiones: cada sesión pesa `smoothing` y lo anterior el resto.
    /// Una sesión floja no lo tumba y una muy buena no lo dispara, pero nunca queda debajo de lo que esa sesión ya levantó.
    public static func smoothedOneRepMax(_ sessions: [ExerciseSessionLog], method: OneRepMaxMethod = .weightedAverage) -> OneRepMaxBand? {
        var band: OneRepMaxBand?
        for session in sessions.sorted(by: { $0.date < $1.date }) {
            guard let next = session.oneRepMax(method: method) else { continue }
            guard let previous = band else { band = next; continue }
            let a = smoothing
            let lifted = session.valid.map(\.weight).max() ?? 0
            band = OneRepMaxBand(low: max(lifted, previous.low * (1 - a) + next.low * a),
                                 central: max(lifted, previous.central * (1 - a) + next.central * a),
                                 high: max(lifted, previous.high * (1 - a) + next.high * a))
        }
        return band
    }

    /// La evolución en un periodo: el peso de la mejor serie de cada sesión, cuánto cambió y entre qué valores
    /// anduvo el e1RM de cada sesión.
    public struct Evolution: Hashable, Sendable {
        public var points: [DatedMark<Double>]
        /// Último menos primero (0 con una sola sesión).
        public var change: Double
        /// El e1RM central más bajo y más alto de las sesiones del periodo.
        public var oneRepMaxRange: ClosedRange<Double>?

        public var isEmpty: Bool { points.isEmpty }
    }

    /// `since`: desde cuándo (nil, todo). `limit`: como mucho estas sesiones, las más recientes.
    public static func evolution(_ sessions: [ExerciseSessionLog], since: Date?, limit: Int = 16,
                                 method: OneRepMaxMethod = .weightedAverage) -> Evolution {
        let inRange = sessions.sorted { $0.date < $1.date }.filter { session in
            !session.sets.isEmpty && (since.map { session.date >= $0 } ?? true)
        }
        let recent = Array(inRange.suffix(limit))
        let points = recent.compactMap { session in session.top.map { DatedMark($0.weight, date: session.date) } }
        let change = (points.last?.value ?? 0) - (points.first?.value ?? 0)
        let centrals = recent.compactMap { $0.oneRepMax(method: method)?.central }
        let range = centrals.min().flatMap { low in centrals.max().map { low...$0 } }
        return Evolution(points: points, change: change, oneRepMaxRange: range)
    }
}
