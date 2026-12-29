import Foundation

/// Los cuatro récords por ejercicio. El orden de los casos es la prioridad al mostrar uno solo.
public enum RecordKind: String, Codable, CaseIterable, Sendable {
    /// Mejor peso: más kilos que nunca (con cualquier número de reps).
    case heaviestWeight
    /// Mejor e1RM (valor central del promedio ponderado, sin RPE, para que sea determinista).
    case bestOneRepMax
    /// Más reps que nunca a este peso o a uno mayor.
    case mostRepsAtWeight
    /// Mejor volumen de una serie: peso × reps.
    case bestSetVolume
}

/// Un récord roto, con su "antes" (por ejemplo, antes 97.5 × 6, ahora 100 × 6).
public struct RecordBreak: Codable, Hashable, Sendable {
    public var exerciseID: String
    public var kind: RecordKind
    public var performance: SetPerformance
    /// Kilos, e1RM, reps o volumen, según `kind`.
    public var value: Double
    /// La serie que tenía el récord.
    public var previous: SetPerformance
    public var previousValue: Double

    public init(exerciseID: String, kind: RecordKind, performance: SetPerformance, value: Double,
                previous: SetPerformance, previousValue: Double) {
        self.exerciseID = exerciseID
        self.kind = kind
        self.performance = performance
        self.value = value
        self.previous = previous
        self.previousValue = previousValue
    }
}

/// Historial de series de trabajo por ejercicio, para detectar récords en vivo. Reglas: hay que superar estrictamente (un
/// empate no es récord); sin historial no hay nada que superar; cuentan las series con reps > 0. El peso va con su signo
/// (−25 es la máquina que te ayuda, 0 es tu peso, +10 es lastre), así que pasar de −25 a −15 es más peso y es récord, y más
/// reps con tu peso también. El 1RM estimado y el volumen solo existen con peso de verdad (> 0).
public struct RecordBook: Codable, Hashable, Sendable {
    /// Series previas por id de ejercicio del catálogo.
    public private(set) var sets: [String: [SetPerformance]]
    /// La serie que tiene hoy cada récord que es "el mayor de todos" (peso, 1RM estimado, volumen), por ejercicio. Sale de
    /// `sets` y se lleva al día al registrar: así revisar una serie no recorre toda la historia (con años de historial,
    /// el 1RM estimado de cada comparación costaba segundos). Reps a un peso sí recorre, porque depende del peso.
    private var tops: [String: [RecordKind: SetPerformance]] = [:]
    /// Reps a un peso: la mejor serie de cada peso, por ejercicio (buscar la marca de reps recorría toda la historia en cada
    /// serie y armar los récords de dos años tardaba cientos de milisegundos). Solo las que nadie supera: si otra tuvo más
    /// peso y las mismas reps o más, esa manda siempre. Así no crece con los años.
    private var bestAtWeight: [String: [Double: SetPerformance]] = [:]

    private enum CodingKeys: String, CodingKey { case sets }

