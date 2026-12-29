import Foundation

/// Weight × reps of one set. Weight is in kilograms; for bodyweight exercises it is the added load.
public struct SetPerformance: Hashable, Sendable, Codable {
    public var weight: Double
    public var reps: Int

    public init(weight: Double, reps: Int) {
        self.weight = weight
        self.reps = reps
    }

    /// Weight × reps, the quantity used for volume and for the record rule. La ayuda de una máquina (peso negativo) no
    /// es carga: cuenta 0, nunca resta volumen.
    public var load: Double { max(0, weight) * Double(reps) }
}

/// Regla de fase 1 (un solo récord: peso × reps). Para los cuatro tipos de récord con su "antes", usa `RecordBook`.
public enum RecordDetector {
    /// A set is a record when its weight × reps beats every previous set of the exercise
    /// (history plus the sets already logged today). With no history there is nothing to beat.
    public static func isRecord(_ candidate: SetPerformance, against history: [SetPerformance]) -> Bool {
        guard candidate.weight > 0, candidate.reps > 0 else { return false }
        guard let best = history.map(\.load).max() else { return false }
        return candidate.load > best
    }
}

public enum Volume {
    /// Sum of weight × reps.
    public static func total(_ sets: [SetPerformance]) -> Double {
        sets.reduce(0) { $0 + $1.load }
    }

    /// Percent change from `previous` to `current`, rounded. Nil when there is no previous volume.
    public static func percentChange(from previous: Double, to current: Double) -> Int? {
        guard previous > 0 else { return nil }
        return Int(((current - previous) / previous * 100).rounded())
    }
}
