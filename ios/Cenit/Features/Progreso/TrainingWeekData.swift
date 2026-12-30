import Foundation
import SwiftUI
import CenitCore
import CenitDesign

/// La semana de entrenamiento (antes la pestaña Entrenar v5; hoy la meta de la semana de Entrenar y "Esta semana", Por
/// músculo y Constancia de Tu progreso),
/// calculada de lo guardado: el historial, el plan de la semana (el programa activo, como la pestaña Entrenar, los días de
/// cada rutina y los cambios de la semana) y las metas. La lógica pura vive en `CenitCore` (`WeekProgress`, `MuscleVolume`,
/// `ConsistencyCalendar`); aquí se juntan los datos y se arma el texto.
@MainActor
struct TrainingWeekData {
    let seriesMemo = RenderMemo<Set<String>, HoySeries>()

    let now: Date
    let routines: [Routine]
    /// Entrenamientos terminados antes de ahora, del más viejo al más nuevo.
    let finished: [Workout]
    let goals: GoalValues
    let week: [Date]
    /// Los entrenamientos de la semana: hechos, el de hoy y lo planeado.
    let sessions: [WeekSession<TrainingType>]
    /// Las rutinas de lo que todavía toca esta semana (hoy y después), por día.
    let pendingRoutines: [(weekday: Int, routine: Routine)]
    /// La constancia de las últimas semanas.
    let consistency: ConsistencyCalendar<TrainingType>
    /// Lo que el programa activo pone en la semana (el mismo de Hoy, `HoyData.programSchedule`).
    let schedule: HoyData.ProgramWeekPlan
    /// Lo que toca cada día de esta semana (1 = lunes), con los días movidos en Hoy (`DaySwap`) encima.
    let weekPlan: [Int: [Routine]]

    /// Las metas como valores (sin SwiftData), para poder calcular sin almacén.
    struct GoalValues: Hashable, Sendable {
        var workouts = 5
        var minutes = 250
        var kilocalories = 2000
        var setsPerMuscle = 10

        init() {}

        init(_ goals: WeeklyGoals) {
            workouts = goals.workouts
            minutes = goals.minutes
            kilocalories = goals.kilocalories
            setsPerMuscle = goals.setsPerMuscle
        }

        func goal(_ metric: WeekMetric) -> Double {
            switch metric {
            case .workouts: Double(workouts)
            case .minutes: Double(minutes)
            case .calories: Double(kilocalories)
            }
        }
    }

    /// Calorías por minuto cuando una rutina nunca se ha hecho (estimado; con Salud se usa lo medido).
    static let kilocaloriesPerMinute = 7.5

