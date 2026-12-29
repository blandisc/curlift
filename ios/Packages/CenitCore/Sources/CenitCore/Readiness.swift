import Foundation

/// Qué tan lista está una persona para el siguiente peso, con lo que ya registró. Reglas, no un modelo: cada
/// una se explica en una frase y sus números salen del banco (docs/motor/banco.md), ajustados con unas personas
/// simuladas y calificados con otras.
enum Readiness {
    // MARK: Tu fuerza, con todas tus sesiones

    /// Cuánto pesa la última sesión en la cuenta: con todo, el peso persigue el ruido del día; con poco, llega tarde.
    static let newest = 0.35
    /// Reps en reserva que se buscan al sugerir, en promedio de las series y como la gente las anota (se cree que quedan
    /// menos de las que quedan: 2 de verdad se anotan como 1 y algo).
    static let goal = 1.1
    /// Por reserva, la meta la pone la persona: se le resta parte de lo que la gente anota de menos. Con todo (0.9) atina
    /// un punto más y falla tres más; no vale la pena.
    static let underreported = 0.6
    /// Cuánto mejor (en reps) tiene que quedar otro peso para cambiar el de la última vez.
    static let worthChanging = 0.4
    /// Lo mismo por reserva: ahí la persona pidió un esfuerzo exacto y espera que el peso lo siga.
    static let worthChangingByReserve = 0.2
    /// Sin ningún esfuerzo registrado en estas sesiones no hay cuenta; siguen las reglas de completar o no.
    static let effortWindow = 4
    /// Lo más que sube de una sesión a otra, sobre la carga completa.
    static let largestIncrease = 0.1
    /// Cuántas reps se pueden sumar sobre las de la rutina cuando el siguiente peso es un salto grande.
    static let extraReps = 4
    /// Reps que faltan por serie (promedio) para bajar un paso sin esperar a otro fallo.
    static let stepBackShortfall = 1.0

    /// El 1RM de la carga completa: cada sesión lo mueve un poco hacia lo que mostró. Una serie sin esfuerzo registrado que
    /// salió dice «al menos esto» (se supone 1 en reserva); una que no salió dice exactamente cuánto. Nil si no alcanza.
    static func strength(_ history: [ExerciseOutcome], equipment: LoadEquipment, context: ProgressionContext) -> Double? {
        let missed = (history.last.flatMap(shortfall) ?? 0) > 0
        guard missed || history.suffix(effortWindow).contains(where: { $0.rpes.contains { $0 != nil } }) else { return nil }
        var estimate: Double?
        for outcome in history.suffix(24) {
            var shown: [Double] = [], known = false
            for (set, rpe) in zip(outcome.sets, outcome.rpes) where set.reps > 0 {
                guard let load = total(set.weight, equipment, context), load > 0 else { return nil }
                let effort = rpe ?? (set.reps < outcome.targetReps ? 10 : nil)
                if effort != nil { known = true }
                shown.append(OneRepMax.value(.rts, weight: load, reps: set.reps, rpe: effort ?? 9))
            }
            guard !shown.isEmpty else { continue }
            let session = shown.reduce(0, +) / Double(shown.count)
            guard let before = estimate else { estimate = session; continue }
            estimate = known ? before + newest * (session - before) : max(before, session)
        }
        return estimate
    }

    /// Reps que se dejan al empezar un ejercicio con otras reps.
    static let startReserve = 2.0

    /// Con cuánto empezar un ejercicio que ya haces, pero con otras reps (sentadilla de 4 a 6 un día y de 6 a 8 otro): el
    /// peso con el que harías `reps` dejando `reserve`, según tu última vez. Redondea hacia abajo. Nil si no hay de dónde.
    static func startWeight(reps: Int, reserve: Double, from history: [ExerciseOutcome], equipment: LoadEquipment,
                            context: ProgressionContext) -> Double? {
        guard let last = history.last(where: { !$0.sets.isEmpty }) else { return nil }
        var shown: [Double] = []
        for (set, rpe) in zip(last.sets, last.rpes) where set.reps > 0 {
            guard let load = total(set.weight, equipment, context), load > 0 else { return nil }
            shown.append(OneRepMax.value(.rts, weight: load, reps: set.reps, rpe: rpe ?? (set.reps < last.targetReps ? 10 : 9)))
        }
        guard !shown.isEmpty, let empty = total(0, equipment, context) else { return nil }
        let strength = shown.reduce(0, +) / Double(shown.count)
        let raw = strength * OneRepMax.rtsPercentage(reps: reps, rpe: 10 - reserve) / 100 - empty
        guard raw > 0 else { return nil }
        let rounded = equipment.rounded(raw, .down)
        return rounded > 0 ? rounded : nil
    }

    /// Reps en reserva que dejaría ese peso, según esa fuerza.
    static func reserve(_ strength: Double, weight: Double, reps: Int, equipment: LoadEquipment, context: ProgressionContext) -> Double {
        guard let load = total(weight, equipment, context), load > 0, strength > 0 else { return 0 }
        let percent = load / strength * 100
        if percent >= 100 { return 1 - (percent - 100) / 3 - Double(reps) }
        var n = 1
        while n < 40, OneRepMax.rtsPercentage(reps: n + 1, rpe: 10) > percent { n += 1 }
        let high = OneRepMax.rtsPercentage(reps: n, rpe: 10), low = OneRepMax.rtsPercentage(reps: n + 1, rpe: 10)
        return Double(n) + (high - percent) / (high - low) - Double(reps)
    }

