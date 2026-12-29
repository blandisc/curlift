import Foundation
import CenitCore

/// Plantillas deterministas, en español e inglés. Siempre están (sin modelo, sin Apple Intelligence, en las demos y en
/// las pruebas) y ya dicen algo útil: son lo primero que se ve y lo que queda si el modelo falla o se pasa de la raya.
///
/// Los textos viven aquí y no en el catálogo de la app porque el modelo recibe la plantilla del mismo idioma como base,
/// y las pruebas piden cada texto en los dos idiomas sin cambiar el idioma del proceso.
public struct TemplateInsights: InsightsProvider {
    public init() {}

    public var source: InsightSource { .template }

    public func progression(_ input: ProgressionInsightInput, context: InsightContext) async -> String? {
        progressionText(input, context: context)
    }

    public func workoutSummary(_ input: WorkoutInsightInput, context: InsightContext) async -> String? {
        workoutSummaryText(input, context: context)
    }

    public func stagnation(_ input: StagnationInsightInput, context: InsightContext) async -> String? {
        stagnationText(input, context: context)
    }

    public func alternatives(_ input: AlternativesInsightInput, context: InsightContext) async -> [String]? {
        alternativeKeys(input)
    }

    public func quickNotes(_ input: NotesInsightInput, context: InsightContext) async -> [String]? {
        quickNotesList(input, context: context)
    }

    // MARK: - Subida o mantener

