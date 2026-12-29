import Foundation
import Testing
@testable import CenitCore

private enum Month {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return calendar
    }

    static func date(_ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    /// `count` días seguidos desde el día `start`.
    static func days(_ month: Int, _ start: Int, count: Int) -> [Date] {
        (0..<count).map { calendar.date(byAdding: .day, value: $0, to: date(month, start))! }
    }
}

@Suite("Tu mes (Z1)")
struct MonthCalendarTests {
    let calendar = Month.calendar

    @Test("Octubre 2026 empieza en jueves: cinco filas desde el lunes 28 de septiembre, con los días de fuera marcados")
    func rowsOfOctober() {
        let month = MonthCalendar(month: Month.date(10, 15), today: Month.date(11, 20), workouts: [], goal: 3, calendar: calendar)
        #expect(month.weeks.count == 5)
        #expect(month.weeks.first?.start == calendar.startOfDay(for: Month.date(9, 28)))
        #expect(month.weeks[0].days.prefix(3).allSatisfy { $0.outside })
        #expect(!month.weeks[0].days[3].outside)
        #expect(month.weeks[4].days.last?.outside == true)
        #expect(month.weeks.flatMap { $0.days }.allSatisfy { $0.state == .missed })
    }

    @Test("Las semanas cumplidas se cuentan por días, y dos sesiones el mismo día suman una")
    func metWeeksCountDays() {
        let workouts = Month.days(10, 5, count: 3) + [Month.date(10, 12), Month.date(10, 12, hour: 18), Month.date(10, 13)]
        let month = MonthCalendar(month: Month.date(10, 1), today: Month.date(11, 20), workouts: workouts, goal: 3,
                                  calendar: calendar)
        #expect(month.weeks[1].state == .met)
        #expect(month.weeks[2].state == .missed)
        #expect(month.weeks[2].trained == 2)
        #expect(month.trainedDays == 5)
        #expect(month.joinsAbove(1) == false)
    }

    @Test("Una racha que viene de septiembre sube la franja; las cumplidas seguidas se unen")
    func carriesFromBefore() {
        let workouts = Month.days(9, 21, count: 3) + Month.days(9, 28, count: 3) + Month.days(10, 5, count: 3)
        let month = MonthCalendar(month: Month.date(10, 1), today: Month.date(11, 20), workouts: workouts, goal: 3,
                                  calendar: calendar)
        #expect(month.carriesIn)
        #expect(month.joinsAbove(0))
        #expect(month.joinsAbove(1))
        #expect(!month.joinsAbove(2))
    }

    @Test("Una semana en pausa no rompe la franja")
    func pauseJoins() {
        let workouts = Month.days(10, 5, count: 3) + Month.days(10, 19, count: 3)
        let excused: Set<Date> = [calendar.startOfDay(for: Month.date(10, 12))]
        let month = MonthCalendar(month: Month.date(10, 1), today: Month.date(11, 20), workouts: workouts, goal: 3,
                                  excused: excused, calendar: calendar)
        #expect(month.weeks[2].state == .excused)
        #expect(month.joinsAbove(2))
        #expect(month.joinsAbove(3))
    }

    @Test("Mes completo: ya terminó y todas sus filas se cumplieron")
    func completeMonth() {
        let workouts = [28, 5, 12, 19, 26].flatMap { start in
            start == 28 ? Month.days(9, 28, count: 3) : Month.days(10, start, count: 3)
        }
        let done = MonthCalendar(month: Month.date(10, 1), today: Month.date(11, 20), workouts: workouts, goal: 3, calendar: calendar)
        #expect(done.complete)
        // El mismo mes mientras corre su última semana todavía no se enmarca.
        let running = MonthCalendar(month: Month.date(10, 1), today: Month.date(10, 30), workouts: workouts, goal: 3,
                                    calendar: calendar)
        #expect(!running.complete)
    }

    @Test("La semana en curso: alcanzable con días de sobra, perdida cuando ya no alcanzan; hoy y lo planeado")
    func currentWeek() {
        // Hoy, jueves 22 de octubre, con 1 de 3: quedan jueves a domingo.
        let reachable = MonthCalendar(month: Month.date(10, 1), today: Month.date(10, 22), workouts: [Month.date(10, 19)],
                                      goal: 3, plannedWeekdays: [4, 6], calendar: calendar)
        let week = reachable.weeks[3]
        #expect(week.state == .reachable)
        #expect(week.days[0].state == .trained)
        #expect(week.days[1].state == .missed)
        #expect(week.days[3].state == .today)
        #expect(week.days[4].state == .future)
        #expect(week.days[5].state == .planned)
        #expect(reachable.weeks[4].days[0].state == .future)
        // Domingo 25 con 1 de 3: ya no alcanza.
        let lost = MonthCalendar(month: Month.date(10, 1), today: Month.date(10, 25), workouts: [Month.date(10, 19)], goal: 3,
                                 calendar: calendar)
        #expect(lost.weeks[3].state == .lost)
    }

    @Test("El historial de 17 semanas termina en la semana en curso y no marca días de fuera")
    func lastWeeks() {
        let workouts = Month.days(10, 12, count: 3) + Month.days(10, 19, count: 3)
        let grid = MonthCalendar(weeks: 17, today: Month.date(10, 22), workouts: workouts, goal: 3, calendar: calendar)
        #expect(grid.weeks.count == 17)
        #expect(grid.weeks.last?.start == calendar.startOfDay(for: Month.date(10, 19)))
        #expect(grid.weeks.flatMap { $0.days }.allSatisfy { !$0.outside })
        #expect(grid.weeks[15].state == .met && grid.weeks[16].state == .met)
        #expect(grid.joinsAbove(16))
        #expect(!grid.complete)
    }
}
