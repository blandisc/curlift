import CenitCore
import Foundation

/// Qué tan pronto avisa el motor de un estancamiento de verdad, y cuántas veces avisa de uno que no es.
enum StallBench {
    struct Score {
        var stalled = 0, detected = 0, weeks: [Double] = []
        /// Sesiones de gente que sí progresa, y en cuántas el aviso estaba puesto.
        var progressing = 0, falseAlarms = 0
        var medianWeeks: Double { weeks.isEmpty ? .nan : weeks.sorted()[weeks.count / 2] }
        var detectedShare: Double { 100 * Double(detected) / Double(max(1, stalled)) }
        var falseShare: Double { 100 * Double(falseAlarms) / Double(max(1, progressing)) }
    }

    typealias Detector = ([ExerciseSessionLog]) -> Bool
    static func engine(_ logs: [ExerciseSessionLog]) -> Bool { StagnationRule.detect(logs) != nil }

    /// `plateau`: sesión en la que la fuerza deja de subir (24 sesiones de progreso, luego 16 sin nada).
    static func score(lifts: [Lift], people: Int, seed: UInt64, rule: BenchRule = .reserve, detector: Detector = engine) -> Score {
        var score = Score()
        for (l, lift) in lifts.enumerated() {
            for person in 0..<people {
                let id = seed &+ UInt64(l * 100_000 + person)
                // Un principiante progresa rápido: si el aviso sale aquí, es falso.
                let moving = WeightBench.run(rule, .beginner, lift, seed: id, sessions: 24)
                for end in 5...moving.logs.count {
                    score.progressing += 1
                    if detector(Array(moving.logs.prefix(end))) { score.falseAlarms += 1 }
                }
                let flat = WeightBench.run(rule, .beginner, lift, seed: id &+ 7_000_000, sessions: 40, plateauFrom: 24)
                score.stalled += 1
                if let session = (25...40).first(where: { detector(Array(flat.logs.prefix($0))) }) {
                    score.detected += 1
                    let days = flat.logs[session - 1].date.timeIntervalSince(flat.logs[23].date) / 86_400
                    score.weeks.append(days / 7)
                }
            }
        }
        return score
    }
}
