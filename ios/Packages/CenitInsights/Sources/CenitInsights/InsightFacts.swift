import Foundation
import CenitCore

/// Los datos que ve el modelo, en el idioma del contexto: lo que CenitCore ya decidió, con los mismos números que la
/// plantilla. La revisión (`InsightGuard`) solo deja pasar números que estén aquí.
public enum InsightFacts {
    public static func progression(_ input: ProgressionInsightInput, _ c: InsightContext) -> [String] {
        let es = c.language == .es
        let p = input.proposal
        let bw = input.isBodyweight
        var lines = [es ? "Ejercicio: \(input.exercise)" : "Exercise: \(input.exercise)"]
        if !p.reason.input.isEmpty {
            let sets = p.reason.input.map { InsightFormat.performance($0, c, bodyweight: bw) }.joined(separator: ", ")
            lines.append(es ? "Series de la vez pasada: \(sets)" : "Sets last time: \(sets)")
        } else if let last = input.lastTime {
            lines.append(es ? "Mejor serie de la vez pasada: \(InsightFormat.performance(last, c, bodyweight: bw))"
                : "Best set last time: \(InsightFormat.performance(last, c, bodyweight: bw))")
        }
        let weight = InsightFormat.mass(p.weight, c, sign: bw), before = InsightFormat.mass(p.previousWeight, c, sign: bw)
        let delta = InsightFormat.mass(abs(p.delta), c)
        let decision: String = switch p.change {
        case .increase: es ? "sube \(delta), de \(before) a \(weight), \(p.reps) reps" : "add \(delta), from \(before) to \(weight), \(p.reps) reps"
        case .decrease: es ? "baja \(delta), de \(before) a \(weight), \(p.reps) reps" : "drop \(delta), from \(before) to \(weight), \(p.reps) reps"
        case .hold: es ? "se queda en \(weight), \(p.reps) reps" : "stays at \(weight), \(p.reps) reps"
        case .addReps: es ? "mismo peso (\(weight)), \(p.reps) reps" : "same weight (\(weight)), \(p.reps) reps"
        }
        lines.append(es ? "Decisión de la app (no se cambia): \(decision)" : "The app's decision (do not change it): \(decision)")
        if let rule = p.reason.rule { lines.append(es ? "Regla: \(ruleName(rule, c))" : "Rule: \(ruleName(rule, c))") }
        return lines
    }

    static func ruleName(_ rule: ProgressionRule, _ c: InsightContext) -> String {
        let es = c.language == .es
        switch rule {
        case .linear(let increment, _, _):
            return es ? "lineal, sube \(InsightFormat.mass(increment, c)) al completar todo" : "linear, add \(InsightFormat.mass(increment, c)) when every set is done"
        case .doubleProgression(let minReps, let maxReps, let increment):
            return es ? "doble progresión de \(minReps) a \(maxReps) reps, sube \(InsightFormat.mass(increment, c))"
                : "double progression from \(minReps) to \(maxReps) reps, add \(InsightFormat.mass(increment, c))"
        case .percentOfTrainingMax: return es ? "porcentaje del Training Max (5/3/1)" : "percent of Training Max (5/3/1)"
        case .reserve(let reps, let targetRIR, _):
            let rir = targetRIR.formatted(.number.precision(.fractionLength(0...1)).locale(c.locale))
            return es ? "por reserva: \(reps) reps dejando \(rir) en reserva" : "by reserve: \(reps) reps leaving \(rir) in reserve"
        }
    }

    public static func workoutSummary(_ input: WorkoutInsightInput, _ c: InsightContext) -> [String] {
        let es = c.language == .es
        let s = input.summary
        let minutes = Int((s.duration / 60).rounded())
        var lines = [
            es ? "Rutina: \(s.routineName)" : "Routine: \(s.routineName)",
            es ? "Duración: \(minutes) min" : "Duration: \(minutes) min",
            es ? "Series hechas: \(s.workingSetsDone) de \(s.workingSetsPlanned)" : "Sets done: \(s.workingSetsDone) of \(s.workingSetsPlanned)",
            es ? "Levantado: \(InsightFormat.volume(s.volume, c))" : "Lifted: \(InsightFormat.volume(s.volume, c))",
        ]
        if s.endedEarly { lines.append(es ? "Terminó antes de tiempo" : "Ended early") }
        for record in s.highlights {
            lines.append(es ? "Récord en \(record.name): \(InsightFormat.performance(record.performance, c)) (antes \(InsightFormat.performance(record.previous, c)))"
                : "Record on \(record.name): \(InsightFormat.performance(record.performance, c)) (before \(InsightFormat.performance(record.previous, c)))")
        }
        if let previous = input.previous {
            let pm = Int((previous.duration / 60).rounded())
            lines.append(es ? "La vez pasada: \(pm) min, \(previous.workingSetsDone) series, \(InsightFormat.volume(previous.volume, c))"
                : "Last time: \(pm) min, \(previous.workingSetsDone) sets, \(InsightFormat.volume(previous.volume, c))")
            if previous.volume > 0 {
                let change = (s.volume - previous.volume) / previous.volume
                lines.append(es ? "Cambio en lo levantado: \(InsightFormat.percent(change, c))" : "Change in volume: \(InsightFormat.percent(change, c))")
            }
        }
        return lines
    }