    /// - Parameter program: el programa activo. Si está en curso, lo que toca sale de su avance (`ProgramCalendar.upcoming`,
    ///   igual que Hoy) y las rutinas que no son del programa siguen en sus días. Sin programa, o en pausa, manda el plan de
    ///   cada rutina.
    ///   - swaps: los días movidos en Hoy (`DaySwap`); se aplican igual que en Hoy (`WeekSwap.apply`), solo en su semana.
    init(now: Date, routines: [Routine], workouts: [Workout], goals: GoalValues, program: EnrolledProgram? = nil,
         swaps: [HoyData.Swap] = []) {
        self.now = now
        let sorted = routines.sorted { $0.createdAt < $1.createdAt }
        self.routines = sorted
        self.goals = goals
        let calendar = WeekPlan.calendar
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt < now }.sorted { $0.startedAt < $1.startedAt }
        let schedule = HoyData.programSchedule(program, workouts: workouts, now: now)
        self.schedule = schedule
        self.finished = finished
        let week = WeekPlan.week(containing: now)
        self.week = week
        let today = calendar.startOfDay(for: now)
        // El plan de la semana con los días movidos (lo mismo que hace Hoy).
        var keys: [Int: [String]] = [:]
        for date in week {
            let planned = Self.planned(on: date, routines: sorted, schedule: schedule).map(\.key)
            if !planned.isEmpty { keys[WeekPlan.mondayBasedWeekday(date)] = planned }
        }
        let weekStart = week.first.map { calendar.startOfDay(for: $0) } ?? today
        let mine = HoyData.Swap.applicable(swaps, weekStart: weekStart, now: now, shifted: schedule.shifted,
                                            finished: finished.map { HoyData.Finished(date: $0.startedAt, key: $0.routineKey) }, program: schedule.routineKeys, counted: schedule.counted)
        keys = WeekSwap.apply(keys, changes: mine.map { swap -> WeekChange<[String]> in
            switch swap.change {
            case .swap(let from, let to): .swap(from: from, to: to)
            case .assign(let weekday, let key): .assign(weekday: weekday, key: key.map { [$0] })
            }
        })
        let byKey = Dictionary(sorted.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        let weekPlan = keys.mapValues { $0.compactMap { byKey[$0] } }
        self.weekPlan = weekPlan
        var sessions: [WeekSession<TrainingType>] = []
        var pending: [(Int, Routine)] = []
        for date in week {
            let weekday = WeekPlan.mondayBasedWeekday(date)
            let done = finished.filter { calendar.isDate($0.startedAt, inSameDayAs: date) }
            for workout in done {
                sessions.append(WeekSession(weekday: weekday, kind: workout.trainingType, status: .done,
                                            minutes: Self.minutes(of: workout), kilocalories: Self.kilocalories(of: workout, history: finished)))
            }
            // Hoy, si ya entrenaste, lo planeado ya no toca; los días que pasaron sin entrenar no suman.
            guard date >= today, done.isEmpty else { continue }
            for routine in weekPlan[weekday] ?? [] {
                sessions.append(WeekSession(weekday: weekday, kind: routine.trainingType, status: date == today ? .today : .planned,
                                            minutes: Double(routine.estimatedMinutes),
                                            kilocalories: Self.kilocalories(of: routine, history: finished)))
                pending.append((weekday, routine))
            }
        }
        self.sessions = sessions
        self.pendingRoutines = pending
        consistency = ConsistencyCalendar(today: now, weeks: Self.consistencyWeeks, calendar: calendar,
                                          workouts: finished.map { ($0.startedAt, $0.trainingType) },
                                          todayPlan: weekPlan[WeekPlan.mondayBasedWeekday(now)]?.first?.trainingType,
                                          labelSpan: Self.monthLabelSpan)
    }

    /// El mes cabe en dos columnas del mapa de orilla a orilla: así sale también el mes en curso ("oct"), que antes se
    /// quedaba sin etiqueta por estar cerca de la orilla.
    static let monthLabelSpan = 2

    /// Lo que toca un día: con programa en curso, su día (si el programa pone uno) o las rutinas que no son del programa;
    /// sin programa, los días de cada rutina.
    static func planned(on date: Date, routines: [Routine], schedule: HoyData.ProgramWeekPlan) -> [Routine] {
        guard schedule.isActive else { return WeekPlan.routines(on: date, from: routines) }
        if let key = schedule.byWeekday[WeekPlan.mondayBasedWeekday(date)], let routine = routines.first(where: { $0.key == key }) {
            return [routine]
        }
        return WeekPlan.routines(on: date, from: routines.filter { !schedule.routineKeys.contains($0.key) })
    }

    // MARK: Números de un entrenamiento

    static func minutes(of workout: Workout) -> Double {
        guard let end = workout.endedAt else { return 0 }
        return (end.timeIntervalSince(workout.startedAt) / 60).rounded()
    }

    static func kilocalories(of workout: Workout, history: [Workout]) -> Double {
        if let measured = workout.activeKilocalories { return measured.rounded() }
        return (minutes(of: workout) * kilocaloriesPerMinute).rounded()
    }

    /// Lo que suele gastar una rutina: el promedio de lo medido las veces que se hizo; si nunca, un estimado por minuto.
    static func kilocalories(of routine: Routine, history: [Workout]) -> Double {
        let measured = history.filter { $0.routineKey == routine.key }.compactMap(\.activeKilocalories)
        if !measured.isEmpty { return (measured.reduce(0, +) / Double(measured.count)).rounded() }
        return (Double(routine.estimatedMinutes) * kilocaloriesPerMinute).rounded()
    }

    // MARK: Cabecera