    struct Option { var weight: Double, reps: Int }

    /// La opción que deja las reps en reserva más cerca de `goal`. Cambiar de peso tiene que valer la pena.
    static func closest(_ options: [Option], to goal: Double, from base: Double, change: Double = worthChanging, strength: Double, equipment: LoadEquipment,
                        context: ProgressionContext) -> Option? {
        func distance(_ o: Option) -> Double {
            abs(reserve(strength, weight: o.weight, reps: o.reps, equipment: equipment, context: context) - goal)
                + (abs(o.weight - base) > 1e-9 ? change : 0)
        }
        return options.min { distance($0) < distance($1) }
    }

    // MARK: Sin esfuerzo registrado

    /// Sesiones hacia atrás en las que un fallo con el peso de arriba pide confirmar.
    static let retryWindow = 6
    /// Sesiones seguidas completas que confirman.
    static let confirmations = 2

    /// La carga completa: con barra se anotan los discos, pero el cuerpo levanta también la barra; con lastre, el cuerpo.
    static func total(_ weight: Double, _ equipment: LoadEquipment, _ context: ProgressionContext) -> Double? {
        if context.loadIsExtra { return context.bodyweight.map { $0 + weight } }
        return weight + (equipment.barWeight ?? 0)
    }

    /// Reps en reserva registradas, en promedio. Nil sin esfuerzo. Con `countingMisses`, una serie que no salió cuenta
    /// como 0 en reserva aunque no se haya registrado.
    static func loggedReserve(_ outcome: ExerciseOutcome, countingMisses: Bool = false) -> Double? {
        let logged = zip(outcome.sets, outcome.rpes).compactMap { set, rpe -> Double? in
            let over = Double(set.reps - outcome.targetReps)
            if countingMisses { return rpe.map { 10 - $0 } ?? (over < 0 ? 0 : nil) }
            return rpe.map { over + 10 - $0 }
        }
        return logged.isEmpty ? nil : logged.reduce(0, +) / Double(logged.count)
    }

    /// Reps que faltaron por serie, en promedio. Nil si se completó o si solo faltaron series (se fue antes, no falló).
    static func shortfall(_ outcome: ExerciseOutcome) -> Double? {
        let missing = outcome.sets.map { max(0, outcome.targetReps - $0.reps) }.reduce(0, +)
        return missing > 0 ? Double(missing) / Double(outcome.sets.count) : nil
    }

    /// Hace poco no salió con más peso: se confirma antes de volver a intentarlo. Nil si toca subir.
    static func confirmFirst(_ history: [ExerciseOutcome], at weight: Double) -> Double? {
        guard let failed = failedAbove(weight, history: history) else { return nil }
        let complete = history.reversed().prefix { $0.hitTarget && abs($0.targetWeight - weight) < 1e-9 }.count
        return complete < confirmations ? failed.targetWeight : nil
    }

    /// La última vez reciente que no salió con más peso que este.
    static func failedAbove(_ weight: Double, history: [ExerciseOutcome]) -> ExerciseOutcome? {
        history.suffix(retryWindow).last { !$0.hitTarget && !$0.leftEarly && $0.targetWeight > weight + 1e-9 }
    }

    // MARK: Pausa larga

    /// La fuerza aguanta unas 3 semanas sin entrenar y después baja (PubMed 23529287).
    static let comebackDays = 21
    static let comebackPerWeek = 0.02
    static let largestComeback = 0.15

    static func comeback(rule: ProgressionRule, last: ExerciseOutcome, equipment: LoadEquipment, context: ProgressionContext) -> ProgressionProposal? {
        guard let now = context.now, let date = last.date, last.targetWeight > 0 else { return nil }
        let days = Int(now.timeIntervalSince(date) / 86_400)
        guard days > comebackDays else { return nil }
        let fraction = min(largestComeback, comebackPerWeek * Double(days - comebackDays + 7) / 7)
        let load = total(last.targetWeight, equipment, context) ?? last.targetWeight
        let raw = last.targetWeight - load * fraction
        let down = Progression.decrease(from: last.targetWeight, to: raw, equipment)
        let reps: Int = switch rule {
        case .doubleProgression(let minReps, _, _): minReps
        case .reserve(let reps, _, _): reps
        default: min(last.targetReps, context.plannedReps ?? last.targetReps)
        }
        let shown = (Double(max(0, last.targetWeight - down)) / last.targetWeight * 100).rounded() / 100
        return ProgressionProposal(change: down < last.targetWeight ? .decrease : .hold, previousWeight: last.targetWeight, weight: down, reps: reps,
                                   reason: ProgressionReason(rule: rule, trigger: .comeback(days: days, fraction: shown), input: last.sets,
                                                             unroundedWeight: raw, equipment: equipment))
    }
}

