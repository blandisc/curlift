import Foundation

/// Fórmulas de e1RM elegibles (inventario §3.1).
public enum OneRepMaxFormula: String, Codable, CaseIterable, Sendable {
    case epley, brzycki, lombardi, mayhew, oConner, wathen
    /// Tabla RPE de RTS (Tuchscherer) que usa Helms: peso ÷ % del máximo para esas reps a ese RPE.
    case rts
}

/// Cómo se calcula el e1RM.
public enum OneRepMaxMethod: Codable, Hashable, Sendable {
    /// Por defecto: promedio ponderado de Epley, Brzycki y Lombardi (más RTS si hay RPE).
    /// Brzycki pierde peso a partir de 8 reps, donde se dispara.
    case weightedAverage
    /// Una sola fórmula, elegida por la persona.
    case single(OneRepMaxFormula)
}

/// Una serie con su esfuerzo, para estimar.
public struct EffortSet: Codable, Hashable, Sendable {
    public var weight: Double
    public var reps: Int
    /// RPE de 6 a 10. Nil si no se registró.
    public var rpe: Double?

    public init(weight: Double, reps: Int, rpe: Double? = nil) {
        self.weight = weight
        self.reps = reps
        self.rpe = rpe
    }

    public init(_ performance: SetPerformance, rpe: Double? = nil) {
        self.init(weight: performance.weight, reps: performance.reps, rpe: rpe)
    }
}

/// e1RM como banda de incertidumbre (mínimo, central, máximo), no como cifra única.
public struct OneRepMaxBand: Codable, Hashable, Sendable {
    public var low: Double
    public var central: Double
    public var high: Double

    public init(low: Double, central: Double, high: Double) {
        self.low = low
        self.central = central
        self.high = high
    }

    /// Training Max: 90 % del e1RM central, la cifra con la que prescriben los motores.
    public var trainingMax: Double { central * OneRepMax.trainingMaxFraction }
    public var width: Double { high - low }
}

public enum OneRepMax {
    public static let trainingMaxFraction = 0.9
    /// Hasta aquí una serie cuenta completa; a partir de aquí su peso baja.
    public static let fullConfidenceReps = 8

    /// Valor de una fórmula. Devuelve 0 con datos inválidos (peso ≤ 0, reps ≤ 0, Brzycki con 37 reps o más).
    public static func value(_ formula: OneRepMaxFormula, weight: Double, reps: Int, rpe: Double? = nil) -> Double {
        guard weight > 0, reps > 0 else { return 0 }
        if formula == .rts { return weight / (rtsPercentage(reps: reps, rpe: rpe ?? 10) / 100) }
        if reps == 1 { return weight }
        let r = Double(reps)
        switch formula {
        case .epley: return weight * (1 + r / 30)
        case .brzycki: return reps < 37 ? weight * 36 / (37 - r) : 0
        case .lombardi: return weight * pow(r, 0.10)
        case .mayhew: return 100 * weight / (52.2 + 41.9 * exp(-0.055 * r))
        case .oConner: return weight * (1 + 0.025 * r)
        case .wathen: return 100 * weight / (48.8 + 53.8 * exp(-0.075 * r))
        case .rts: return 0
        }
    }

    /// % del máximo por "reps efectivas" (reps + reps en reserva), columna RPE 10 de la tabla RTS.
    /// Los medios puntos de RPE se interpolan; de 13 en adelante se extrapola (aproximación) y nunca llega a cero.
    static let rtsTable: [Double] = [100, 95.5, 92.2, 89.2, 86.3, 83.7, 81.1, 78.6, 76.2, 73.9, 70.7, 68.0]