    public static func stagnation(_ input: StagnationInsightInput, _ c: InsightContext) -> [String] {
        let es = c.language == .es
        let s = input.stagnation
        return [
            es ? "Ejercicio: \(input.exercise)" : "Exercise: \(input.exercise)",
            es ? "Sesiones seguidas sin mejorar: \(s.sessions)" : "Sessions in a row without improving: \(s.sessions)",
            es ? "Mejor serie a superar: \(InsightFormat.performance(s.best, c, bodyweight: input.isBodyweight))"
                : "Best set to beat: \(InsightFormat.performance(s.best, c, bodyweight: input.isBodyweight))",
            es ? "Última sesión: \(InsightFormat.performance(s.lastTop, c, bodyweight: input.isBodyweight))"
                : "Last session: \(InsightFormat.performance(s.lastTop, c, bodyweight: input.isBodyweight))",
        ]
    }

    public static func alternatives(_ input: AlternativesInsightInput, _ c: InsightContext) -> [String] {
        let es = c.language == .es
        var lines = [es ? "Ejercicio a cambiar: \(input.original)" : "Exercise to replace: \(input.original)",
                     es ? "Motivo: \(reason(input.reason, es: es))" : "Reason: \(reason(input.reason, es: es))"]
        for candidate in input.candidates {
            var parts = [candidate.name]
            if !candidate.equipment.isEmpty { parts.append(candidate.equipment) }
            if let kind = candidate.kind { parts.append(equipment(kind, es: es)) }
            parts.append(candidate.sessions > 0 ? (es ? "lo has hecho \(candidate.sessions) veces" : "done \(candidate.sessions) times")
                : (es ? "nunca lo has hecho" : "never done"))
            lines.append("- " + parts.joined(separator: " · "))
        }
        return lines
    }

    public static func notes(_ input: NotesInsightInput, _ c: InsightContext) -> [String] {
        let es = c.language == .es
        var lines = [es ? "Ejercicio: \(input.exercise)" : "Exercise: \(input.exercise)"]
        if let kind = input.kind { lines.append(es ? "Equipo: \(equipment(kind, es: es))" : "Equipment: \(equipment(kind, es: es))") }
        if let set = input.lastSet {
            var text = InsightFormat.performance(SetPerformance(weight: set.weight, reps: set.reps), c)
            if let target = set.targetReps { text += es ? " (tocaban \(target) reps)" : " (target \(target) reps)" }
            if let rpe = set.rpe { text += " RPE \(rpe.formatted(.number.precision(.fractionLength(0...1)).locale(c.locale)))" }
            lines.append(es ? "Última serie: \(text)" : "Last set: \(text)")
        } else {
            lines.append(es ? "Todavía no hace series hoy" : "No sets yet today")
        }
        return lines
    }

    static func reason(_ reason: ReplaceReason, es: Bool) -> String {
        switch reason {
        case .busy: es ? "la estación está ocupada; busca otra estación o equipo" : "the station is taken; look for another station or equipment"
        case .bored: es ? "le aburre; busca una variante que haya hecho poco" : "bored of it; look for a variation done rarely"
        case .discomfort: es ? "le molesta; busca un recorrido guiado (máquina o polea)" : "it hurts; look for a guided path (machine or cable)"
        case .noEquipment: es ? "no hay equipo; busca peso corporal o mancuernas" : "no equipment; look for bodyweight or dumbbells"
        }
    }

    static func equipment(_ kind: InsightEquipment, es: Bool) -> String {
        switch kind {
        case .barbell: es ? "barra" : "barbell"
        case .dumbbells: es ? "mancuernas" : "dumbbells"
        case .cable: es ? "polea" : "cable"
        case .machine: es ? "máquina" : "machine"
        case .bodyweight: es ? "peso corporal" : "bodyweight"
        }
    }
}
