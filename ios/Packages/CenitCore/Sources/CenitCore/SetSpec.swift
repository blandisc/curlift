import Foundation

/// Una serie dentro de la sesión: el ejercicio (por su lugar en la sesión) y el número de serie, desde 0.
/// Se codifica como `"<lugar>#<índice>"` cuando es llave de diccionario.
public struct SetRef: Codable, Hashable, Sendable, CodingKeyRepresentable, CustomStringConvertible {
    /// Id del lugar del ejercicio en la sesión (`SessionExercise.id`).
    public var slot: String
    public var index: Int

    public init(slot: String, index: Int) {
        self.slot = slot
        self.index = index
    }

    public var description: String { "\(slot)#\(index)" }

    public var codingKey: any CodingKey { StringKey(description) }

    public init?<T: CodingKey>(codingKey: T) {
        let text = codingKey.stringValue
        guard let mark = text.lastIndex(of: "#"), let index = Int(text[text.index(after: mark)...]) else { return nil }
        self.init(slot: String(text[..<mark]), index: index)
    }

    private struct StringKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ value: String) { stringValue = value }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }
}

/// Lo planeado para una serie.
public struct SetSpec: Codable, Hashable, Sendable {
    public var kind: SetKind
    public var side: SetSide
    /// Kilos. En ejercicios de peso corporal es el lastre.
    public var weight: Double
    /// Reps objetivo (el mínimo en AMRAP). Nil en series por tiempo.
    public var reps: Int?
    /// Segundos objetivo en series por tiempo.
    public var seconds: Int?
    /// RPE esperado, si la rutina lo trae.
    public var targetRPE: Double?
    /// Pesos de los tramos de un drop después del primero (por ejemplo, 25 → 15 es `weight` 25 y `[15]`).
    public var dropWeights: [Double]

    public init(kind: SetKind = .normal, weight: Double, reps: Int?, side: SetSide = .both, seconds: Int? = nil,
                targetRPE: Double? = nil, dropWeights: [Double] = []) {
        self.kind = kind
        self.side = side
        self.weight = weight
        self.reps = reps
        self.seconds = seconds
        self.targetRPE = targetRPE
        self.dropWeights = kind == .drop ? dropWeights : []
    }

    public static func warmup(_ weight: Double, reps: Int) -> SetSpec { SetSpec(kind: .warmup, weight: weight, reps: reps) }
    public static func work(_ weight: Double, reps: Int, rpe: Double? = nil) -> SetSpec { SetSpec(weight: weight, reps: reps, targetRPE: rpe) }
    /// El plan de una serie que ya se hizo: igual a lo hecho.
    public init(done log: SetLog) {
        self.init(kind: log.kind, weight: log.performance.weight, reps: log.kind.isTimed ? nil : log.performance.reps, side: log.side,
                  seconds: log.kind.isTimed ? log.seconds : nil, dropWeights: log.kind == .drop ? log.dropSegments.map(\.weight) : [])
    }
    public static func timed(seconds: Int, weight: Double = 0) -> SetSpec { SetSpec(kind: .timed, weight: weight, reps: nil, seconds: seconds) }
    public static func drop(_ weight: Double, reps: Int, then drops: [Double]) -> SetSpec {
        SetSpec(kind: .drop, weight: weight, reps: reps, dropWeights: drops)
    }

    public var performance: SetPerformance { SetPerformance(weight: weight, reps: reps ?? 0) }
    /// Tramos totales: 1, o 1 + los del drop.
    public var segmentCount: Int { 1 + dropWeights.count }

    /// Cuánto pesa el tramo nuevo de un drop: el 60 % del anterior.
    public static let dropFraction = 0.6

    /// Los tramos de un drop cuando su primer peso pasa de `old` a `new` (T2-C): siguen la proporción que tenían y se
    /// redondean a lo que existe. Si no eran un drop de verdad (un tramo en 0 o igual o más pesado que el anterior), cada
    /// uno vuelve al 60 % del anterior. Sin peso todavía, se quedan como están.
    public static func followingDrops(_ drops: [Double], from old: Double, to new: Double, equipment: LoadEquipment = .free) -> [Double] {
        guard new > 0 else { return drops }
        let count = max(1, drops.count)
        if old > 0, isValidDrop(old, drops) {
            let scaled = drops.map { equipment.rounded($0 * new / old) }
            if isValidDrop(new, scaled) { return scaled }
        }
        var result: [Double] = []
        var previous = new
        for _ in 0..<count {
            let next = equipment.rounded(previous * dropFraction)
            guard next > 0, next < previous - 1e-9 else { break }
            result.append(next)
            previous = next
        }
        return result
    }

