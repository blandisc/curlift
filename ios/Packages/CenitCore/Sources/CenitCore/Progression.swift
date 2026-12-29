import Foundation

/// Cómo sube un ejercicio. Reglas, no IA.
public enum ProgressionRule: Codable, Hashable, Sendable {
    /// Si completaste todas las series, peso + incremento. Tras `failuresBeforeDeload` sesiones seguidas sin lograrlo
    /// al mismo peso, baja `deloadFraction` (10 %) y vuelve a subir.
    case linear(increment: Double, failuresBeforeDeload: Int = 3, deloadFraction: Double = 0.10)
    /// Si todas las series llegaron al tope del rango, peso + incremento y las reps vuelven al mínimo.
    /// Si no, mismo peso y una rep más.
    case doubleProgression(minReps: Int, maxReps: Int, increment: Double)
    /// Porcentaje del Training Max (5/3/1): cada semana del ciclo trae sus series (% y reps; la última puede ser AMRAP).
    /// Al cerrar el ciclo el TM sube `cycleIncrement` si el AMRAP llegó a `minimumAMRAPReps` (`Progression.nextTrainingMax`).
    case percentOfTrainingMax(weeks: [PercentWeek], cycleIncrement: Double, minimumAMRAPReps: Int = 1)
    /// Por reserva (RIR): peso = e1RM × tabla RPE (RTS/Helms) para esas reps dejando `targetRIR` en reserva.
    /// Si la última sesión fue más fácil de lo planeado, sube; si fue más dura, baja. `increment` es el paso cuando no se
    /// puede estimar con la tabla (lastre sin peso corporal).
    case reserve(reps: Int, targetRIR: Double, increment: Double)
}

/// Una serie de la tabla de porcentajes: % del Training Max y reps (la AMRAP, mínimo).
public struct PercentSet: Codable, Hashable, Sendable {
    public var percent: Double
    public var reps: Int
    public var amrap: Bool

    public init(_ percent: Double, reps: Int, amrap: Bool = false) {
        self.percent = percent
        self.reps = reps
        self.amrap = amrap
    }
}

/// Las series de una semana del ciclo.
public struct PercentWeek: Codable, Hashable, Sendable {
    public var sets: [PercentSet]

    public init(_ sets: [PercentSet]) { self.sets = sets }

    /// El porcentaje más alto de la semana (lo que se muestra: "esta semana 85 %").
    public var topPercent: Double { sets.map(\.percent).max() ?? 0 }

    /// 5/3/1 de Wendler: 5s, 3s, 5/3/1 y descarga.
    public static let wendler: [PercentWeek] = [
        PercentWeek([PercentSet(0.65, reps: 5), PercentSet(0.75, reps: 5), PercentSet(0.85, reps: 5, amrap: true)]),
        PercentWeek([PercentSet(0.70, reps: 3), PercentSet(0.80, reps: 3), PercentSet(0.90, reps: 3, amrap: true)]),
        PercentWeek([PercentSet(0.75, reps: 5), PercentSet(0.85, reps: 3), PercentSet(0.95, reps: 1, amrap: true)]),
        PercentWeek([PercentSet(0.40, reps: 5), PercentSet(0.50, reps: 5), PercentSet(0.60, reps: 5)]),
    ]
}

/// Un ejercicio en una sesión pasada: lo que tocaba y lo que salió.
public struct ExerciseOutcome: Codable, Hashable, Sendable {
    public var targetWeight: Double
    public var targetReps: Int
    public var plannedSets: Int
    /// Series de trabajo hechas.
    public var sets: [SetPerformance]
    public var date: Date?
    /// RPE de cada serie de `sets` (nil si no se registró). Vacío: ninguno.
    public var rpes: [Double?]

    public init(targetWeight: Double, targetReps: Int, plannedSets: Int, sets: [SetPerformance], date: Date? = nil,
                rpes: [Double?] = []) {
        self.targetWeight = targetWeight
        self.targetReps = targetReps
        self.plannedSets = plannedSets
        self.sets = sets
        self.date = date
        self.rpes = rpes.isEmpty ? sets.map { _ in nil } : rpes
    }

