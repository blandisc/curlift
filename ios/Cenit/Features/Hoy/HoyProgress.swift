import SwiftUI
import Foundation
import SwiftData
import CenitCore
import CenitDesign

/// "Cómo vas" (opción B): Tu fuerza en grande, Constancia y Récords en una fila 2:1, y lo demás en filas con su conclusión.
/// La lógica pura vive en `CenitCore` (`WeekStreak`, `StrengthTrend`, `RecordTimeline`); aquí se juntan los datos y se arma
/// el texto.
@MainActor
struct HoyProgress {
    /// Las barritas de Constancia: una por semana.
    static let weeks = 12

    /// La racha con su meta (Constancia en Cómo vas y en Tu progreso).
    struct Streaks: Hashable {
        var current: Int
        /// La mejor racha de siempre (con la misma meta). Con la racha en 0 y una mejor racha: "Retomas hoy".
        var best: Int
        /// Sesiones por semana que cuentan para la racha.
        var goal: Int
        /// Cuántos entrenamientos hubo en cada una de las últimas `HoyProgress.weeks` semanas (la última es la en curso).
        var counts: [Int]
        /// Cómo va la semana en curso para la racha (la frase de Constancia).
        var outlook: WeekStreak.Outlook = .met

        var isComeback: Bool { current == 0 && best > 0 }

        /// La frase corta de la tarjeta chica de Constancia: "Semana cumplida", "Te faltan 2", "Racha en riesgo"…
        var shortSentence: String {
            switch outlook {
            case .met: return String(localized: "Semana cumplida")
            case .start(let left): return String(localized: "Faltan \(left) para empezar", comment: "Constancia chica: Faltan 3 para empezar")
            case .comeback: return String(localized: "Retomas hoy")
            case .onTrack(let left, _): return String(localized: "Te faltan \(left) sesiones", comment: "Constancia chica: Te faltan 2 sesiones")
            case .atRisk: return String(localized: "Racha en riesgo")
            case .out: return String(localized: "Esta semana no alcanza")
            }
        }

        /// La frase de Constancia: "Semana cumplida: la racha sigue.", "Racha en riesgo: te faltan 2 y quedan 2 días."…
        var sentence: String {
            switch outlook {
            case .met:
                return String(localized: "Semana cumplida: la racha sigue.", comment: "Constancia: la semana ya cumplió la meta")
            case .start(let left):
                return left == 1
                    ? String(localized: "Te falta 1 sesión esta semana para empezar tu racha.")
                    : String(localized: "Te faltan \(left) sesiones esta semana para empezar tu racha.",
                             comment: "Constancia sin racha: Te faltan 3 sesiones esta semana para empezar tu racha.")
            case .comeback(let best):
                return String(localized: "Retomas hoy. \(HoyProgress.bestStreakLine(best)).",
                              comment: "Constancia con la racha rota: Retomas hoy. Tu mejor racha: 6 semanas.")
            case .onTrack(let left, _):
                return left == 1
                    ? String(localized: "Te falta 1 sesión esta semana para seguir la racha.")
                    : String(localized: "Te faltan \(left) sesiones esta semana para seguir la racha.",
                             comment: "Constancia: Te faltan 2 sesiones esta semana para seguir la racha.")
            case .atRisk(let left, let daysLeft):
                if daysLeft == 1 { return String(localized: "Racha en riesgo: te falta 1 sesión y hoy es el último día.") }
                return String(localized: "Racha en riesgo: te faltan \(left) sesiones y quedan \(daysLeft) días.",
                              comment: "Constancia: Racha en riesgo: te faltan 2 sesiones y quedan 2 días.")
            case .out:
                return String(localized: "Esta semana ya no alcanza para la meta. El lunes empiezas otra racha.",
                              comment: "Constancia: ya no alcanzan los días de la semana")
            }
        }
    }

    let streaks: Streaks
    /// Lo de 3 meses (Qué la movió, Récords, Series por semana).
    let progreso: ProgresoData
    /// Tu fuerza: el cambio ("+19 %"), "desde julio", la curva como índice (100 al inicio) y su VoiceOver. Nil sin datos.
    let strengthChange: String?
    let strengthSince: String
    let strengthStartMonth: String
    let strengthIndex: [Double]
    let strengthAccessibility: String
    /// El último récord: "Press banca", "100 × 6".
    let latestRecord: (name: String, value: String)?

