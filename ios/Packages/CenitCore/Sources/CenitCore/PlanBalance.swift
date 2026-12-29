import Foundation

/// El equilibrio del plan (Entrenar, el cuadrito "Equilibrio"): las series por semana que el plan le da a cada músculo,
/// contra el mínimo útil. Se arma sobre `MuscleVolume` (lo planeado de cada rutina, una vez por cada día que le toca) y
/// ordena las rutinas por lo que más le falta al equilibrio (asignarle una rutina a un descanso).
public struct PlanBalance<Kind: Hashable & Sendable, Muscle: Hashable & Sendable>: Sendable {
    /// Una rutina del plan: sus series de trabajo por músculo y cuántas veces toca a la semana.
    public struct Routine: Hashable, Sendable {
        public var key: String
        public var kind: Kind
        public var timesPerWeek: Int
        public var sets: [MuscleSets<Kind, Muscle>]

        public init(key: String, kind: Kind, timesPerWeek: Int, sets: [MuscleSets<Kind, Muscle>]) {
            self.key = key
            self.kind = kind
            self.timesPerWeek = timesPerWeek
            self.sets = sets
        }

        /// Las series de una vez, por músculo.
        public func sets(of muscle: Muscle) -> Int {
            sets.filter { $0.muscle == muscle }.reduce(0) { $0 + max(0, $1.sets) }
        }
    }

    /// Lo que una rutina le suma al equilibrio si se hace una vez más.
    public struct Suggestion: Hashable, Sendable {
        public var key: String
        /// Las series que caen en músculos que no llegan al mínimo (sin pasarse del mínimo).
        public var gain: Int
        /// El músculo corto al que más le suma. Nil: no le suma a ninguno corto.
        public var muscle: Muscle?
        /// Si ese músculo es el que más le falta al plan.
        public var fillsMostShort: Bool
    }

    public let volume: MuscleVolume<Kind, Muscle>
    public var goal: Int { volume.goal }

    public init(muscles: [Muscle], routines: [Routine], goal: Int) {
        let planned = routines.flatMap { routine in
            (0..<max(0, routine.timesPerWeek)).flatMap { _ in routine.sets }
        }
        volume = MuscleVolume(muscles: muscles, done: [], planned: planned, goal: goal)
    }

    public func count(_ muscle: Muscle) -> Int { volume.rows.first { $0.muscle == muscle }?.count ?? 0 }

    /// Los músculos que no llegan al mínimo, en el orden de las filas.
    public var shortMuscles: [Muscle] { volume.shortRows.map(\.muscle) }

    /// El que más le falta (en empate, el primero de las filas).
    public var mostShort: Muscle? {
        volume.shortRows.enumerated().max { a, b in
            let (da, db) = (goal - a.element.count, goal - b.element.count)
            return da != db ? da < db : a.offset > b.offset
        }?.element.muscle
    }

    /// El tipo que más series le da a un músculo (para pintar su barrita).
    public func dominantKind(of muscle: Muscle) -> Kind? {
        guard let row = volume.rows.first(where: { $0.muscle == muscle }) else { return nil }
        var counts: [Kind: Int] = [:]
        var order: [Kind] = []
        for kind in row.planned {
            if counts[kind] == nil { order.append(kind) }
            counts[kind, default: 0] += 1
        }
        var best: Kind?
        for kind in order where best == nil || (counts[kind] ?? 0) > (counts[best!] ?? 0) { best = kind }
        return best
    }

    /// Las rutinas ordenadas por lo que le suman a los músculos cortos (en empate, en el orden dado).
    public func rank(_ candidates: [Routine]) -> [Suggestion] {
        let rows = volume.rows
        let most = mostShort
        let suggestions = candidates.map { routine -> Suggestion in
            var gain = 0
            var best: (muscle: Muscle, value: Int, index: Int)?
            for (index, row) in rows.enumerated() {
                let deficit = max(0, goal - row.count)
                let value = min(routine.sets(of: row.muscle), deficit)
                gain += value
                guard value > 0 else { continue }
                // Primero el que más le falta al plan; si no, al que más suma.
                let isMost = row.muscle == most
                if let current = best {
                    let currentIsMost = current.muscle == most
                    if isMost && !currentIsMost || (isMost == currentIsMost && value > current.value) {
                        best = (row.muscle, value, index)
                    }
                } else {
                    best = (row.muscle, value, index)
                }
            }
            return Suggestion(key: routine.key, gain: gain, muscle: best?.muscle, fillsMostShort: best?.muscle == most && most != nil)
        }
        return suggestions.enumerated().sorted { a, b in
            if a.element.fillsMostShort != b.element.fillsMostShort { return a.element.fillsMostShort }
            if a.element.gain != b.element.gain { return a.element.gain > b.element.gain }
            return a.offset < b.offset
        }.map(\.element)
    }
}