    enum CodingKeys: String, CodingKey { case targetWeight, targetReps, plannedSets, sets, date, rpes }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        targetWeight = try c.decode(Double.self, forKey: .targetWeight)
        targetReps = try c.decode(Int.self, forKey: .targetReps)
        plannedSets = try c.decode(Int.self, forKey: .plannedSets)
        sets = try c.decode([SetPerformance].self, forKey: .sets)
        date = try c.decodeIfPresent(Date.self, forKey: .date)
        rpes = try c.decodeIfPresent([Double?].self, forKey: .rpes) ?? sets.map { _ in nil }
    }

    /// Todas las series planeadas, cada una con las reps y el peso objetivo o más.
    public var hitTarget: Bool {
        !sets.isEmpty && sets.count >= plannedSets
            && sets.allSatisfy { $0.reps >= targetReps && $0.weight >= targetWeight - 1e-9 }
    }

    /// Hizo bien las series que hizo, pero dejó otras sin hacer: ni completó ni falló.
    public var leftEarly: Bool {
        !sets.isEmpty && sets.count < plannedSets
            && sets.allSatisfy { $0.reps >= targetReps && $0.weight >= targetWeight - 1e-9 }
    }
}

public enum ProgressionChange: String, Codable, Sendable {
    case increase, hold, decrease, addReps
}

/// El dato que disparó la propuesta. Estructurado para que Foundation Models lo explique después.
public enum ProgressionTrigger: Codable, Hashable, Sendable {
    /// Lineal: todas las series con sus reps.
    case allSetsHitTarget(reps: Int)
    /// Doble: todas las series llegaron al tope.
    case topOfRangeReached(maxReps: Int)
    /// Doble: falta llegar al tope; la serie más floja tuvo `lowestReps`.
    case belowTopOfRange(lowestReps: Int, maxReps: Int)
    /// La vez pasada salieron bien `done` series de `planned`: se repite hasta terminar las que tocaban.
    case leftEarly(done: Int, planned: Int)
    /// Lineal: no se completó; van `consecutiveMisses` sesiones seguidas.
    case missedTarget(consecutiveMisses: Int)
    case deloadAfterMisses(consecutiveMisses: Int, fraction: Double)
    /// Lineal: faltaron `missingReps` reps por serie, en promedio; baja un paso sin esperar a fallar otra vez.
    case fellShort(missingReps: Double)
    /// Se completó, pero con lo de las últimas sesiones `weight` todavía no saldría con reserva.
    case notReady(weight: Double)
    /// Pasaron `days` días sin hacerlo: se regresa con menos peso.
    case comeback(days: Int, fraction: Double)
    /// Se completó, pero hace poco no salió con `weight`: se confirma una sesión más.
    case confirmBeforeRetry(weight: Double)
    /// SL: su semana ligera; después regresa a `previousWeight`.
    case lightWeek
    /// Sin datos de la última vez.
    case noHistory
    /// La subida pedida no existe con el equipo (ya es el peso máximo).
    case equipmentLimit
    /// En la sesión: el esfuerzo salió por encima de lo esperado.
    case effortAboveExpected(expectedRPE: Double, loggedRPE: Double)
    /// En la sesión: sobró mucho más de lo esperado.
    case effortBelowExpected(expectedRPE: Double, loggedRPE: Double)
    case effortAsExpected(expectedRPE: Double, loggedRPE: Double)
    /// 5/3/1: peso = Training Max × % de la semana del ciclo.
    case percentOfTrainingMax(trainingMax: Double, percent: Double, weekInCycle: Int, estimated: Bool)
    /// Por reserva: e1RM de la última sesión × % de la tabla para esas reps y ese RIR.
    case reserveTable(oneRepMax: Double, reps: Int, targetRIR: Double, percent: Double, loggedRIR: Double)
    /// Por reserva sin tabla (lastre sin peso corporal): la última sesión dejó `loggedRIR` contra `targetRIR`.
    case reserveStep(loggedRIR: Double, targetRIR: Double)
    /// Por reserva: no se registró el esfuerzo la última vez.
    case noEffortData
    /// El Training Max sube al cerrar el ciclo (el AMRAP llegó al mínimo) o se queda.
    case trainingMaxCycle(previous: Double, amrapReps: Int, minimum: Int)
}

