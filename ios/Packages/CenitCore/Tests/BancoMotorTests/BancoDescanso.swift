import CenitCore
import Foundation

/// Lo que se mide de un descanso sugerido. «Conserva»: la serie siguiente pierde como mucho 1 rep de lo que salía en la
/// anterior. «De sobra»: minutos después del momento en que ya se conservaba (tope de 5 minutos).
struct RestScore {
    var rests = 0, kept = 0, possible = 0
    var spare = 0.0, seconds = 0.0

    mutating func add(_ o: RestScore) {
        rests += o.rests; kept += o.kept; possible += o.possible; spare += o.spare; seconds += o.seconds
    }
    var keptShare: Double { 100 * Double(kept) / Double(max(1, rests)) }
    /// Lo más que se podría conservar descansando 5 minutos.
    var ceiling: Double { 100 * Double(possible) / Double(max(1, rests)) }
    /// Minutos de sobra por descanso.
    var spareMinutes: Double { spare / 60 / Double(max(1, rests)) }
    var meanSeconds: Double { seconds / Double(max(1, rests)) }
}

enum RestBench {
    static let longest = 300.0
    static let sets = 4

    enum Mode: String, CaseIterable { case time = "Por tiempo", pulse = "Por pulso (−30 %)" }

    /// `reserve`: reps en reserva de la primera serie (0: al fallo).
    static func run(lift: Lift, reps: Int, reserve: Double, mode: Mode, seed: UInt64,
                    plan planner: (_ kind: SetKind, _ asked: Int, _ done: Int, _ rpe: Double?, _ mode: Mode) -> RestPlan = suggested) -> RestScore {
        var athlete = Athlete(profile: .intermediate, lift: lift, seed: seed)
        var score = RestScore()
        let strength = athlete.strength
        // El peso que en la primera serie deja `reserve`.
        var low = strength * 0.2 - lift.bar, high = strength - lift.bar
        for _ in 0..<30 {
            let middle = (low + high) / 2
            if athlete.capacity(middle, strength: strength) > Double(reps) + reserve { low = middle } else { high = middle }
        }
        let weight = lift.equipment.rounded((low + high) / 2)
        // El pulso de esta persona. En un ejercicio chico sube menos (supuesto: 118 contra 142).
        let floor = Published.heartFloor + 9 * athlete.dice.normal()
        let peakBase = max(floor + 15, (lift.isCompound ? Published.heartPeak : 118) + 13 * athlete.dice.normal())
        let tau = Published.heartSeconds * exp(0.35 * athlete.dice.normal())
        for set in 0..<(sets - 1) {
            let before = athlete.capacity(weight, strength: strength)
            let made = max(0, min(reps, Int(before)))
            guard made > 0 else { break }
            let left = made < reps ? 0 : before - Double(made)
            athlete.tire(reps: Double(made), reserve: left)
            let felt = Published.perceivedReserve(left, bias: athlete.reserveBias, noise: athlete.dice.normal())
            let rpe: Double? = athlete.dice.unit() < 0.8 ? (made < reps ? 10 : min(10, max(6, ((10 - felt) * 2).rounded() / 2))) : nil
            let plan = planner(.normal, reps, made, rpe, mode)
            func capacity(after seconds: Double) -> Double {
                var a = athlete
                a.recover(seconds: seconds)
                return a.capacity(weight, strength: strength)
            }
            // El piso del pulso sube un poco con cada serie (Yoon y Kim 2023: de 93 a 100 lpm a los 2 min).
            let setFloor = floor + 1.5 * Double(set)
            var elapsed = 0.0
            while elapsed < 600 {
                let heart = setFloor + (peakBase - setFloor) * exp(-elapsed / tau)
                if RestClock.status(plan, elapsed: elapsed, heartRate: heart, peak: peakBase).isFinished { break }
                elapsed += 5
            }
            let keeps = before - 1
            var needed = 0.0
            while needed < longest, capacity(after: needed) < keeps { needed += 5 }
            score.rests += 1
            score.seconds += elapsed
            if capacity(after: longest) >= keeps { score.possible += 1 }
            if capacity(after: elapsed) >= keeps { score.kept += 1 }
            score.spare += max(0, elapsed - needed)
            athlete.recover(seconds: elapsed)
        }
        return score
    }

    /// Lo que hoy sugiere el motor.
    static func suggested(kind: SetKind, asked: Int, done: Int, rpe: Double?, mode: Mode) -> RestPlan {
        RestEngine.plan(after: kind, reps: done, planned: asked, rpe: rpe, setting: mode == .time ? .automatic : .defaultRecovery)
    }

    static func score(lifts: [Lift], reps: [Int] = [5, 8, 12], reserves: [Double] = [0, 1, 2, 4], mode: Mode, people: Int, seed: UInt64,
                      plan planner: (_ kind: SetKind, _ asked: Int, _ done: Int, _ rpe: Double?, _ mode: Mode) -> RestPlan = suggested) -> RestScore {
        var total = RestScore()
        for (l, lift) in lifts.enumerated() {
            for count in reps {
                for reserve in reserves {
                    for person in 0..<people {
                        total.add(run(lift: lift, reps: count, reserve: reserve, mode: mode,
                                      seed: seed &+ UInt64(l * 100_000 + count * 1_000 + Int(reserve) * 100_000_000 + person), plan: planner))
                    }
                }
            }
        }
        return total
    }
}
