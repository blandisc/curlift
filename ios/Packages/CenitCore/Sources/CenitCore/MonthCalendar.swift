import Foundation

/// Tu mes: el calendario de un mes, de lunes a domingo, con el estado de cada día y de cada semana para la racha. Reusa las
/// reglas de `WeekStreak`: una semana se cumple con tantos días entrenados como la meta (dos sesiones el mismo día cuentan
/// una) y las semanas en pausa no rompen la racha.
public struct MonthCalendar: Hashable, Sendable {
    public enum DayState: Hashable, Sendable {
        /// Hubo al menos una sesión terminada ese día.
        case trained
        /// Hoy te toca y aún no vas.
        case today
        /// Un día pendiente del plan esta semana.
        case planned
        /// Ya pasó sin entrenar.
        case missed
        /// Todavía no llega.
        case future
    }

    public enum WeekState: Hashable, Sendable {
        /// Llegó a la meta.
        case met
        /// En pausa sin cumplir: no rompe la franja.
        case excused
        /// La semana en curso, aún no cumplida y todavía alcanzable.
        case reachable
        /// La semana en curso que ya no alcanza.
        case lost
        /// Una semana pasada sin cumplir (o una que no ha llegado).
        case missed
    }

    public struct Day: Hashable, Sendable {
        public var date: Date
        public var state: DayState
        /// Es de otro mes (la primera o la última fila): se dibuja tenue, pero cuenta para su semana.
        public var outside: Bool
    }

    public struct Week: Hashable, Sendable {
        /// Su lunes.
        public var start: Date
        public var days: [Day]
        public var state: WeekState
        /// Días entrenados de la semana.
        public var trained: Int
    }

    public var month: Date
    public var weeks: [Week]
    /// La semana anterior a la primera fila también se cumplió (o estuvo en pausa dentro de una racha): la franja sube.
    public var carriesIn: Bool
    /// Un mes ya terminado en el que todas sus filas se cumplieron.
    public var complete: Bool

    /// - Parameters:
    ///   - month: cualquier día del mes.
    ///   - today: hoy.
    ///   - workouts: el inicio de cada sesión terminada.
    ///   - goal: días por semana (menos de 1 cuenta como 1).
    ///   - plannedWeekdays: los días pendientes del plan esta semana (lunes = 1 … domingo = 7).
    ///   - excused: los lunes de las semanas en pausa (`WeekStreak.excusedWeeks`).
    ///   - calendar: con la semana desde el lunes.
    public init(month: Date, today: Date, workouts: [Date], goal: Int, plannedWeekdays: Set<Int> = [],
                excused: Set<Date> = [], calendar: Calendar) {
        let monthInterval = calendar.dateInterval(of: .month, for: month)
            ?? DateInterval(start: calendar.startOfDay(for: month), duration: 0)
        let first = calendar.dateInterval(of: .weekOfYear, for: monthInterval.start)?.start ?? monthInterval.start
        self.init(first: first, end: monthInterval.end, month: monthInterval, today: today, workouts: workouts, goal: goal,
                  plannedWeekdays: plannedWeekdays, excused: excused, calendar: calendar)
    }

    /// El historial tipo GitHub: las últimas `weeks` semanas, de la más vieja a la en curso, con las mismas reglas. Ningún
    /// día es "de otro mes" y nunca se enmarca el mes completo.
    public init(weeks: Int, today: Date, workouts: [Date], goal: Int, plannedWeekdays: Set<Int> = [],
                excused: Set<Date> = [], calendar: Calendar) {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? calendar.startOfDay(for: today)
        let first = calendar.date(byAdding: .weekOfYear, value: -(max(1, weeks) - 1), to: thisWeek) ?? thisWeek
        let end = calendar.date(byAdding: .weekOfYear, value: 1, to: thisWeek) ?? thisWeek
        self.init(first: first, end: end, month: nil, today: today, workouts: workouts, goal: goal,
                  plannedWeekdays: plannedWeekdays, excused: excused, calendar: calendar)
    }