/// Por qué: la regla, el dato de entrada y el resultado antes y después de redondear.
public struct ProgressionReason: Codable, Hashable, Sendable {
    public var rule: ProgressionRule?
    public var trigger: ProgressionTrigger
    /// Series de entrada (la última sesión o la serie recién hecha).
    public var input: [SetPerformance]
    /// Peso calculado antes de redondear a lo que existe.
    public var unroundedWeight: Double
    public var equipment: LoadEquipment
    /// La semana del programa era de descarga (o de prueba). Nil fuera de un programa.
    public var weekKind: ProgramWeekKind? = nil

    public init(rule: ProgressionRule?, trigger: ProgressionTrigger, input: [SetPerformance], unroundedWeight: Double,
                equipment: LoadEquipment, weekKind: ProgramWeekKind? = nil) {
        self.rule = rule
        self.trigger = trigger
        self.input = input
        self.unroundedWeight = unroundedWeight
        self.equipment = equipment
        self.weekKind = weekKind
    }
}

/// "Sube 2.5 kg", "igual", "+1 rep".
public struct ProgressionProposal: Codable, Hashable, Sendable {
    public var change: ProgressionChange
    public var previousWeight: Double
    public var weight: Double
    public var reps: Int
    public var reason: ProgressionReason
    /// Series ya armadas cuando la regla prescribe cada una (5/3/1: tres pesos distintos). Nil: todas iguales.
    public var prescribedSets: [SetSpec]? = nil

    /// Lo que se muestra como "sube 2 kg".
    public var delta: Double { LoadEquipment.clean(weight - previousWeight) }
}