    /// - Parameter goal: la meta de sesiones por semana (`WeeklyGoals`); nil, lo planeado de la semana.
    init(now: Date, routines: [Routine], workouts: [Workout], goal: Int?, pauses: [StreakPause] = []) {
        streaks = Self.streaks(now: now, routines: routines, workouts: workouts, goal: goal, pauses: pauses)

        // Tu fuerza, Qué la movió, Récords y Series por semana: en 3 meses.
        let progreso = ProgresoData(now: now, period: .threeMonths, workouts: workouts, goal: 10)
        self.progreso = progreso
        if progreso.strength.change != nil, progreso.strengthIndex.count >= 2 {
            strengthChange = progreso.strengthNumber
            strengthIndex = progreso.strengthIndex
        } else {
            strengthChange = nil
            strengthIndex = []
        }
        strengthSince = progreso.sinceStart
        strengthStartMonth = progreso.strengthStartMonth
        strengthAccessibility = progreso.strengthAccessibility

        latestRecord = progreso.latestHighlight.map { (progreso.name(of: $0.exerciseID), progreso.value($0)) }
    }

    /// La racha, la mejor y las sesiones de cada semana, con la meta de sesiones (o, sin meta, lo planeado de la semana).
    static func streaks(now: Date, routines: [Routine], workouts: [Workout], goal: Int?, weeks: Int = weeks,
                        pauses: [StreakPause] = []) -> Streaks {
        let calendar = WeekPlan.calendar
        // Las semanas en pausa no rompen la racha ni suman.
        let excused = WeekStreak.excusedWeeks(pauses.map(\.range), calendar: calendar)
        let dates = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }.map(\.startedAt)
        let planned = WeekPlan.week(containing: now).filter { WeekPlan.plannedRoutineKey(on: $0, routines: routines) != nil }.count
        let target = max(1, goal ?? max(1, planned))
        return Streaks(current: WeekStreak.current(workouts: dates, goal: target, today: now, calendar: calendar, excused: excused),
                       best: WeekStreak.best(workouts: dates, goal: target, today: now, calendar: calendar, excused: excused),
                       goal: target,
                       counts: WeekStreak.counts(workouts: dates, weeks: weeks, today: now, calendar: calendar),
                       outlook: WeekStreak.outlook(workouts: dates, goal: target, today: now, calendar: calendar, excused: excused))
    }

    /// Las barritas de Constancia (12 semanas).

    // MARK: Textos

    /// Lo hecho esta semana contra la meta con la que se gana la racha: la misma en la ficha y en su hoja.
    func towardGoal(_ week: TrainingWeekData) -> WeekProgress<TrainingType> {
        WeekProgress(sessions: week.sessions, metric: .workouts, goal: Double(streaks.goal))
    }

    /// «0 de 5 para tu meta de esta semana»: dice que habla de tu meta y no de los días con rutina, que pueden ser menos.
    static func goalLine(_ progress: WeekProgress<TrainingType>) -> String {
        String(localized: "\(Int(progress.done)) de \(Int(progress.goal)) para tu meta de esta semana", comment: "Racha: 3 de 5 para tu meta de esta semana")
    }

    var isComeback: Bool { streaks.isComeback }

    /// "Tu mejor racha: 6 semanas".
    nonisolated static func bestStreakLine(_ weeks: Int) -> String {
        weeks == 1 ? String(localized: "Tu mejor racha: 1 semana") : String(localized: "Tu mejor racha: \(weeks) semanas")
    }

    /// "Tu meta: 4 sesiones por semana. Resaltada, tu racha." (Constancia, semana por semana).
    nonisolated static func goalSentence(_ goal: Int) -> String {
        goal == 1 ? String(localized: "Tu meta: 1 sesión por semana. Resaltada, tu racha.")
            : String(localized: "Tu meta: \(goal) sesiones por semana. Resaltada, tu racha.",
                     comment: "Constancia: Tu meta: 4 sesiones por semana. Resaltada, tu racha.")
    }

    /// "tu meta: 4 por semana".
    var goalLine: String { String(localized: "tu meta: \(streaks.goal) por semana", comment: "Constancia: tu meta: 4 por semana") }

    /// VoiceOver de Constancia: "Constancia: 8 semanas seguidas. Tu meta: 4 por semana" o "Constancia: retomas hoy. Tu mejor
    /// racha: 6 semanas".
    var consistencyAccessibility: String {
        if isComeback {
            return String(localized: "Constancia: retomas hoy. \(Self.bestStreakLine(streaks.best))",
                          comment: "VoiceOver del cuadrito Constancia con la racha rota")
        }
        return String(localized: "Constancia: \(streaks.current) semanas seguidas. \(streaks.sentence) \(goalLine)",
                      comment: "VoiceOver de Constancia")
    }

    /// VoiceOver de Tu fuerza: "Tu fuerza subió 19 % en 3 meses" o "Tu fuerza: sin datos todavía".
    var strengthCardAccessibility: String {
        strengthChange == nil ? String(localized: "Tu fuerza: sin datos todavía") : strengthAccessibility
    }

}

