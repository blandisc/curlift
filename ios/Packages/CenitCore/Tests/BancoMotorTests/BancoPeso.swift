import CenitCore
import Foundation

/// Lo que se mide de una sesión sugerida.
struct WeightScore {
    var sessions = 0
    var onTarget = 0, tooHeavy = 0, tooLight = 0, failedSets = 0, sets = 0
    var weightError = 0.0
    /// Sesiones que de verdad salieron en el blanco, con lo que se ajustó en el camino.
    var felt = 0
    /// Fuerza ganada y peso de trabajo entre el ideal, al final de las 12 semanas.
    var athletes = 0
    var gain = 0.0, used = 0.0

    mutating func add(_ o: WeightScore) {
        sessions += o.sessions; onTarget += o.onTarget; tooHeavy += o.tooHeavy; tooLight += o.tooLight
        failedSets += o.failedSets; sets += o.sets; weightError += o.weightError; felt += o.felt
        athletes += o.athletes; gain += o.gain; used += o.used
    }
    /// Solo la primera sesión después de una pausa larga.
    mutating func returned(from a: WeightScore, to b: WeightScore, error: Double) {
        sessions += 1
        if error < -1 { tooHeavy += 1 } else if error > 1 { tooLight += 1 } else { onTarget += 1 }
        sets += b.sets - a.sets; failedSets += b.failedSets - a.failedSets
    }
    private func share(_ n: Int, _ of: Int) -> Double { of == 0 ? 0 : 100 * Double(n) / Double(of) }
    var onTargetShare: Double { share(onTarget, sessions) }
    var heavyShare: Double { share(tooHeavy, sessions) }
    var lightShare: Double { share(tooLight, sessions) }
    var failedShare: Double { share(failedSets, sets) }
    var feltShare: Double { share(felt, sessions) }
    var error: Double { 100 * weightError / Double(max(1, sessions)) }
    var meanGain: Double { 100 * gain / Double(max(1, athletes)) }
    var meanUsed: Double { 100 * used / Double(max(1, athletes)) }
}

enum BenchRule: String, CaseIterable {
    case linear = "Lineal 3×8", double = "Doble 3×8–12", reserve = "Por reserva 3×8 (2)"

    func rule(_ lift: Lift) -> ProgressionRule {
        switch self {
        case .linear: .linear(increment: lift.increment)
        case .double: .doubleProgression(minReps: 8, maxReps: 12, increment: lift.increment)
        case .reserve: .reserve(reps: 8, targetRIR: 2, increment: lift.increment)
        }
    }
}

enum WeightBench {
    static let sets = 3
    /// Reps en reserva que se buscan, en promedio de las series.
    static let goal = 2.0

    enum Coach { case engine, oracle }

    struct Trace { var score = WeightScore(); var comeback = WeightScore(); var logs: [ExerciseSessionLog] = [] }

    /// Error en reps de hacer `sets` series de `reps` con ese peso ese día (0: en el blanco). No cambia a la persona.
    static func repsError(_ athlete: Athlete, weight: Double, reps: Int, strength: Double, restSeconds: Double = 120) -> Double {
        var a = athlete
        a.freshen()
        var total = 0.0
        for index in 0..<sets {
            let capacity = a.capacity(weight, strength: strength)
            total += capacity - Double(reps)
            a.tire(reps: min(capacity, Double(reps)), reserve: capacity - Double(reps))
            if index < sets - 1 { a.recover(seconds: restSeconds) }
        }
        return total / Double(sets) - goal
    }

    /// El peso (total, con barra) que ese día dejaba justo la meta.
    static func ideal(_ athlete: Athlete, reps: Int, strength: Double) -> Double {
        var low = -athlete.lift.bar + strength * 0.2, high = strength - athlete.lift.bar
        for _ in 0..<30 {
            let middle = (low + high) / 2
            if repsError(athlete, weight: middle, reps: reps, strength: strength) > 0 { low = middle } else { high = middle }
        }
        return (low + high) / 2
    }