public enum Progression {
    /// La propuesta para la próxima sesión, dada la regla y las sesiones pasadas (de la más vieja a la más reciente).
    public static func next(rule: ProgressionRule, history: [ExerciseOutcome], equipment: LoadEquipment = .free,
                            context: ProgressionContext = ProgressionContext()) -> ProgressionProposal {
        switch rule {
        case .percentOfTrainingMax(let weeks, _, _):
            return percent(rule: rule, weeks: weeks, history: history, equipment: equipment, context: context)
        case .reserve(let reps, let targetRIR, let increment):
            return reserve(rule: rule, reps: reps, targetRIR: targetRIR, increment: increment, history: history,
                           equipment: equipment, context: context)
        case .linear, .doubleProgression:
            break
        }
        guard let last = history.last, !last.sets.isEmpty else {
            let weight = history.last?.targetWeight ?? 0
            let reps = history.last?.targetReps ?? {
                if case .doubleProgression(let minReps, _, _) = rule { return minReps }
                return 0
            }()
            return ProgressionProposal(change: .hold, previousWeight: weight, weight: weight, reps: reps,
                                       reason: ProgressionReason(rule: rule, trigger: .noHistory, input: [],
                                                                 unroundedWeight: weight, equipment: equipment))
        }
        if let back = Readiness.comeback(rule: rule, last: last, equipment: equipment, context: context) { return back }
        let base = last.targetWeight
        func proposal(_ change: ProgressionChange, _ weight: Double, reps: Int, _ trigger: ProgressionTrigger, raw: Double) -> ProgressionProposal {
            ProgressionProposal(change: change, previousWeight: base, weight: weight, reps: reps,
                                reason: ProgressionReason(rule: rule, trigger: trigger, input: last.sets, unroundedWeight: raw, equipment: equipment))
        }
        if last.leftEarly {
            return proposal(.hold, base, reps: last.targetReps, .leftEarly(done: last.sets.count, planned: last.plannedSets), raw: base)
        }
        let strength = Readiness.strength(history, equipment: equipment, context: context)
        switch rule {
        case .linear(let increment, let failuresBeforeDeload, let fraction):
            if last.hitTarget {
                let raw = base + increment
                guard let up = increase(from: base, to: raw, equipment) else {
                    return proposal(.hold, base, reps: last.targetReps, .equipmentLimit, raw: raw)
                }
                let planned = min(last.targetReps, context.plannedReps ?? last.targetReps)
                // Completar no basta: con lo de tus últimas sesiones, ¿sale el de arriba?
                if let strength {
                    let most = context.plannedReps.map { min(last.targetReps + 1, max(last.targetReps, $0 + Readiness.extraReps)) } ?? last.targetReps
                    func best(_ options: [Readiness.Option]) -> Readiness.Option? {
                        Readiness.closest(options, to: Readiness.goal, from: base, strength: strength, equipment: equipment, context: context)
                    }
                    if best([.init(weight: base, reps: last.targetReps), .init(weight: up, reps: planned)])?.weight != up,
                       let best = best((last.targetReps...most).map { .init(weight: base, reps: $0) }) {
                        return proposal(best.reps > last.targetReps ? .addReps : .hold, base, reps: best.reps, .notReady(weight: up), raw: base)
                    }
                } else if let failed = Readiness.confirmFirst(history, at: base) {
                    return proposal(.hold, base, reps: last.targetReps, .confirmBeforeRetry(weight: failed), raw: base)
                }
                return proposal(.increase, up, reps: planned, .allSetsHitTarget(reps: last.targetReps), raw: raw)
            }
            let misses = history.reversed().prefix { !$0.hitTarget && abs($0.targetWeight - base) < 1e-9 }.filter { !$0.leftEarly }.count
            if misses >= failuresBeforeDeload {
                let raw = lighter(base, by: fraction)
                let down = decrease(from: base, to: raw, equipment)
                return proposal(.decrease, down, reps: last.targetReps,
                                .deloadAfterMisses(consecutiveMisses: misses, fraction: fraction), raw: raw)
            }
            if let short = Readiness.shortfall(last), short >= Readiness.stepBackShortfall {
                let down = decrease(from: base, to: base - increment, equipment)
                if down < base - 1e-9 {
                    return proposal(.decrease, down, reps: last.targetReps, .fellShort(missingReps: short), raw: base - increment)
                }
            }
            return proposal(.hold, base, reps: last.targetReps, .missedTarget(consecutiveMisses: misses), raw: base)
        case .doubleProgression(let minReps, let maxReps, let increment):
            let lowest = last.sets.map(\.reps).min() ?? 0
            if last.sets.count >= last.plannedSets, lowest >= maxReps {
                let raw = base + increment
                guard let up = increase(from: base, to: raw, equipment) else {
                    return proposal(.hold, base, reps: maxReps, .equipmentLimit, raw: raw)
                }
                return proposal(.increase, up, reps: minReps, .topOfRangeReached(maxReps: maxReps), raw: raw)
            }
            // Dos sesiones seguidas por debajo del mínimo: ese peso todavía no toca.
            let below = history.reversed().prefix { ($0.sets.map(\.reps).min() ?? 0) < minReps && abs($0.targetWeight - base) < 1e-9 }.count
            let short = last.sets.map { Double(max(0, minReps - $0.reps)) }.reduce(0, +) / Double(last.sets.count)
            if below >= 2 {
                let down = decrease(from: base, to: base - increment, equipment)
                if down < base - 1e-9 { return proposal(.decrease, down, reps: minReps, .fellShort(missingReps: short), raw: base - increment) }
            }
            let hit = lowest >= last.targetReps
            // Con lo de tus últimas sesiones, las reps que dejan la reserva buscada: nunca menos de las que ya salieron.
            if let strength {
                let most = hit ? maxReps : max(minReps, min(maxReps, last.targetReps))
                let least = hit ? min(most, max(minReps, last.targetReps)) : minReps
                var options = (least...most).map { Readiness.Option(weight: base, reps: $0) }
                let down = decrease(from: base, to: base - increment, equipment)
                if !hit, down < base - 1e-9, short >= Readiness.stepBackShortfall { options += (minReps...max(minReps, min(maxReps, last.targetReps))).map { .init(weight: down, reps: $0) } }
                if let best = Readiness.closest(options, to: Readiness.goal, from: base, strength: strength, equipment: equipment, context: context) {
                    if best.weight < base - 1e-9 {
                        return proposal(.decrease, best.weight, reps: best.reps, .fellShort(missingReps: short), raw: base - increment)
                    }
                    return proposal(best.reps > last.targetReps ? .addReps : .hold, base, reps: best.reps,
                                    .belowTopOfRange(lowestReps: lowest, maxReps: maxReps), raw: base)
                }
            }
            // Si no salieron las que tocaban, se piden las que sí; si no, una más.
            let reps = min(maxReps, max(minReps, hit ? lowest + 1 : lowest))
            return proposal(.addReps, base, reps: reps, .belowTopOfRange(lowestReps: lowest, maxReps: maxReps), raw: base)
        case .percentOfTrainingMax, .reserve:
            preconditionFailure("Se resuelven arriba")
        }
    }