    /// "Semana del 19 al 25 de octubre".
    var weekTitle: String {
        guard let first = week.first, let last = week.last else { return "" }
        let calendar = WeekPlan.calendar
        if calendar.component(.month, from: first) == calendar.component(.month, from: last) {
            let month = last.formatted(.dateTime.month(.wide))
            return String(localized: "Semana del \(calendar.component(.day, from: first)) al \(calendar.component(.day, from: last)) de \(month)",
                          comment: "Semana del 19 al 25 de octubre")
        }
        let start = first.formatted(.dateTime.day().month(.wide))
        let end = last.formatted(.dateTime.day().month(.wide))
        return String(localized: "Semana del \(start) al \(end)", comment: "Semana que cruza de mes: del 28 de septiembre al 4 de octubre")
    }

    // MARK: Tu semana

    func progress(_ metric: WeekMetric) -> WeekProgress<TrainingType> {
        WeekProgress(sessions: sessions, metric: metric, goal: goals.goal(metric))
    }

    /// El número grande: "155".
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }

    /// Una cantidad con su unidad: "260 min", "5 entrenamientos", "2,030 kcal".
    static func amount(_ value: Double, metric: WeekMetric) -> String {
        switch metric {
        case .workouts: String(localized: "\(Int(value.rounded())) entrenamientos", comment: "Cantidad de entrenamientos")
        case .minutes: String(localized: "\(number(value)) min", comment: "Cantidad de minutos")
        case .calories: String(localized: "\(number(value)) kcal", comment: "Cantidad de calorías")
        }
    }

    /// "hoy y el sábado".
    func pendingDays(_ progress: WeekProgress<TrainingType>) -> String {
        let todayWeekday = WeekPlan.mondayBasedWeekday(now)
        let names: [String] = progress.pendingWeekdays.compactMap { weekday in
            if weekday == todayWeekday { return String(localized: "hoy", comment: "Con lo que toca hoy…") }
            guard let date = week.first(where: { WeekPlan.mondayBasedWeekday($0) == weekday }) else { return nil }
            let name = date.formatted(.dateTime.weekday(.wide))
            return String(localized: "el \(name)", comment: "Día con artículo: el sábado")
        }
        return names.formatted(.list(type: .and))
    }

    /// La frase útil: "Con lo que toca hoy y el sábado llegas a 260 min."
    func insight(_ progress: WeekProgress<TrainingType>) -> String {
        let metric = progress.metric
        if progress.pendingWeekdays.isEmpty {
            if progress.done >= progress.goal { return String(localized: "Llegaste a tu meta de la semana.") }
            return String(localized: "Te faltan \(Self.amount(progress.remaining, metric: metric)) para tu meta.")
        }
        if progress.reachesGoal {
            let target = metric == .workouts ? Self.number(progress.projected) : Self.amount(progress.projected, metric: metric)
            return String(localized: "Con lo de \(pendingDays(progress)) llegas a \(target).",
                          comment: "Con lo de hoy y el sábado llegas a 5.")
        }
        return String(localized: "Con lo que toca \(pendingDays(progress)) llegas a \(Self.amount(progress.projected, metric: metric)): te faltan \(Self.amount(progress.shortfall, metric: metric)) para tu meta.",
                      comment: "Con lo que toca hoy llegas a 60 min: te faltan 190 min para tu meta.")
    }

    /// La barra de la semana: un tramo por entrenamiento, "Hoy" bajo el de hoy y las iniciales bajo los demás.
    func segments(_ progress: WeekProgress<TrainingType>) -> [SegmentBar.Segment] {
        let todayWeekday = WeekPlan.mondayBasedWeekday(now)
        return progress.segments.enumerated().map { index, segment in
            let label: String? = segment.weekday.map { weekday in
                if weekday == todayWeekday { return String(localized: "Hoy") }
                return week.first { WeekPlan.mondayBasedWeekday($0) == weekday }.map(HoyData.dayInitial) ?? ""
            }
            // La gramática de las pistas (Sistema v4): lleno lo hecho, tenue lo que viene, contorno hoy.
            let state: SegmentBar.State = switch segment.state {
            case .done: .done
            case .today: .todayTrack
            case .planned: .soft
            case .missing: .missing
            }
            return SegmentBar.Segment(id: index, weight: segment.weight, type: segment.kind ?? .empuje, state: state,
                                      label: label, isLabelEmphasized: segment.state == .today)
        }
    }

    /// "155 min de 250. Con lo que toca hoy y el sábado llegas a 260 min." (el `aria-label` del diseño).
    func barAccessibility(_ progress: WeekProgress<TrainingType>) -> String {
        String(localized: "\(Self.amount(progress.done, metric: progress.metric)) de \(Self.number(progress.goal)). \(insight(progress))",
               comment: "Etiqueta de VoiceOver de la barra de la semana")
    }

    // MARK: La meta en Entrenar y las columnas de Tu progreso

    /// Junto al número del medidor de Entrenar: "de 250 min esta semana".
    static func ofGoalThisWeek(_ goal: Double, metric: WeekMetric) -> String {
        switch metric {
        case .workouts: String(localized: "de \(Int(goal)) entrenamientos esta semana", comment: "Entrenar: 3 de 5 entrenamientos esta semana")
        case .minutes: String(localized: "de \(number(goal)) min esta semana", comment: "Entrenar: 211 de 250 min esta semana")
        case .calories: String(localized: "de \(number(goal)) kcal esta semana", comment: "Entrenar: 1,240 de 2,000 kcal esta semana")
        }
    }

    /// A la derecha del medidor, corta: "con el sábado, 261", "llegaste a tu meta" o "te faltan 39".
    func meterNote(_ progress: WeekProgress<TrainingType>) -> String {
        if progress.pendingWeekdays.isEmpty {
            if progress.done >= progress.goal { return String(localized: "llegaste a tu meta", comment: "Entrenar: el medidor de la semana") }
            return String(localized: "te faltan \(Self.number(progress.remaining))", comment: "Entrenar: te faltan 39 (minutos) para tu meta")
        }
        return String(localized: "con \(pendingDays(progress)), \(Self.number(progress.projected))",
                      comment: "Entrenar: con lo que toca el sábado llegas a 261. Corto: con el sábado, 261")
    }

    /// Esta semana en columnas por día (Tu progreso): lo hecho, lo planeado y el descanso, con su valor en la métrica.
    func dayColumns(_ progress: WeekProgress<TrainingType>) -> [DayColumns.Day] {
        let metric = progress.metric
        let todayWeekday = WeekPlan.mondayBasedWeekday(now)
        return week.enumerated().map { index, date in
            let weekday = WeekPlan.mondayBasedWeekday(date)
            let mine = progress.sessions.filter { $0.weekday == weekday }
            let done = mine.filter(\.isDone).reduce(0) { $0 + $1.value(metric) }
            let planned = mine.filter { !$0.isDone }.reduce(0) { $0 + $1.value(metric) }
            let name = weekday == todayWeekday ? String(localized: "Hoy") : date.formatted(.dateTime.weekday(.wide)).sentenceCased
            let state: DayColumns.State
            let value: Double
            let label: String
            if done > 0 || mine.contains(where: \.isDone) {
                state = .done
                value = done
                label = String(localized: "\(name), \(Self.amount(done, metric: metric))", comment: "VoiceOver de un día: Lunes, 58 min")
            } else if !mine.isEmpty {
                state = .planned
                value = planned
                label = String(localized: "\(name), \(Self.amount(planned, metric: metric)) planeados",
                               comment: "VoiceOver de un día planeado: Sábado, 50 min planeados")
            } else {
                state = .rest
                value = 0
                label = String(localized: "\(name), descanso", comment: "VoiceOver de un día de descanso")
            }
            return DayColumns.Day(id: index, label: HoyData.dayInitial(date), value: value,
                                  valueText: state == .rest ? nil : Self.number(value), state: state,
                                  isToday: weekday == todayWeekday, accessibilityLabel: label)
        }
    }

    // MARK: Constancia

    /// Semanas de la constancia.
    static let consistencyWeeks = 17

    var todayRoutine: Routine? {
        guard !finished.contains(where: { WeekPlan.calendar.isDate($0.startedAt, inSameDayAs: now) }) else { return nil }
        return weekPlan[WeekPlan.mondayBasedWeekday(now)]?.first
    }

    /// El día que se ve de entrada: el último que entrenaste (como el diseño, ayer).
    var defaultConsistencyDay: Int? {
        let days = consistency.days
        return days.lastIndex { if case .done = $0.cell { true } else { false } } ?? days.firstIndex { if case .today = $0.cell { true } else { false } }
    }

    /// Las etiquetas de mes por columna: "jul", "ago", "sep".
    var monthLabels: [Int: String] {
        Dictionary(consistency.months.map { ($0.column, $0.date.formatted(.dateTime.month(.abbreviated))) }, uniquingKeysWith: { a, _ in a })
    }

}