// MARK: - Tu programa

extension HoyProgress {
    /// La fila Tu programa: "Semana 6 de 12 · Descarga en la 8".
    struct ProgramTile {
        var name: String
        var week: Int
        var weeks: Int
        var steps: [CenitLadder.Step]
        var note: String

        /// "Semana 6 de 12 · Descarga en la 8".
        var detail: String {
            String(localized: "Semana \(week) de \(weeks) · \(note)", comment: "La fila Tu programa: Semana 6 de 12 · Descarga en la 8")
        }
    }

    /// Sale de `ProgramStore` y `ProgramEngine` (por la escalera de `ProgramProjector`). Nil sin programa activo.
    static func programTile(_ enrolled: EnrolledProgram?, workouts: [Workout], now: Date) -> ProgramTile? {
        guard let enrolled, enrolled.isActive, let program = enrolled.program else { return nil }
        let status = ProgramStore.status(of: enrolled, program: program, workouts: workouts, now: now)
        let note: String
        if enrolled.pausedAt != nil {
            note = String(localized: "En pausa")
        } else if status.isFinished {
            note = String(localized: "Terminaste el programa")
        } else if let deload = status.weeks.first(where: { $0.kind == .deload && $0.index >= status.currentWeek })?.index {
            note = deload == status.currentWeek ? String(localized: "Esta semana descargas")
                : String(localized: "Descarga en la \(deload)", comment: "Cuadrito Tu programa: la semana de descarga")
        } else {
            note = String(localized: "Terminas en la \(program.weeksCount)", comment: "Cuadrito Tu programa: la última semana")
        }
        return ProgramTile(name: program.name.resolved(english: AppLanguage.isEnglish), week: status.currentWeek,
                           weeks: program.weeksCount, steps: ProgramData.ladder(program, status: status), note: note)
    }
}

// MARK: - Récord posible

/// El "Récord posible" de hoy, calculado una vez mientras no cambie lo que lo mueve: el día, la rutina y tus entrenamientos
/// (se rehacía en cada redibujo de Entrenar y la pantalla se sentía lentísima). Es una caja, no estado observado: escribir
/// en ella no provoca otra vuelta.
final class ReachableMemo {
    private struct Key: Equatable {
        var saves: Int = ModelSaves.revision
        var day: Date
        var routine: String?
        var workouts: Int
        var last: Date?
    }

    private var key: Key?
    private var cached: HoyReachableRecord?

    @MainActor
    func record(data: HoyData, day: HoyData.Day, now: Date, workouts: [Workout]) -> HoyReachableRecord? {
        let key = Key(day: day.date, routine: day.routineKey, workouts: workouts.count,
                      last: workouts.lazy.compactMap(\.endedAt).max())
        if key == self.key { return cached }
        let record = HoyReachableRecord.pick(data: data, day: day, now: now)
        self.key = key
        cached = record
        return record
    }
}

/// "Récord posible · Press banca 7 reps con 100 kg" (la tarjeta de hoy, en un renglón): el primer ejercicio de la
/// rutina cuya serie planeada (lo que propone la progresión, `Planner`) rompe tu mejor peso o tus reps a ese peso
/// (`RecordBook`, las mismas reglas que la sesión en vivo). Si ninguna lo rompe, nada.
struct HoyReachableRecord: Hashable {
    var exerciseID: String
    var line: String
    /// "Press banca", para "Récord posible en press banca".
    var exerciseName: String = ""
    /// Qué récord rompería, con lo de hoy y la marca de antes (la meta del día del bento).
    var kind: RecordKind = .heaviestWeight
    var planned = SetPerformance(weight: 0, reps: 0)
    var previous = SetPerformance(weight: 0, reps: 0)