    // MARK: 5/3/1

    /// Peso = TM × % de la semana del ciclo, redondeado a lo que existe. Sin TM, el 90 % del e1RM de la última vez.
    static func percent(rule: ProgressionRule, weeks: [PercentWeek], history: [ExerciseOutcome], equipment: LoadEquipment,
                        context: ProgressionContext) -> ProgressionProposal {
        let last = history.last
        let input = last?.sets ?? []
        let previous = last?.targetWeight ?? 0
        let estimated = context.trainingMax == nil
        let tm = context.trainingMax ?? OneRepMax.estimate(sets: input.map { EffortSet($0) })?.trainingMax ?? 0
        guard !weeks.isEmpty, tm > 0 else {
            return ProgressionProposal(change: .hold, previousWeight: previous, weight: previous, reps: last?.targetReps ?? 0,
                                       reason: ProgressionReason(rule: rule, trigger: .noHistory, input: input,
                                                                 unroundedWeight: previous, equipment: equipment))
        }
        let week = weeks[(max(1, context.weekInCycle) - 1) % weeks.count]
        let sets = week.sets.map { set in
            SetSpec(kind: set.amrap ? .amrap : .normal, weight: equipment.rounded(tm * set.percent), reps: set.reps)
        }
        let top = week.sets.max { $0.percent < $1.percent } ?? week.sets[0]
        let raw = tm * top.percent
        let weight = equipment.rounded(raw)
        let change: ProgressionChange = previous == 0 ? .hold : weight > previous + 1e-9 ? .increase : weight < previous - 1e-9 ? .decrease : .hold
        return ProgressionProposal(change: change, previousWeight: previous == 0 ? weight : previous, weight: weight, reps: top.reps,
                                   reason: ProgressionReason(rule: rule,
                                                             trigger: .percentOfTrainingMax(trainingMax: tm, percent: top.percent,
                                                                                            weekInCycle: context.weekInCycle,
                                                                                            estimated: estimated),
                                                             input: input, unroundedWeight: raw, equipment: equipment),
                                   prescribedSets: sets)
    }

    /// Al cerrar el ciclo: el TM sube `increment` si el AMRAP de la última semana pesada llegó al mínimo; si no, se queda.
    public static func nextTrainingMax(current: Double, rule: ProgressionRule, amrapReps: Int) -> (trainingMax: Double, trigger: ProgressionTrigger) {
        guard case .percentOfTrainingMax(_, let increment, let minimum) = rule else {
            return (current, .noHistory)
        }
        let trigger = ProgressionTrigger.trainingMaxCycle(previous: current, amrapReps: amrapReps, minimum: minimum)
        return (amrapReps >= minimum ? current + increment : current, trigger)
    }

    // MARK: Por reserva (RIR)