    /// `live`: ajusta el peso de la serie que sigue según la que acaba de salir (tampoco está en la app). `wired`: la app le
    /// dice al motor las reps de la rutina y la fecha; hoy no.
    static func run(_ rule: BenchRule, _ profile: Profile, _ lift: Lift, seed: UInt64, coach: Coach = .engine, sessions: Int = 24,
                    dayVariation: Double = Published.dayVariation, plateauFrom: Int? = nil, wired: Bool = false, live: Bool = false) -> Trace {
        var athlete = Athlete(profile: profile, lift: lift, seed: seed, dayVariation: dayVariation)
        let start = athlete.strength
        let progression = rule.rule(lift)
        var history: [ExerciseOutcome] = []
        var trace = Trace()
        var date = Date(timeIntervalSinceReferenceDate: 800_000_000)
        // La primera vez elige la persona: 5 % abajo de lo ideal, ± 8 %.
        var reps = 8
        var weight = lift.equipment.rounded((ideal(athlete, reps: reps, strength: athlete.strength) + lift.bar) * (0.95 + 0.08 * athlete.dice.normal()) - lift.bar)
        // Quien falta seguido, además, deja de ir cinco semanas una vez.
        let breakAt = profile == .irregular ? 8 + Int(athlete.dice.unit() * 8) : -1
        var lastError = 0.0
        for index in 0..<sessions {
            var days = 3.5
            while athlete.dice.unit() < profile.skips { days += 3.5 }
            if index == breakAt { days += 35 }
            if index > 0 { date.addTimeInterval(days * 86_400); athlete.rest(days: days) }
            if index > 0 {
                switch coach {
                case .engine:
                    let proposal = Progression.next(rule: progression, history: history, equipment: lift.equipment,
                                                    context: wired ? ProgressionContext(plannedReps: 8, now: date) : ProgressionContext())
                    weight = proposal.weight
                    reps = proposal.reps
                case .oracle:
                    // Sabe la fuerza de verdad, pero no cómo amanecerá ese día.
                    weight = lift.equipment.rounded(ideal(athlete, reps: reps, strength: athlete.strength))
                }
            }
            let strength = athlete.today()
            // Lo que se califica: la sugerencia, no la primera vez que eligió la persona.
            if index > 0 {
                let error = repsError(athlete, weight: weight, reps: reps, strength: strength)
                lastError = error
                trace.score.sessions += 1
                if error < -1 { trace.score.tooHeavy += 1 } else if error > 1 { trace.score.tooLight += 1 } else { trace.score.onTarget += 1 }
                let best = ideal(athlete, reps: reps, strength: strength) + lift.bar
                trace.score.weightError += abs(weight + lift.bar - best) / best
            }
            let before = trace.score
            // Entrena.
            athlete.freshen()
            let logs = athlete.dice.unit() < profile.logsEffort
            var using = weight, left = 0.0
            var done: [SetPerformance] = [], rpes: [Double?] = []
            var reserveSum = 0.0
            for set in 0..<sets {
                let capacity = athlete.capacity(using, strength: strength)
                left += capacity - Double(reps)
                let made = min(reps, Int(capacity))
                let reserve = max(0, capacity - Double(made))
                let failed = made < reps
                trace.score.sets += index > 0 ? 1 : 0
                trace.score.failedSets += index > 0 && failed ? 1 : 0
                done.append(SetPerformance(weight: using, reps: made))
                let felt = Published.perceivedReserve(reserve, bias: athlete.reserveBias, noise: athlete.dice.normal())
                let rpe = failed ? 10 : min(10, max(6, ((10 - felt) * 2).rounded() / 2))
                rpes.append(logs ? rpe : nil)
                reserveSum += failed ? 0 : reserve
                athlete.tire(reps: Double(made), reserve: failed ? 0 : reserve)
                let plan = RestEngine.plan(after: .normal, reps: made, planned: reps, rpe: logs ? rpe : nil, setting: .automatic)
                if set < sets - 1 { athlete.recover(seconds: Double(plan.displaySeconds ?? 120)) }
                if live, logs || failed {
                    using = Progression.adjustNextSet(plannedWeight: using, lastWeight: using, reps: reps, expectedRPE: 10 - goal, loggedRPE: rpe,
                                                      increment: lift.increment, equipment: lift.equipment).weight
                }
            }
            if index > 0 {
                let error = left / Double(sets) - goal
                if abs(error) <= 1 { trace.score.felt += 1 }
            }
            if days > 21 { trace.comeback.returned(from: before, to: trace.score, error: lastError) }
            history.append(ExerciseOutcome(targetWeight: weight, targetReps: reps, plannedSets: sets, sets: done, date: date, rpes: rpes))
            trace.logs.append(ExerciseSessionLog(date: date, sets: zip(done, rpes).map { EffortSet($0, rpe: $1) }))
            athlete.adapt(meanReserve: reserveSum / Double(sets), plateau: plateauFrom.map { index >= $0 } ?? false)
        }
        athlete.freshen()
        trace.score.athletes = 1
        trace.score.gain = athlete.strength / start - 1
        trace.score.used = (weight + lift.bar) / (ideal(athlete, reps: reps, strength: athlete.strength) + lift.bar)
        return trace
    }

    static func score(_ rule: BenchRule, _ profile: Profile, lifts: [Lift], people: Int, seed: UInt64, coach: Coach = .engine,
                      dayVariation: Double = Published.dayVariation, wired: Bool = false, live: Bool = false, comeback: Bool = false) -> WeightScore {
        var total = WeightScore()
        for (l, lift) in lifts.enumerated() {
            for person in 0..<people {
                let trace = run(rule, profile, lift, seed: seed &+ UInt64(l * 100_000 + person), coach: coach, dayVariation: dayVariation, wired: wired, live: live)
                total.add(comeback ? trace.comeback : trace.score)
            }
        }
        return total
    }
}