    /// "Hiciste 3 × 10 con 32 kg: toca subir 2 kg."
    public func progressionText(_ input: ProgressionInsightInput, context c: InsightContext) -> String {
        let p = input.proposal
        let es = c.language == .es
        let bw = input.isBodyweight
        let weight = InsightFormat.mass(p.weight, c, sign: bw)
        let before = InsightFormat.mass(p.previousWeight, c, sign: bw)
        let delta = InsightFormat.mass(abs(p.delta), c)
        let sets = p.reason.input.count
        func rir(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...1)).locale(c.locale)) }

        let sentence: String
        switch (p.change, p.reason.trigger) {
        case (_, .lightWeek):
            sentence = es ? "Semana ligera: \(weight) y una serie menos. Después regresas a \(before)."
                : "Light week: \(weight) and one fewer set. Then you go back to \(before)."
        case (.increase, .allSetsHitTarget(let reps)):
            sentence = sets > 0
                ? (es ? "Hiciste \(sets) × \(reps) con \(before): toca subir \(delta)." : "You did \(sets) × \(reps) at \(before): time to add \(delta).")
                : (es ? "Completaste todas las series: toca subir \(delta)." : "You completed every set: time to add \(delta).")
        case (.increase, .topOfRangeReached(let maxReps)):
            sentence = es ? "Llegaste a \(maxReps) reps en todas las series con \(before): sube \(delta) y vuelve a \(p.reps) reps."
                : "You reached \(maxReps) reps on every set at \(before): add \(delta) and go back to \(p.reps) reps."
        case (_, .percentOfTrainingMax(let tm, let percent, let week, let estimated)):
            let pct = InsightFormat.percent(percent, c), max = InsightFormat.mass(tm, c)
            sentence = es
                ? "Semana \(week) del ciclo: el \(pct) de tu Training Max de \(max) da \(weight)." + (estimated ? " El Training Max salió de tu última sesión." : "")
                : "Week \(week) of the cycle: \(pct) of your \(max) Training Max is \(weight)." + (estimated ? " The Training Max came from your last session." : "")
        case (.increase, .reserveTable(_, _, let target, _, let logged)):
            sentence = es ? "La vez pasada te quedaron \(rir(logged)) reps en reserva y la meta es \(rir(target)): sube a \(weight)."
                : "Last time you had \(rir(logged)) reps in reserve and the goal is \(rir(target)): go up to \(weight)."
        case (.decrease, .reserveTable(_, _, let target, _, let logged)):
            sentence = es ? "La vez pasada te quedaron \(rir(logged)) reps en reserva y la meta es \(rir(target)): baja a \(weight)."
                : "Last time you had \(rir(logged)) reps in reserve and the goal is \(rir(target)): go down to \(weight)."
        case (.increase, .reserveStep(let logged, let target)):
            sentence = es ? "La vez pasada te quedaron \(rir(logged)) reps en reserva y la meta es \(rir(target)): toca subir \(delta)."
                : "Last time you had \(rir(logged)) reps in reserve and the goal is \(rir(target)): time to add \(delta)."
        case (.decrease, .reserveStep(let logged, let target)):
            sentence = es ? "La vez pasada te quedaron \(rir(logged)) reps en reserva y la meta es \(rir(target)): baja \(delta)."
                : "Last time you had \(rir(logged)) reps in reserve and the goal is \(rir(target)): drop \(delta)."
        case (_, .comeback(let days, _)):
            sentence = es ? "Llevas \(days) días sin hacerlo: regresa con \(weight) y retoma desde ahí."
                : "It's been \(days) days: come back with \(weight) and build up from there."
        case (_, .leftEarly(let done, let planned)):
            sentence = es ? "La vez pasada hiciste \(done) de \(planned) series: repite \(weight)."
                : "Last time you did \(done) of \(planned) sets: repeat \(weight)."
        case (_, .fellShort):
            sentence = es ? "La vez pasada faltaron reps con \(before): baja a \(weight) y vuelve a subir desde ahí."
                : "Last time you came up short at \(before): go down to \(weight) and build back up from there."
        case (_, .confirmBeforeRetry(let failed)):
            let heavier = InsightFormat.mass(failed, c, sign: bw)
            sentence = es ? "Hace poco no salieron todas las reps con \(heavier): repite \(weight) una sesión más antes de volver a intentarlo."
                : "You recently came up short at \(heavier): repeat \(weight) for one more session before trying it again."
        case (.addReps, .notReady(let next)):
            let heavier = InsightFormat.mass(next, c, sign: bw)
            sentence = es ? "Por tus últimas sesiones, \(heavier) todavía saldría muy justo: antes haz \(p.reps) reps con \(weight)."
                : "Going by your recent sessions, \(heavier) would still be too tight: get \(p.reps) reps at \(weight) first."
        case (_, .notReady(let next)):
            let heavier = InsightFormat.mass(next, c, sign: bw)
            sentence = es ? "Por tus últimas sesiones, \(heavier) todavía saldría muy justo: repite \(weight)."
                : "Going by your recent sessions, \(heavier) would still be too tight: repeat \(weight)."
        case (.increase, _):
            sentence = es ? "Toca subir \(delta): pasas de \(before) a \(weight)." : "Time to add \(delta): from \(before) to \(weight)."

        case (.hold, .missedTarget(let misses)):
            sentence = misses <= 1
                ? (es ? "La vez pasada no completaste todas las series de \(p.reps) con \(weight): repite el peso hasta lograrlo."
                    : "Last time you didn't finish every set of \(p.reps) at \(weight): repeat the weight until you do.")
                : (es ? "Van \(misses) sesiones sin completar las series de \(p.reps) con \(weight): repite el peso hasta lograrlo."
                    : "\(misses) sessions in a row without finishing the sets of \(p.reps) at \(weight): repeat the weight until you do.")
        case (.hold, .equipmentLimit):
            sentence = es ? "Con tu equipo no hay un peso más arriba de \(weight): se queda igual."
                : "Your equipment has nothing heavier than \(weight): it stays the same."
        case (.hold, .noEffortData):
            sentence = es ? "No registraste qué tan dura fue la vez pasada: se queda en \(weight)."
                : "You didn't log how hard it was last time: it stays at \(weight)."
        case (.hold, .reserveTable(_, _, let target, _, let logged)) where abs(logged - target) >= 0.5:
            sentence = es ? "Te quedaron \(rir(logged)) reps en reserva y la meta es \(rir(target)), pero tus sesiones anteriores apuntan a este peso: se queda en \(weight)."
                : "You had \(rir(logged)) reps in reserve and the goal is \(rir(target)), but your earlier sessions point to this weight: it stays at \(weight)."
        case (.hold, .belowTopOfRange):
            sentence = es ? "Por tus últimas sesiones, más reps saldrían muy justas: haz \(p.reps) con \(weight)."
                : "Going by your recent sessions, more reps would be too tight: do \(p.reps) at \(weight)."
        case (.hold, .reserveTable(_, _, let target, _, let logged)), (.hold, .reserveStep(let logged, let target)):
            sentence = es ? "Te quedaron \(rir(logged)) reps en reserva y la meta es \(rir(target)): se queda en \(weight)."
                : "You had \(rir(logged)) reps in reserve and the goal is \(rir(target)): it stays at \(weight)."
        case (.hold, .effortAsExpected):
            sentence = es ? "Salió como se esperaba: sigue con \(weight)." : "It went as expected: stay at \(weight)."
        case (.hold, .effortAboveExpected), (.decrease, .effortAboveExpected):
            sentence = es ? "La serie salió más dura de lo esperado: la siguiente va con \(weight)."
                : "That set was harder than expected: the next one is \(weight)."
        case (.hold, .noHistory):
            sentence = es ? "Todavía no hay datos de la vez pasada: se queda en \(weight)." : "There's no data from last time yet: it stays at \(weight)."
        case (.hold, _):
            sentence = es ? "Se queda en \(weight)." : "It stays at \(weight)."

        case (.decrease, .deloadAfterMisses(let misses, let fraction)):
            let pct = InsightFormat.percent(fraction, c)
            sentence = es ? "Van \(misses) sesiones sin completar las series con \(before): baja \(pct) a \(weight) y vuelve a subir desde ahí."
                : "\(misses) sessions without finishing the sets at \(before): drop \(pct) to \(weight) and build back up from there."
        case (.decrease, _):
            sentence = es ? "Baja \(delta): de \(before) a \(weight)." : "Drop \(delta): from \(before) to \(weight)."

        case (.addReps, .belowTopOfRange(let lowest, let maxReps)):
            sentence = es ? "Tu serie más floja fue de \(lowest) reps: con \(weight) busca \(p.reps); cuando llegues a \(maxReps) en todas, sube el peso."
                : "Your weakest set was \(lowest) reps: at \(weight) aim for \(p.reps); once every set hits \(maxReps), add weight."
        case (.addReps, _):
            sentence = es ? "Mismo peso, una rep más: \(p.reps) reps con \(weight)." : "Same weight, one more rep: \(p.reps) reps at \(weight)."
        }
        switch p.reason.weekKind {
        case .deload?: return (es ? "Semana de descarga. " : "Deload week. ") + sentence
        case .test?: return (es ? "Semana de prueba. " : "Test week. ") + sentence
        default: return sentence
        }
    }

    // MARK: - Cómo sube (la regla)

    /// "Cuando hagas 10 en todas las series y te sobren reps, sube 2 kg y vuelve a 8. Con mancuernas de 2 en 2."
    public func ruleText(_ input: RuleInsightInput, context c: InsightContext) -> String {
        let es = c.language == .es
        var sentences: [String] = []
        switch input.rule {
        case nil:
            sentences.append(es ? "Sin regla: Curlift te recuerda la vez pasada y tú eliges el peso."
                : "No rule: Curlift reminds you of last time and you pick the weight.")
        case .linear(let increment, let failures, let fraction)?:
            let delta = InsightFormat.mass(increment, c)
            let pct = InsightFormat.percent(fraction, c)
            sentences.append(es ? "Cuando completes todas las series y te sobren reps, sube \(delta)."
                : "When you complete all your sets with reps to spare, add \(delta).")
            sentences.append(es ? "Si fallas \(failures) veces seguidas, baja \(pct) y vuelve a subir."
                : "If you miss \(failures) times in a row, drop \(pct) and build back up.")
        case .doubleProgression(let minReps, let maxReps, let increment)?:
            let delta = InsightFormat.mass(increment, c)
            sentences.append(es ? "Cuando hagas \(maxReps) en todas las series y te sobren reps, sube \(delta) y vuelve a \(minReps)."
                : "When you hit \(maxReps) on every set with reps to spare, add \(delta) and go back to \(minReps).")
        case .percentOfTrainingMax(let weeks, _, _)?:
            let tops = weeks.filter { week in week.sets.contains(where: \.amrap) }.map { InsightFormat.percent($0.topPercent, c) }
            let list = tops.formatted(.list(type: .and).locale(c.locale))
            if let tm = input.trainingMax, tm > 0 {
                let max = InsightFormat.mass(tm, c)
                sentences.append(es ? "Cada semana usa un porcentaje de tu Training Max de \(max): \(list), y una de descarga."
                    : "Each week uses a percentage of your \(max) Training Max: \(list), plus a deload week.")
            } else {
                sentences.append(es ? "Cada semana usa un porcentaje de tu Training Max: \(list), y una de descarga."
                    : "Each week uses a percentage of your Training Max: \(list), plus a deload week.")
            }
            sentences.append(es ? "La última serie es a todas las reps que salgan." : "The last set is for as many reps as you can.")
        case .reserve(let reps, let targetRIR, _)?:
            let rir = targetRIR.formatted(.number.precision(.fractionLength(0...1)).locale(c.locale))
            sentences.append(es ? "Busca \(reps) reps dejando \(rir) en reserva. Si te sobran más, sube; si te sobran menos, baja."
                : "Aim for \(reps) reps with \(rir) left in reserve. If you have more left, add weight; if fewer, drop it.")
        }
        if input.rule != nil, let step = input.step, step > 0, let equipment = input.equipment {
            let n = InsightFormat.number(step, c)
            switch equipment {
            case .dumbbells: sentences.append(es ? "Con mancuernas de \(n) en \(n)." : "With dumbbells, \(n) at a time.")
            case .barbell: sentences.append(es ? "Con barra, de \(n) en \(n)." : "With a barbell, \(n) at a time.")
            case .cable: sentences.append(es ? "En la polea, de \(n) en \(n)." : "On the cable, \(n) at a time.")
            case .machine: sentences.append(es ? "En la máquina, de \(n) en \(n)." : "On the machine, \(n) at a time.")
            case .bodyweight: sentences.append(es ? "Con lastre, de \(n) en \(n)." : "With added weight, \(n) at a time.")
            }
        }
        return sentences.joined(separator: " ")
    }

    // MARK: - Resumen del Fin

    /// "Levantaste 6 % más que la vez pasada." (o lo mismo, o el total): la comparación sola, para su propio renglón en el
    /// Fin cuando los récords ya van en lista.
    public func volumeSentence(_ input: WorkoutInsightInput, context c: InsightContext) -> String? {
        let s = input.summary
        let es = c.language == .es
        if let previous = input.previous, previous.volume > 0, s.volume > 0 {
            let change = (s.volume - previous.volume) / previous.volume
            let pct = InsightFormat.percent(abs(change), c)
            if change >= Self.sameVolume {
                return (es ? "Levantaste \(pct) más que la vez pasada." : "You lifted \(pct) more than last time.")
            } else if change <= -Self.sameVolume {
                return (es ? "Levantaste \(pct) menos que la vez pasada." : "You lifted \(pct) less than last time.")
            } else {
                return (es ? "Levantaste lo mismo que la vez pasada: \(InsightFormat.volume(s.volume, c))."
                    : "You lifted the same as last time: \(InsightFormat.volume(s.volume, c)).")
            }
        }
        if s.volume > 0 {
            return (es ? "Levantaste \(InsightFormat.volume(s.volume, c)) en total." : "You lifted \(InsightFormat.volume(s.volume, c)) in total.")
        }
        return nil
    }

    /// "Rompiste 2 récords: press banca y press inclinado. Levantaste 6 % más que la vez pasada."
    public func workoutSummaryText(_ input: WorkoutInsightInput, context c: InsightContext) -> String {
        let s = input.summary
        let es = c.language == .es
        let minutes = Int((s.duration / 60).rounded())
        var sentences: [String] = []
        switch s.highlights.count {
        case 0:
            if s.endedEarly {
                sentences.append(es ? "Hiciste \(s.workingSetsDone) de \(s.workingSetsPlanned) series: lo hecho cuenta."
                    : "You did \(s.workingSetsDone) of \(s.workingSetsPlanned) sets: what you did counts.")
            } else {
                sentences.append(es ? "Hiciste las \(s.workingSetsDone) series en \(minutes) min." : "You did all \(s.workingSetsDone) sets in \(minutes) min.")
            }
        case 1:
            let record = s.highlights[0]
            let name = InsightFormat.lowercased(record.name, c)
            sentences.append(es ? "Récord en \(name): \(InsightFormat.performance(record.performance, c))."
                : "New record on \(name): \(InsightFormat.performance(record.performance, c)).")
        default:
            let names = s.highlights.map { InsightFormat.lowercased($0.name, c) }.formatted(.list(type: .and).locale(c.locale))
            sentences.append(es ? "Rompiste \(s.highlights.count) récords: \(names)." : "You set \(s.highlights.count) records: \(names).")
        }
        if s.endedEarly, !s.highlights.isEmpty {
            sentences.append(es ? "Hiciste \(s.workingSetsDone) de \(s.workingSetsPlanned) series." : "You did \(s.workingSetsDone) of \(s.workingSetsPlanned) sets.")
        } else if let volume = volumeSentence(input, context: c) {
            sentences.append(volume)
        }
        return sentences.prefix(2).joined(separator: " ")
    }

    /// Menos de 3 % de diferencia es "lo mismo".
    static let sameVolume = 0.03

    // MARK: - Estancamiento

    /// "Press banca lleva 3 sesiones sin pasar de 100 × 6. Prueba una semana un poco más ligera o cambia de variante."
    public func stagnationText(_ input: StagnationInsightInput, context c: InsightContext) -> String {
        let s = input.stagnation
        let name = InsightFormat.capitalized(input.exercise, c)
        let best = s.best.weight > 0 || input.isBodyweight
            ? InsightFormat.performance(s.best, c, bodyweight: input.isBodyweight)
            : (c.language == .es ? "\(s.best.reps) reps" : "\(s.best.reps) reps")
        return c.language == .es
            ? "\(name) lleva \(s.sessions) sesiones sin pasar de \(best). Prueba una semana un poco más ligera o cambia de variante."
            : "\(name) hasn't gone past \(best) in \(s.sessions) sessions. Try a slightly lighter week or switch variations."
    }

    // MARK: - Reemplazar

    /// El orden determinista tal cual (ya viene ordenado por motivo).
    public func alternativeKeys(_ input: AlternativesInsightInput) -> [String] {
        Array(input.candidates.prefix(input.limit).map(\.key))
    }

    // MARK: - Notas rápidas

    /// Lo que pasó en la serie primero, luego la articulación y el equipo, y al final las de siempre.
    public func quickNotesList(_ input: NotesInsightInput, context c: InsightContext) -> [String] {
        let es = c.language == .es
        var notes: [String] = []
        if let set = input.lastSet {
            if let target = set.targetReps, set.reps < target {
                notes.append(es ? "Me faltaron reps" : "Came up short on reps")
            } else if let rpe = set.rpe, rpe >= 9.5 {
                notes.append(es ? "Llegué al límite" : "Hit my limit")
            } else if (set.rpe.map { $0 <= 6.5 } ?? false) || (set.targetReps.map { set.reps >= $0 + 2 } ?? false) {
                notes.append(es ? "Muy fácil, subir la próxima" : "Too easy, go up next time")
            }
        }
        if let joint = input.joint { notes.append(Self.discomfort(joint, es: es)) }
        switch input.kind {
        case .machine?: notes.append(es ? "La máquina estaba ocupada" : "The machine was taken")
        case .cable?: notes.append(es ? "La polea estaba ocupada" : "The cable station was taken")
        case .barbell?: notes.append(es ? "El rack estaba ocupado" : "The rack was taken")
        case .dumbbells?: notes.append(es ? "No estaba mi par de mancuernas" : "My dumbbells were taken")
        case .bodyweight?, nil: break
        }
        notes += Self.defaultNotes(es: es)
        var seen = Set<String>()
        return Array(notes.filter { seen.insert($0).inserted }.prefix(input.limit))
    }

    /// Las tres de siempre (las del diseño).
    public static func defaultNotes(es: Bool) -> [String] {
        es ? ["Me molestó el hombro", "La máquina estaba ocupada", "Muy fácil, subir la próxima"]
            : ["My shoulder bothered me", "The machine was taken", "Too easy, go up next time"]
    }

    static func discomfort(_ joint: InsightJoint, es: Bool) -> String {
        switch joint {
        case .shoulder: es ? "Me molestó el hombro" : "My shoulder bothered me"
        case .elbow: es ? "Me molestó el codo" : "My elbow bothered me"
        case .wrist: es ? "Me molestó la muñeca" : "My wrist bothered me"
        case .lowerBack: es ? "Me molestó la espalda baja" : "My lower back bothered me"
        case .knee: es ? "Me molestó la rodilla" : "My knee bothered me"
        case .hip: es ? "Me molestó la cadera" : "My hip bothered me"
        }
    }
}