    static func reserve(rule: ProgressionRule, reps: Int, targetRIR: Double, increment: Double, history: [ExerciseOutcome],
                        equipment: LoadEquipment, context: ProgressionContext) -> ProgressionProposal {
        guard let last = history.last, !last.sets.isEmpty else {
            let weight = history.last?.targetWeight ?? 0
            return ProgressionProposal(change: .hold, previousWeight: weight, weight: weight, reps: reps,
                                       reason: ProgressionReason(rule: rule, trigger: .noHistory, input: [],
                                                                 unroundedWeight: weight, equipment: equipment))
        }
        if let back = Readiness.comeback(rule: rule, last: last, equipment: equipment, context: context) { return back }
        let base = last.targetWeight
        func make(_ change: ProgressionChange, _ weight: Double, _ trigger: ProgressionTrigger, raw: Double) -> ProgressionProposal {
            ProgressionProposal(change: change, previousWeight: base, weight: weight, reps: reps,
                                reason: ProgressionReason(rule: rule, trigger: trigger, input: last.sets, unroundedWeight: raw,
                                                          equipment: equipment))
        }
        if last.leftEarly { return make(.hold, base, .leftEarly(done: last.sets.count, planned: last.plannedSets), raw: base) }
        guard let loggedRIR = Readiness.loggedReserve(last, countingMisses: true) else {
            let up = increase(from: base, to: base + increment, equipment)
            // Esta vez no anotó su esfuerzo, pero las de antes sí dicen cuánto puede.
            if let up, last.hitTarget, last.targetReps >= reps, let strength = Readiness.strength(history, equipment: equipment, context: context) {
                let options = [base, up].map { Readiness.Option(weight: $0, reps: reps) }
                let best = Readiness.closest(options, to: max(0, targetRIR - Readiness.underreported), from: base, strength: strength,
                                             equipment: equipment, context: context)
                return best?.weight == up ? make(.increase, up, .allSetsHitTarget(reps: last.targetReps), raw: base + increment)
                    : make(.hold, base, .notReady(weight: up), raw: base)
            }
            // Sin esfuerzo no hay reserva que comparar, pero completar dos veces seguidas sí dice algo.
            let complete = history.reversed().prefix { $0.hitTarget && abs($0.targetWeight - base) < 1e-9 }.count
            guard let up, last.targetReps >= reps, complete >= Readiness.confirmations,
                  Readiness.failedAbove(base, history: history) == nil || complete > Readiness.confirmations else {
                return make(.hold, base, .noEffortData, raw: base)
            }
            return make(.increase, up, .allSetsHitTarget(reps: last.targetReps), raw: base + increment)
        }
        // Lastre sin peso corporal: la tabla no sirve; un paso arriba o abajo según el esfuerzo.
        if context.loadIsExtra, context.bodyweight == nil {
            let trigger = ProgressionTrigger.reserveStep(loggedRIR: loggedRIR, targetRIR: targetRIR)
            if loggedRIR >= targetRIR + 1 - 1e-9 {
                let raw = base + increment
                guard let up = increase(from: base, to: raw, equipment) else { return make(.hold, base, .equipmentLimit, raw: raw) }
                return make(.increase, up, trigger, raw: raw)
            }
            if loggedRIR <= targetRIR - 1 + 1e-9 {
                // Con tu peso se puede bajar a la ayuda de la máquina (peso negativo).
                let raw = context.loadIsExtra ? base - increment : max(0, base - increment)
                return make(.decrease, decrease(from: base, to: raw, equipment), trigger, raw: raw)
            }
            return make(.hold, base, trigger, raw: base)
        }
        // Con barra se anotan los discos; la cuenta va sobre la carga completa y al final se quita la barra.
        let offset = context.loadIsExtra ? (context.bodyweight ?? 0) : (equipment.barWeight ?? 0)
        guard let strength = Readiness.strength(history, equipment: equipment, context: context) else { return make(.hold, base, .noEffortData, raw: base) }
        let percent = OneRepMax.rtsPercentage(reps: reps, rpe: 10 - targetRIR) / 100
        let trigger = ProgressionTrigger.reserveTable(oneRepMax: strength - (context.loadIsExtra ? 0 : offset), reps: reps,
                                                      targetRIR: targetRIR, percent: percent, loggedRIR: loggedRIR)
        // Los pesos que existen, de 30 % abajo a lo más que se sube de una vez.
        let loaded = base + offset, highest = max(loaded * (1 + Readiness.largestIncrease) - offset, increase(from: base, to: base + increment, equipment) ?? base)
        var options = [Readiness.Option(weight: base, reps: reps)], candidate = loaded * 0.7 - offset
        if !context.loadIsExtra { candidate = max(0, candidate) }
        while candidate <= highest + increment, options.count < 400 {
            let weight = equipment.rounded(candidate)
            if weight <= highest + 1e-9, options.last?.weight != weight { options.append(.init(weight: weight, reps: reps)) }
            candidate += max(0.5, increment / 4)
        }
        // Las sesiones de antes suavizan la cuenta, pero nunca contradicen a la última: si no sobraron reps, no sube; si no
        // faltaron, no baja.
        if last.targetReps == reps {
            options.removeAll { ($0.weight > base + 1e-9 && loggedRIR <= targetRIR) || ($0.weight < base - 1e-9 && loggedRIR >= targetRIR) }
        }
        let goal = max(0, targetRIR - Readiness.underreported)
        let rounded = Readiness.closest(options, to: goal, from: base, change: Readiness.worthChangingByReserve, strength: strength, equipment: equipment, context: context)?.weight ?? base
        let raw = rounded
        if rounded > base + 1e-9 { return make(.increase, rounded, trigger, raw: raw) }
        if rounded < base - 1e-9 { return make(.decrease, rounded, trigger, raw: raw) }
        return make(.hold, base, trigger, raw: raw)
    }

