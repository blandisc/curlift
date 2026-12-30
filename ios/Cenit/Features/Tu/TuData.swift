import Foundation
import SwiftData
import CenitCore

/// Lo que muestran Tú v2 y Metas de la semana, calculado de lo guardado. La lógica pura (racha y promedio por semana) vive
/// en `CenitCore` (`ProfileStats`); aquí se juntan los datos y se arma el texto.
@MainActor
struct TuData {
    /// "La raya es tu promedio de las últimas 8 semanas".
    static let averageWeeks = 8

    let now: Date
    let sessionCount: Int
    let firstDate: Date?
    /// Horas entrenando: la suma de lo que duró cada sesión terminada.
    let hours: Double
    let bestStreak: Int
    /// Promedio por semana de las últimas 8 semanas, por métrica.
    let averages: [WeekMetric: Double]

    /// - Parameter goal: la meta de sesiones por semana (`WeeklyGoals`). Con meta, la mejor racha usa la misma regla que
    ///   Constancia en Entrenar (`WeekStreak.best`: semanas seguidas que cumplieron la meta), para que digan lo mismo.
    init(now: Date, workouts: [Workout], goal: Int? = nil, pauses: [StreakPause] = []) {
        let calendar = WeekPlan.calendar
        let finished = workouts.filter { $0.endedAt != nil && $0.startedAt <= now }.sorted { $0.startedAt < $1.startedAt }
        self.now = now
        sessionCount = finished.count
        firstDate = finished.first?.startedAt
        hours = finished.reduce(0) { $0 + TrainingWeekData.minutes(of: $1) } / 60
        bestStreak = goal.map { WeekStreak.best(workouts: finished.map(\.startedAt), goal: $0, today: now, calendar: calendar,
                                                          excused: WeekStreak.excusedWeeks(pauses.map(\.range), calendar: calendar)) }
            ?? ProfileStats.bestWeekStreak(finished.map(\.startedAt), calendar: calendar)
        var averages: [WeekMetric: Double] = [:]
        averages[.workouts] = ProfileStats.weeklyAverage(finished.map { ($0.startedAt, 1) }, weeks: Self.averageWeeks, now: now,
                                                         calendar: calendar)
        averages[.minutes] = ProfileStats.weeklyAverage(finished.map { ($0.startedAt, TrainingWeekData.minutes(of: $0)) },
                                                        weeks: Self.averageWeeks, now: now, calendar: calendar)
        averages[.calories] = ProfileStats.weeklyAverage(
            finished.map { ($0.startedAt, TrainingWeekData.kilocalories(of: $0, history: finished)) },
            weeks: Self.averageWeeks, now: now, calendar: calendar)
        self.averages = averages
    }

    // MARK: Cabecera

    /// "Desde marzo de 2024".
    var sinceLine: String {
        guard let firstDate else { return String(localized: "Todavía no hay sesiones") }
        return String(localized: "Desde \(firstDate.formatted(.dateTime.month(.wide).year()))", comment: "Tú: desde cuándo entrenas")
    }

    var sessionsValue: String { sessionCount.formatted() }
    var sessionsLabel: String { String(localized: "\(sessionCount) sesiones (etiqueta)", comment: "Tú: la palabra bajo el número, sin el número") }

    /// "186 h"; con menos de una hora, los minutos ("15 min"), no "0 h".
    var hoursValue: String {
        if hours > 0, hours < 1 {
            return Measurement(value: (hours * 60).rounded(), unit: UnitDuration.minutes)
                .formatted(.measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(0))))
        }
        return Measurement(value: hours.rounded(), unit: UnitDuration.hours)
            .formatted(.measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    /// "9 sem.".
    var streakValue: String { String(localized: "\(bestStreak) sem.", comment: "Tú: mejor racha en semanas, abreviado") }

    var accessibilitySummary: String {
        if hours > 0, hours < 1 {
            return String(localized: "\(sessionCount) sesiones, \(hoursValue) entrenando, tu mejor racha: \(bestStreak) semanas")
        }
        return String(localized: "\(sessionCount) sesiones, \(Int(hours.rounded())) horas entrenando, tu mejor racha: \(bestStreak) semanas")
    }

    // MARK: Filas

    static func weeklyTarget(_ goals: WeeklyGoals?) -> Int { goals?.workouts ?? 5 }

    /// "5 entrenamientos" (los minutos ya no se ven en ninguna parte de la app, así que tampoco aquí).
    static func goalsValue(_ goals: WeeklyGoals?) -> String {
        let workouts = weeklyTarget(goals)
        return String(localized: "\(workouts) entrenamientos")
    }

    /// "Del centro y Casa"; sin gimnasios, "Discos estándar".
    static func gymsValue(_ gyms: [Gym]) -> String {
        guard !gyms.isEmpty else { return String(localized: "Discos estándar") }
        return gyms.map(\.name).formatted(.list(type: .and))
    }

    /// El nombre del programa activo, o "Ninguno".
    static func programValue(_ enrolled: EnrolledProgram?) -> String {
        guard let program = enrolled?.program else { return String(localized: "Ninguno", comment: "Sin programa") }
        return program.name.resolved(english: AppLanguage.isEnglish)
    }

    static func focusValue(_ focus: TrainingFocus?) -> String {
        focus?.localizedName ?? String(localized: "Sin elegir")
    }

    // MARK: Metas

    /// La escala de cada barra de Metas; crece si la meta o el promedio la pasan.
    static func scale(_ metric: WeekMetric, goal: Double, average: Double) -> Double {
        let base: Double = switch metric {
        case .workouts: 7
        case .minutes: 400
        case .calories: 3000
        }
        return max(base, goal, average)
    }

    /// El rango y el paso del − y + de cada meta.
    static func range(_ metric: WeekMetric) -> (range: ClosedRange<Int>, step: Int) {
        switch metric {
        case .workouts: (1...14, 1)
        case .minutes: (10...1500, 10)
        case .calories: (100...10_000, 100)
        }
    }

    static func goalName(_ metric: WeekMetric) -> String {
        switch metric {
        case .workouts: String(localized: "Entrenamientos")
        case .minutes: String(localized: "Minutos")
        case .calories: String(localized: "Calorías")
        }
    }

    /// "2,000".
    static func goalNumber(_ value: Int) -> String { value.formatted(.number.grouping(.automatic)) }

    /// "Tu promedio: 4.2 por semana".
    func averageLine(_ metric: WeekMetric) -> String {
        guard sessionCount > 0, let average = averages[metric] else { return String(localized: "Sin promedio todavía") }
        let digits = metric == .workouts ? 0...1 : 0...0
        let number = average.formatted(.number.precision(.fractionLength(digits)))
        return String(localized: "Tu promedio: \(number) por semana")
    }

    /// Para VoiceOver: la meta y el promedio.
    func goalAccessibility(_ metric: WeekMetric, goal: Int) -> String {
        "\(Self.goalName(metric)): \(Self.goalNumber(goal)). \(averageLine(metric))"
    }
}