    private init(first: Date, end: Date, month: DateInterval?, today: Date, workouts: [Date], goal: Int,
                 plannedWeekdays: Set<Int>, excused: Set<Date>, calendar: Calendar) {
        let goal = max(1, goal)
        self.month = month?.start ?? first
        let todayStart = calendar.startOfDay(for: today)
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? todayStart
        let trainedDays = Set(workouts.filter { $0 <= today }.map { calendar.startOfDay(for: $0) })

        func trainedCount(_ start: Date) -> Int {
            (0..<7).reduce(0) { count, offset in
                guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return count }
                return count + (trainedDays.contains(day) ? 1 : 0)
            }
        }

        // La semana en curso: alcanzable mientras queden días para lo que falta (como `WeekStreak.outlook`).
        let weekday = (calendar.component(.weekday, from: today) + 5) % 7 + 1
        let thisDone = trainedCount(thisWeek)
        let daysLeft = 8 - weekday - (trainedDays.contains(todayStart) ? 1 : 0)

        func state(_ start: Date) -> WeekState {
            let done = trainedCount(start)
            if done >= goal { return .met }
            if start == thisWeek { return goal - thisDone > daysLeft ? .lost : .reachable }
            if start < thisWeek, excused.contains(start) { return .excused }
            return .missed
        }

        var weeks: [Week] = []
        var start = first
        while start < end {
            let days: [Day] = (0..<7).compactMap { offset in
                guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
                let dayWeekday = offset + 1
                let dayState: DayState
                if trainedDays.contains(date) {
                    dayState = .trained
                } else if date == todayStart, start == thisWeek, plannedWeekdays.contains(dayWeekday) {
                    dayState = .today
                } else if date > todayStart {
                    dayState = start == thisWeek && plannedWeekdays.contains(dayWeekday) ? .planned : .future
                } else if date == todayStart {
                    dayState = .future
                } else {
                    dayState = .missed
                }
                let outside = month.map { !$0.contains(date) || date == $0.end } ?? false
                return Day(date: date, state: dayState, outside: outside)
            }
            weeks.append(Week(start: start, days: days, state: state(start), trained: trainedCount(start)))
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: start) else { break }
            start = next
        }
        self.weeks = weeks

        // Viene de antes: la semana anterior se cumplió, o estuvo en pausa y antes de ella hubo una cumplida.
        var carries = false
        if let first = weeks.first?.start, var back = calendar.date(byAdding: .weekOfYear, value: -1, to: first) {
            let firstWorkout = trainedDays.min()
            while let earliest = firstWorkout, back >= (calendar.dateInterval(of: .weekOfYear, for: earliest)?.start ?? back) {
                let s = state(back)
                if s == .met { carries = true; break }
                guard s == .excused, let earlier = calendar.date(byAdding: .weekOfYear, value: -1, to: back) else { break }
                back = earlier
            }
        }
        carriesIn = carries
        complete = month.map { $0.end <= thisWeek } == true && !weeks.isEmpty && weeks.allSatisfy { $0.state == .met || $0.state == .excused }
            && weeks.contains { $0.state == .met }
    }

    /// Días entrenados dentro del mes.
    public var trainedDays: Int {
        weeks.flatMap(\.days).filter { !$0.outside && $0.state == .trained }.count
    }

    /// Semanas cumplidas de las filas del mes.
    public var metWeeks: Int { weeks.filter { $0.state == .met }.count }

    /// Si se cumplieron las semanas de las filas `index` y la de arriba: la franja une sus filas (las de pausa también).
    public func joinsAbove(_ index: Int) -> Bool {
        guard weeks.indices.contains(index), weeks[index].lit else { return false }
        return index == 0 ? carriesIn : weeks[index - 1].lit
    }
}

extension MonthCalendar.Week {
    /// Va dentro de la franja: cumplida o en pausa entre semanas cumplidas.
    public var lit: Bool { state == .met || state == .excused }
}