    /// "El esfuerzo manda": si la serie salió 1.5 puntos o más por encima de lo esperado, la siguiente baja (≈5 %);
    /// si salió 1 punto arriba, se mantiene el peso que acabas de usar; si no, sigue lo planeado.
    public static func adjustNextSet(plannedWeight: Double, lastWeight: Double, reps: Int, expectedRPE: Double, loggedRPE: Double,
                                     increment: Double? = nil, equipment: LoadEquipment = .free) -> ProgressionProposal {
        let diff = loggedRPE - expectedRPE
        let input = [SetPerformance(weight: lastWeight, reps: reps)]
        func make(_ change: ProgressionChange, _ weight: Double, _ trigger: ProgressionTrigger, raw: Double) -> ProgressionProposal {
            ProgressionProposal(change: change, previousWeight: plannedWeight, weight: weight, reps: reps,
                                reason: ProgressionReason(rule: nil, trigger: trigger, input: input, unroundedWeight: raw, equipment: equipment))
        }
        // Sobró mucho: un paso arriba, solo si se da el salto.
        if diff <= -2, let increment, let up = increase(from: lastWeight, to: lastWeight + increment, equipment) {
            return make(.increase, up, .effortBelowExpected(expectedRPE: expectedRPE, loggedRPE: loggedRPE), raw: lastWeight + increment)
        }
        if diff >= 1.5 {
            let raw = lighter(lastWeight, by: 0.05)
            return make(.decrease, decrease(from: lastWeight, to: raw, equipment),
                        .effortAboveExpected(expectedRPE: expectedRPE, loggedRPE: loggedRPE), raw: raw)
        }
        if diff >= 1 {
            let weight = min(plannedWeight, lastWeight)
            return make(weight < plannedWeight ? .decrease : .hold, weight,
                        .effortAboveExpected(expectedRPE: expectedRPE, loggedRPE: loggedRPE), raw: weight)
        }
        return make(.hold, plannedWeight, .effortAsExpected(expectedRPE: expectedRPE, loggedRPE: loggedRPE), raw: plannedWeight)
    }

    /// Un peso `fraction` más ligero: 100 → 90 con 0.1. Con ayuda de la máquina (peso negativo), más ligero es más ayuda:
    /// −25 → −27.5, nunca −22.5 (que sería más difícil).
    public static func lighter(_ weight: Double, by fraction: Double) -> Double {
        weight - abs(weight) * fraction
    }

    // MARK: Redondeo

    /// Sube a lo que existe: lo más cercano a `raw`, pero siempre por encima de `current`. Nil si ya no hay más.
    static func increase(from current: Double, to raw: Double, _ equipment: LoadEquipment) -> Double? {
        // Una regla sin incremento (con tu puro peso) no sube, aunque el equipo tenga un paso más.
        guard raw > current + 1e-9 else { return nil }
        let rounded = equipment.rounded(raw, .nearest)
        if rounded > current + 1e-9 { return rounded }
        if equipment.isFree { return raw > current ? raw : nil }
        return equipment.next(above: current)
    }