    static func phrase(_ line: String) -> String {
        String(localized: "Récord posible · \(line)", comment: "El récord a tu alcance, en Entrenar y en el Detalle de rutina")
    }

    /// El número y su unidad no se separan al partirse el renglón: «100 kg», nunca «100» arriba y «kg» abajo.
    static func keepingUnits(_ text: String) -> String {
        text.replacing(#/(\d) (kg|lbs?|reps?|s|min|h|lpm|bpm|semanas?|weeks?|días?|days?|series|sets?|ejercicios?|exercises?|rutinas?|routines?|sesiones|sesión|sessions?|horas?|hours?)\b/#) {
            "\($0.output.1)\u{00A0}\($0.output.2)"
        }
        .replacing("2× ", with: "2×\u{00A0}")
        .replacing(" (RIR)", with: "\u{00A0}(RIR)")
    }

    /// La frase hasta el peso, sin « · 6 reps».
    static func withoutReps(_ text: String) -> String { text.replacing(#/ · \d+\W?reps?$/#, with: "") }

    /// "Récord posible ·": el arranque de la frase, para el renglón del Detalle que corta el nombre y nunca el peso.
    static var prefix: String {
        String(localized: "Récord posible ·", comment: "El récord a tu alcance en el Detalle de rutina; le siguen el ejercicio y el peso")
    }

    @MainActor
    static func pick(data: HoyData, day: HoyData.Day, now: Date) -> HoyReachableRecord? {
        guard let routine = data.routine(day.routineKey) else { return nil }
        return pick(routine: routine, history: data.history, now: now)
    }

    /// El récord a tu alcance en una rutina (también en su detalle).
    @MainActor
    static func pick(routine: Routine, history: TrainingHistory, now: Date) -> HoyReachableRecord? {
        let plan = Planner.plan(for: routine, history: history, now: now)
        let book = history.recordBook()
        for exercise in plan.exercises {
            let bodyweight = plan.info[exercise.exerciseID]?.isBodyweight ?? false
            guard let set = exercise.sets.first(where: { $0.kind.isWorking && !$0.kind.isTimed }), let reps = set.reps,
                  set.weight > 0 || (bodyweight && set.weight < 0), reps > 0 else { continue }
            let breaks = book.records(for: SetPerformance(weight: set.weight, reps: reps), exerciseID: exercise.exerciseID)
            let pair = plan.info[exercise.exerciseID]?.isPair ?? false
            let line = "\(exercise.name) \(SessionText.load(weight: set.weight, reps: reps, pair: pair, bodyweight: bodyweight))"
            let planned = SetPerformance(weight: set.weight, reps: reps)
            // El más pesado manda sobre el de reps a ese peso.
            if let broken = breaks.first(where: { $0.kind == .heaviestWeight }) ?? breaks.first(where: { $0.kind == .mostRepsAtWeight }) {
                return HoyReachableRecord(exerciseID: exercise.exerciseID, line: line, exerciseName: exercise.name, kind: broken.kind,
                                          planned: planned, previous: broken.previous)
            }
        }
        return nil
    }
}

// MARK: - La meta del día (la ficha del récord)

/// La ficha del récord del bento: en un segundo, qué puedes superar hoy y cuánto te falta. El salto en grande ("+2.5 kg",
/// "+1 rep"), el ejercicio y, chico, de dónde vienes y a dónde vas ("97.5 → 100 kg × 6"). Un mismo patrón para todo récord:
/// cambia la unidad, no el dibujo.
struct RecordGoal: Equatable {
    var exercise: String
    var kind: RecordKind
    var from: SetPerformance
    var to: SetPerformance

    /// "+2.5" y "kg"; "+1" y "rep".
    var leap: (number: String, unit: String) {
        switch kind {
        case .mostRepsAtWeight:
            let reps = to.reps - from.reps
            return ("+\(reps)", reps == 1 ? String(localized: "rep") : String(localized: "reps"))
        case .bestSetVolume:
            let volume = to.weight * Double(to.reps) - from.weight * Double(from.reps)
            return (MassText.number(volume, sign: true), MassText.symbol())
        case .heaviestWeight, .bestOneRepMax:
            return (MassText.number(to.weight - from.weight, sign: true), MassText.symbol())
        }
    }

    /// El salto como número, para contarlo: 2.5 (kg), 1 (rep), 120 (kg de volumen).
    var leapValue: Double {
        switch kind {
        case .mostRepsAtWeight: Double(to.reps - from.reps)
        case .bestSetVolume: to.weight * Double(to.reps) - from.weight * Double(from.reps)
        case .heaviestWeight, .bestOneRepMax: to.weight - from.weight
        }
    }

    /// El texto del salto para un valor intermedio de la cuenta, con el formato de `leap.number`.
    func leapNumber(_ value: Double) -> String {
        kind == .mostRepsAtWeight ? "+\(Int(value.rounded()))" : MassText.number(value, sign: true)
    }

    /// "97.5 → 100 kg × 6"; con más reps, "110 kg × 5 → 6".
    var path: String {
        switch kind {
        case .mostRepsAtWeight:
            "\(MassText.string(to.weight)) × \(from.reps) → \(to.reps)"
        case .heaviestWeight where from.weight < 0 || to.weight < 0,
             .bestOneRepMax where from.weight < 0 || to.weight < 0:
            // Con ayuda de la máquina, «ayuda 25 kg → ayuda 22.5 kg × 8».
            "\(MassText.loadLabel(from.weight, bodyweight: true)) → \(MassText.loadLabel(to.weight, bodyweight: true)) × \(to.reps)"
        case .heaviestWeight, .bestOneRepMax:
            "\(MassText.number(from.weight)) → \(MassText.string(to.weight)) × \(to.reps)"
        case .bestSetVolume:
            "\(MassText.number(from.weight)) × \(from.reps) → \(MassText.string(to.weight)) × \(to.reps)"
        }
    }

    init(exercise: String, kind: RecordKind, from: SetPerformance, to: SetPerformance) {
        self.exercise = exercise
        self.kind = kind
        self.from = from
        self.to = to
    }

    init(_ reachable: HoyReachableRecord) {
        self.init(exercise: reachable.exerciseName, kind: reachable.kind, from: reachable.previous, to: reachable.planned)
    }
}

/// Conserva la frase original mientras quepa. Al cambiar de línea se omite el separador.
struct TrainingSummaryText: View {
    let text: String

    init(_ text: String) {
        self.text = HoyReachableRecord.keepingUnits(text)
    }

    static func lines(_ text: String, perLine: Int) -> String {
        precondition(perLine > 0)
        var parts = text.components(separatedBy: " · ")
        var rows: [String] = []
        if let first = parts.first, first.hasPrefix("«") || first.hasPrefix("“") {
            rows.append(parts.removeFirst())
        }
        while !parts.isEmpty {
            let group = parts.prefix(perLine)
            rows.append(group.joined(separator: " · "))
            parts.removeFirst(group.count)
        }
        return rows.joined(separator: "\n")
    }

    var body: some View {
        if text.contains(" · ") {
            ViewThatFits(in: .horizontal) {
                Text(verbatim: text).fixedSize()
                if text.components(separatedBy: " · ").count > 2 {
                    Text(verbatim: Self.lines(text, perLine: 2)).fixedSize()
                }
                Text(verbatim: Self.lines(text, perLine: 1)).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityLabel(Text(verbatim: text))
        } else {
            Text(verbatim: text)
        }
    }
}

/// El encabezado se separa solo cuando la frase completa ya no cabe en la portada.
struct WrappedRecordText: View {
    let record: HoyReachableRecord

    var body: some View {
        let parts = RoutineRecordLine.figures(of: record)
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: HoyReachableRecord.prefix.trimmingCharacters(in: CharacterSet(charactersIn: " ·")))
            ViewThatFits(in: .horizontal) {
                Text(verbatim: HoyReachableRecord.keepingUnits(record.line)).fixedSize()
                if !parts.figures.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: parts.name).fixedSize(horizontal: false, vertical: true)
                        TrainingSummaryText(parts.figures)
                    }
                } else {
                    TrainingSummaryText(record.line)
                }
            }
        }
    }
}