    /// % del 1RM para `reps` a un `rpe` (6 a 10).
    public static func rtsPercentage(reps: Int, rpe: Double) -> Double {
        let clamped = min(10, max(6, rpe))
        let effective = Double(max(1, reps)) + (10 - clamped)
        let lower = Int(effective.rounded(.down))
        let fraction = effective - Double(lower)
        func at(_ n: Int) -> Double {
            if n <= rtsTable.count { return rtsTable[n - 1] }
            // Empieza bajando lo mismo (−2.7 por rep) y se va aplanando: en línea recta llegaba a cero con 38 reps y la fuerza
            // salía negativa.
            let last = rtsTable[rtsTable.count - 1]
            return last / (1 + Double(n - rtsTable.count) * 2.7 / last)
        }
        return at(lower) + (at(lower + 1) - at(lower)) * fraction
    }

    /// Peso que tiene una serie al combinar varias: 1 hasta 8 reps, luego baja 0.1 por rep, con piso de 0.2.
    public static func confidence(reps: Int) -> Double {
        guard reps > fullConfidenceReps else { return 1 }
        return max(0.2, 1 - Double(reps - fullConfidenceReps) * 0.1)
    }

    /// Banda de e1RM de una serie. Nil con datos inválidos.
    public static func estimate(weight: Double, reps: Int, rpe: Double? = nil,
                                method: OneRepMaxMethod = .weightedAverage) -> OneRepMaxBand? {
        guard weight > 0, reps > 0 else { return nil }
        var parts: [(value: Double, weight: Double)] = []
        switch method {
        case .single(let formula):
            parts = [(value(formula, weight: weight, reps: reps, rpe: rpe), 1)]
        case .weightedAverage:
            let brzyckiWeight = reps <= fullConfidenceReps ? 1 : max(0, 1 - Double(reps - fullConfidenceReps) / 4)
            parts = [(value(.epley, weight: weight, reps: reps), 1),
                     (value(.brzycki, weight: weight, reps: reps), brzyckiWeight),
                     (value(.lombardi, weight: weight, reps: reps), 1)]
            if let rpe { parts.append((value(.rts, weight: weight, reps: reps, rpe: rpe), 2)) }
        }
        parts = parts.filter { $0.value > 0 && $0.weight > 0 }
        let total = parts.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return nil }
        let central = parts.reduce(0) { $0 + $1.value * $1.weight } / total
        let half = central * uncertainty(reps: reps, rpe: rpe)
        let low = min(parts.map(\.value).min()!, central - half)
        let high = max(parts.map(\.value).max()!, central + half)
        return OneRepMaxBand(low: low, central: central, high: high)
    }

    /// Banda de una sesión o de un historial: promedio ponderado (por `confidence`) de las series
    /// que quedan a 5 % o menos de la mejor. Las series ligeras, que se hicieron con reserva, no la bajan.
    public static func estimate(sets: [EffortSet], method: OneRepMaxMethod = .weightedAverage) -> OneRepMaxBand? {
        let bands = sets.compactMap { set in
            estimate(weight: set.weight, reps: set.reps, rpe: set.rpe, method: method).map { (set, $0) }
        }
        guard let best = bands.map(\.1.central).max() else { return nil }
        let top = bands.filter { $0.1.central >= best * 0.95 }
        let total = top.reduce(0) { $0 + confidence(reps: $1.0.reps) }
        let central = top.reduce(0) { $0 + $1.1.central * confidence(reps: $1.0.reps) } / total
        return OneRepMaxBand(low: min(top.map(\.1.low).min()!, central),
                             central: central,
                             high: max(top.map(\.1.high).max()!, central))
    }

    /// Media anchura relativa mínima de la banda: estrecha con pocas reps y RPE alto, ancha con muchas reps.
    static func uncertainty(reps: Int, rpe: Double?) -> Double {
        if reps <= 5, let rpe, rpe >= 8 { return 0.01 }
        return 0.02 + 0.005 * Double(max(0, reps - 5))
    }
}

/// Estimado de Epley del máximo a una repetición. Una rep devuelve el peso; datos inválidos devuelven 0.
/// Se conserva por compatibilidad con la app; para la banda usa `OneRepMax.estimate`.
public func estimatedOneRepMax(weight: Double, reps: Int) -> Double {
    OneRepMax.value(.epley, weight: weight, reps: reps)
}