    /// Cada tramo pesa más de 0 y menos que el anterior.
    public static func isValidDrop(_ weight: Double, _ drops: [Double]) -> Bool {
        var previous = weight
        for drop in drops {
            guard drop > 0, drop < previous - 1e-9 else { return false }
            previous = drop
        }
        return true
    }
}

/// Lo que la persona captura al marcar "Hecha".
public struct SetEntry: Codable, Hashable, Sendable {
    public var weight: Double
    public var reps: Int
    public var seconds: Int?
    public var rpe: Double?
    public var side: SetSide?
    public var source: RepSource

    public init(weight: Double, reps: Int, seconds: Int? = nil, rpe: Double? = nil, side: SetSide? = nil, source: RepSource = .manual) {
        self.weight = weight
        self.reps = reps
        self.seconds = seconds
        self.rpe = rpe
        self.side = side
        self.source = source
    }

    /// Exactamente lo planeado.
    public static func target(_ spec: SetSpec, source: RepSource = .manual) -> SetEntry {
        SetEntry(weight: spec.weight, reps: spec.reps ?? 0, seconds: spec.seconds, rpe: nil, side: spec.side, source: source)
    }

    public var performance: SetPerformance { SetPerformance(weight: weight, reps: reps) }
}

/// Una serie registrada. Guarda su origen (`source`) siempre.
public struct SetLog: Codable, Hashable, Sendable {
    public var ref: SetRef
    /// Id del ejercicio del catálogo al momento de hacerla (sobrevive a un reemplazo).
    public var exerciseID: String
    public var kind: SetKind
    public var side: SetSide
    public var performance: SetPerformance
    public var seconds: Int?
    public var rpe: Double?
    public var source: RepSource
    /// Tramos del drop después del primero, en orden.
    public var dropSegments: [SetPerformance]
    public var completedAt: Date
    /// Procedencia de una serie importada y última edición local. Nil en las sesiones antiguas.
    public var importedFromWatch: Bool?
    public var phoneEditedAt: Date?

    /// Un drop con las reps de su último tramo corregidas. Nil si no tiene tramos o no se dijeron reps.
    public func correctingLastDrop(reps: Int?) -> [SetPerformance]? {
        guard let reps, var last = dropSegments.last else { return nil }
        last.reps = reps
        return dropSegments.dropLast() + [last]
    }

    public init(ref: SetRef, exerciseID: String, kind: SetKind, side: SetSide, performance: SetPerformance, seconds: Int? = nil,
                rpe: Double? = nil, source: RepSource = .manual, dropSegments: [SetPerformance] = [], completedAt: Date) {
        self.ref = ref
        self.exerciseID = exerciseID
        self.kind = kind
        self.side = side
        self.performance = performance
        self.seconds = seconds
        self.rpe = rpe
        self.source = source
        self.dropSegments = dropSegments
        self.completedAt = completedAt
    }

    /// Peso × reps de todos los tramos. Las series por tiempo no suman. Una unilateral con un solo lado hecho cuenta la
    /// mitad (T4-B: la de los dos lados es peso × reps de un lado, sin duplicar).
    public var volume: Double {
        Self.volume(performance, drops: dropSegments, kind: kind, side: side, exerciseID: exerciseID)
    }

    /// La única cuenta de kilos de una serie: con sus tramos, las dos mancuernas y la mitad si fue de un solo lado. La usan la
    /// sesión, el historial y la ficha, para que digan lo mismo.
    public static func volume(_ performance: SetPerformance, drops: [SetPerformance], kind: SetKind, side: SetSide,
                              exerciseID: String) -> Double {
        guard !kind.isTimed else { return 0 }
        let total = (performance.load + drops.reduce(0) { $0 + $1.load }) * PairedLoad.factor(exerciseID)
        return kind == .unilateral && side != .both ? total / 2 : total
    }
}