    public init(history: [String: [SetPerformance]] = [:]) {
        self.sets = history.mapValues { $0.filter(Self.isValid) }
        tops = Self.tops(of: sets)
        bestAtWeight = Self.bestAtWeight(of: sets)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sets = try container.decode([String: [SetPerformance]].self, forKey: .sets)
        tops = Self.tops(of: sets)
        bestAtWeight = Self.bestAtWeight(of: sets)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sets, forKey: .sets)
    }

    public static func == (a: RecordBook, b: RecordBook) -> Bool { a.sets == b.sets }
    public func hash(into hasher: inout Hasher) { hasher.combine(sets) }

    /// Los récords que se guardan al día: todos menos reps a un peso.
    private static let toppedKinds = RecordKind.allCases.filter { $0 != .mostRepsAtWeight }

    private static func tops(of sets: [String: [SetPerformance]]) -> [String: [RecordKind: SetPerformance]] {
        sets.mapValues { history in
            Dictionary(uniqueKeysWithValues: toppedKinds.compactMap { kind in
                history.filter { value(kind, $0) != nil }.max { rank(kind, $0, $1) }.map { (kind, $0) }
            })
        }
    }

    private static func bestAtWeight(of sets: [String: [SetPerformance]]) -> [String: [Double: SetPerformance]] {
        sets.mapValues { history in
            var best: [Double: SetPerformance] = [:]
            for set in history { keep(set, in: &best) }
            return best
        }
    }

    /// Guarda `set` si ninguna con su peso o más tiene las mismas reps o más, y quita las que ella supera.
    private static func keep(_ set: SetPerformance, in best: inout [Double: SetPerformance]) {
        guard !best.contains(where: { $0.key >= set.weight && $0.value.reps >= set.reps }) else { return }
        for weight in best.filter({ $0.key <= set.weight && $0.value.reps <= set.reps }).keys { best[weight] = nil }
        best[set.weight] = set
    }

    /// Récords que rompería `candidate`, sin registrarla.
    public func records(for candidate: SetPerformance, exerciseID: String) -> [RecordBreak] {
        guard Self.isValid(candidate) else { return [] }
        let history = sets[exerciseID] ?? []
        guard !history.isEmpty else { return [] }
        let top = tops[exerciseID] ?? [:]
        return RecordKind.allCases.compactMap { kind in
            guard let value = Self.value(kind, candidate),
                  let holder = kind == .mostRepsAtWeight
                    ? Self.holder(kind, in: bestAtWeight[exerciseID] ?? [:], for: candidate) : top[kind],
                  let previous = Self.value(kind, holder),
                  value > previous + 1e-9 else { return nil }
            return RecordBreak(exerciseID: exerciseID, kind: kind, performance: candidate, value: value,
                               previous: holder, previousValue: previous)
        }
    }

    /// Revisa `candidate` contra el historial más lo de hoy y luego la suma, para que la siguiente serie compita contra ella.
    @discardableResult
    public mutating func register(_ candidate: SetPerformance, exerciseID: String) -> [RecordBreak] {
        let breaks = records(for: candidate, exerciseID: exerciseID)
        if Self.isValid(candidate) {
            sets[exerciseID, default: []].append(candidate)
            Self.keep(candidate, in: &bestAtWeight[exerciseID, default: [:]])
            // El primero que llega a la cima la conserva en un empate (como `max(by:)` sobre la historia).
            for kind in Self.toppedKinds where Self.value(kind, candidate) != nil {
                if let current = tops[exerciseID]?[kind], !Self.rank(kind, current, candidate) { continue }
                tops[exerciseID, default: [:]][kind] = candidate
            }
        }
        return breaks
    }

    /// Mejor marca actual de un tipo.
    public func best(_ kind: RecordKind, exerciseID: String) -> (performance: SetPerformance, value: Double)? {
        let history = sets[exerciseID] ?? []
        guard let top = tops[exerciseID]?[kind]
                ?? history.filter({ Self.value(kind, $0) != nil }).max(by: { Self.rank(kind, $0, $1) }),
              let value = Self.value(kind, top) else { return nil }
        return (top, value)
    }

    // MARK: Reglas

    static func isValid(_ set: SetPerformance) -> Bool { set.reps > 0 }

    /// Nil: ese récord no aplica a la serie (1RM y volumen sin peso de verdad).
    static func value(_ kind: RecordKind, _ set: SetPerformance) -> Double? {
        switch kind {
        case .heaviestWeight: set.weight
        case .bestOneRepMax: set.weight > 0 ? OneRepMax.estimate(weight: set.weight, reps: set.reps)?.central : nil
        case .mostRepsAtWeight: Double(set.reps)
        case .bestSetVolume: set.weight > 0 ? set.load : nil
        }
    }

    /// Orden para elegir quién tiene el récord: el valor y, en empate, la serie más pesada y con más reps.
    static func rank(_ kind: RecordKind, _ a: SetPerformance, _ b: SetPerformance) -> Bool {
        let va = value(kind, a) ?? -.infinity, vb = value(kind, b) ?? -.infinity
        if abs(va - vb) > 1e-9 { return va < vb }
        if a.weight != b.weight { return a.weight < b.weight }
        return a.reps < b.reps
    }

    /// La serie contra la que compite `candidate`. Para reps, solo cuentan las de su peso o más; sin ninguna, no aplica.
    static func holder(_ kind: RecordKind, in history: [SetPerformance], for candidate: SetPerformance) -> SetPerformance? {
        let pool = kind == .mostRepsAtWeight ? history.filter { $0.weight >= candidate.weight - 1e-9 } : history
        return pool.max { rank(kind, $0, $1) }
    }

    /// Lo mismo desde la mejor serie de cada peso (`bestAtWeight`): reps a un peso compite con las de su peso o más.
    static func holder(_ kind: RecordKind, in bestAtWeight: [Double: SetPerformance], for candidate: SetPerformance) -> SetPerformance? {
        bestAtWeight.lazy.filter { $0.key >= candidate.weight - 1e-9 }.map(\.value).max { rank(kind, $0, $1) }
    }
}
