import Foundation

/// La huella de una sesión para no importarla dos veces: cuándo empezó y sus series (peso, reps y segundos). Dos sesiones
/// son la misma si empezaron con menos de un minuto de diferencia (Strong guarda segundos, Hevy solo minutos y la
/// exportación de Cénit los recorta) y traen las mismas series, sin importar el orden ni el nombre de los ejercicios (cada
/// app los llama distinto). El peso se compara con una tolerancia de un cuarto de kilo: lo que se exportó en libras y se
/// vuelve a leer en kilos no sale idéntico.
public struct SessionFingerprint: Hashable, Sendable {
    public struct Mark: Hashable, Sendable, Comparable {
        public var weight: Double
        public var reps: Int
        public var seconds: Int

        public init(weight: Double, reps: Int, seconds: Int) {
            self.weight = weight
            self.reps = reps
            self.seconds = seconds
        }

        public static func < (a: Mark, b: Mark) -> Bool {
            (a.reps, a.seconds, a.weight) < (b.reps, b.seconds, b.weight)
        }
    }

    /// La diferencia máxima entre los inicios.
    public static let startTolerance: TimeInterval = 60
    /// La diferencia máxima de peso por serie, en kilos.
    public static let weightTolerance = 0.25

    public var startedAt: Date
    /// Las series, ordenadas.
    public var marks: [Mark]

    public init(startedAt: Date, marks: [Mark]) {
        self.startedAt = startedAt
        self.marks = marks.sorted()
    }

    /// La huella de una sesión leída de un archivo.
    public init(_ workout: ImportedWorkout) {
        self.init(startedAt: workout.startedAt, marks: workout.exercises.flatMap(\.sets).map {
            Mark(weight: $0.weight ?? 0, reps: $0.reps ?? 0, seconds: $0.seconds ?? 0)
        })
    }

    public func matches(_ other: SessionFingerprint) -> Bool {
        guard abs(startedAt.timeIntervalSince(other.startedAt)) < Self.startTolerance, marks.count == other.marks.count else {
            return false
        }
        return zip(marks, other.marks).allSatisfy { a, b in
            a.reps == b.reps && a.seconds == b.seconds && abs(a.weight - b.weight) <= Self.weightTolerance
        }
    }
}

/// Las sesiones que ya están, agrupadas por minuto para buscar rápido.
public struct SessionFingerprintIndex: Sendable {
    private var buckets: [Int: [SessionFingerprint]] = [:]

    public init(_ fingerprints: [SessionFingerprint] = []) {
        for fingerprint in fingerprints { insert(fingerprint) }
    }

    private static func minute(_ date: Date) -> Int { Int((date.timeIntervalSinceReferenceDate / 60).rounded(.down)) }

    public mutating func insert(_ fingerprint: SessionFingerprint) {
        buckets[Self.minute(fingerprint.startedAt), default: []].append(fingerprint)
    }

    public func contains(_ fingerprint: SessionFingerprint) -> Bool {
        let minute = Self.minute(fingerprint.startedAt)
        return (minute - 1...minute + 1).contains { buckets[$0]?.contains { $0.matches(fingerprint) } == true }
    }

    /// Cuántas de `workouts` son nuevas y cuántas ya estaban.
    public func split(_ workouts: [ImportedWorkout]) -> (new: Int, existing: Int) {
        var index = self
        var existing = 0
        for workout in workouts {
            let fingerprint = SessionFingerprint(workout)
            if index.contains(fingerprint) { existing += 1 } else { index.insert(fingerprint) }
        }
        return (workouts.count - existing, existing)
    }
}