    /// Baja a lo que existe: lo más cercano a `raw`, pero siempre por debajo de `current` (o igual si no hay nada abajo).
    static func decrease(from current: Double, to raw: Double, _ equipment: LoadEquipment) -> Double {
        let rounded = equipment.rounded(raw, .nearest)
        if rounded < current - 1e-9 { return rounded }
        return equipment.next(below: current) ?? current
    }
}

// MARK: Sustitutos

/// Datos para sugerir el peso de un ejercicio sustituto.
public struct SubstituteInput: Codable, Hashable, Sendable {
    public var targetReps: Int
    /// El peso que hoy tocaba en el ejercicio original.
    public var originalWeight: Double
    /// Series de trabajo de la última vez que hiciste el sustituto en este gimnasio. Vacío si nunca.
    public var substituteHistory: [SetPerformance]
    /// e1RM tuyos de ambos, si son de la misma familia (linaje).
    public var originalOneRepMax: Double?
    public var substituteOneRepMax: Double?
    /// Proporción curada sustituto ÷ original (por ejemplo, 0.35 para press inclinado con mancuernas contra banca).
    public var curatedRatio: Double?

    public init(targetReps: Int, originalWeight: Double, substituteHistory: [SetPerformance] = [],
                originalOneRepMax: Double? = nil, substituteOneRepMax: Double? = nil, curatedRatio: Double? = nil) {
        self.targetReps = targetReps
        self.originalWeight = originalWeight
        self.substituteHistory = substituteHistory
        self.originalOneRepMax = originalOneRepMax
        self.substituteOneRepMax = substituteOneRepMax
        self.curatedRatio = curatedRatio
    }
}

public enum SubstituteSource: Codable, Hashable, Sendable {
    /// "tu historial": la última serie de trabajo en este gimnasio.
    case ownHistory(last: SetPerformance)
    /// Proporción entre tus e1RM de la misma familia.
    case lineageRatio(ratio: Double)
    /// Tabla curada; "estimado: calibra en la primera serie".
    case curatedRatio(ratio: Double)
    /// Sin datos: "elige un peso cómodo".
    case noData
}

public struct SubstituteSuggestion: Codable, Hashable, Sendable {
    /// Nil sin datos.
    public var weight: Double?
    public var reps: Int
    public var source: SubstituteSource
    /// Estimado: se calibra en la primera serie.
    public var isEstimate: Bool
    public var unroundedWeight: Double?
}

public enum Substitute {
    /// Historial propio, luego linaje, luego tabla curada. Todo se redondea a lo que existe.
    /// - Parameter targetBar: con barra el peso que se anota son los discos: las proporciones van entre cargas totales
    /// (`originalWeight` y los 1RM ya con su barra) y al final se quita la barra del sustituto.
    public static func suggest(_ input: SubstituteInput, equipment: LoadEquipment = .free,
                               targetBar: Double = 0) -> SubstituteSuggestion {
        // Con tu peso, la última vez con ayuda (negativo) también es tu historial.
        if let last = input.substituteHistory.last, last.weight != 0 {
            return SubstituteSuggestion(weight: equipment.rounded(last.weight), reps: input.targetReps,
                                        source: .ownHistory(last: last), isEstimate: false, unroundedWeight: last.weight)
        }
        if let a = input.originalOneRepMax, let b = input.substituteOneRepMax, a > 0, b > 0 {
            let ratio = b / a
            let raw = max(0, input.originalWeight * ratio - targetBar)
            return SubstituteSuggestion(weight: equipment.rounded(raw), reps: input.targetReps,
                                        source: .lineageRatio(ratio: ratio), isEstimate: true, unroundedWeight: raw)
        }
        if let ratio = input.curatedRatio, ratio > 0 {
            let raw = max(0, input.originalWeight * ratio - targetBar)
            return SubstituteSuggestion(weight: equipment.rounded(raw), reps: input.targetReps,
                                        source: .curatedRatio(ratio: ratio), isEstimate: true, unroundedWeight: raw)
        }
        return SubstituteSuggestion(weight: nil, reps: input.targetReps, source: .noData, isEstimate: true, unroundedWeight: nil)
    }
}
