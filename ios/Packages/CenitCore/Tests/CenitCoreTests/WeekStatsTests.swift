import Foundation
import Testing
@testable import CenitCore

/// La semana del diseño: lunes Pierna, martes Tirón, miércoles Full body hechos; jueves (hoy) Empuje; sábado Tirón.
private enum Week {
    static let sessions: [WeekSession<String>] = [
        WeekSession(weekday: 1, kind: "pierna", status: .done, minutes: 60, kilocalories: 430),
        WeekSession(weekday: 2, kind: "tiron", status: .done, minutes: 50, kilocalories: 380),
        WeekSession(weekday: 3, kind: "full", status: .done, minutes: 45, kilocalories: 430),
        WeekSession(weekday: 4, kind: "empuje", status: .today, minutes: 55, kilocalories: 410),
        WeekSession(weekday: 6, kind: "tiron", status: .planned, minutes: 50, kilocalories: 380),
    ]

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return calendar
    }

    static func date(_ month: Int, _ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }
}

@Suite("La semana en Entrenar")
struct WeekProgressTests {
    @Test("Minutos: 155 de 250 y con lo que toca hoy y el sábado llegas a 260")
    func minutes() {
        let week = WeekProgress(sessions: Week.sessions, metric: .minutes, goal: 250)
        #expect(week.done == 155)
        #expect(week.pending == 105)
        #expect(week.projected == 260)
        #expect(week.reachesGoal)
        #expect(week.shortfall == 0)
        #expect(week.remaining == 95)
        #expect(week.pendingWeekdays == [4, 6])
        #expect(week.includesToday)
        #expect(abs(week.goalFraction - 250.0 / 260) < 1e-9)
        #expect(week.segments.map(\.state) == [.done, .done, .done, .today, .planned])
        #expect(week.segments.map(\.weight) == [60, 50, 45, 55, 50])
    }

    @Test("Entrenamientos: 3 de 5 y llegas a 5; cada tramo pesa uno")
    func workouts() {
        let week = WeekProgress(sessions: Week.sessions, metric: .workouts, goal: 5)
        #expect(week.done == 3)
        #expect(week.projected == 5)
        #expect(week.reachesGoal)
        #expect(week.goalFraction == 1)
        #expect(Set(week.segments.map(\.weight)) == [1])
    }

    @Test("Calorías: 1,240 de 2,000 y llegas a 2,030")
    func calories() {
        let week = WeekProgress(sessions: Week.sessions, metric: .calories, goal: 2000)
        #expect(week.done == 1240)
        #expect(week.projected == 2030)
        #expect(week.reachesGoal)
    }

    @Test("Si lo que toca no alcanza, falta un tramo gris y la meta queda al final")
    func shortOfGoal() {
        let week = WeekProgress(sessions: Array(Week.sessions.prefix(4)), metric: .minutes, goal: 250)
        #expect(!week.reachesGoal)
        #expect(week.shortfall == 40)
        #expect(week.segments.last?.state == .missing)
        #expect(week.segments.last?.weight == 40)
        #expect(week.goalFraction == 1)
        #expect(week.pendingWeekdays == [4])
    }

    @Test("Sin nada planeado ni hecho, todo es lo que falta")
    func empty() {
        let week = WeekProgress<String>(sessions: [], metric: .minutes, goal: 250)
        #expect(week.done == 0)
        #expect(week.segments.count == 1)
        #expect(week.segments[0].state == .missing)
        #expect(week.pendingWeekdays.isEmpty)
        let zero = WeekProgress<String>(sessions: [], metric: .minutes, goal: 0)
        #expect(zero.goalFraction == 1)
        #expect(zero.segments.isEmpty)
    }

    @Test("Lo hecho va primero dentro de un mismo día")
    func ordering() {
        let sessions = [WeekSession(weekday: 4, kind: "empuje", status: .today, minutes: 55, kilocalories: 0),
                        WeekSession(weekday: 4, kind: "rapido", status: .done, minutes: 20, kilocalories: 0),
                        WeekSession(weekday: 1, kind: "pierna", status: .done, minutes: 60, kilocalories: 0)]
        let week = WeekProgress(sessions: sessions, metric: .minutes, goal: 100)
        #expect(week.sessions.map(\.kind) == ["pierna", "rapido", "empuje"])
    }
}

@Suite("Series por músculo")
struct MuscleVolumeTests {
    typealias Sets = MuscleSets<String, String>

    @Test("Lo hecho en el color de cada sesión, lo que toca después, contra el mínimo de 10")
    func rows() {
        let volume = MuscleVolume(
            muscles: ["pecho", "espalda", "hombros", "core"],
            done: [Sets(muscle: "espalda", kind: "tiron", sets: 8), Sets(muscle: "pecho", kind: "full", sets: 3),
                   Sets(muscle: "espalda", kind: "full", sets: 3), Sets(muscle: "hombros", kind: "tiron", sets: 2),
                   Sets(muscle: "core", kind: "pierna", sets: 2), Sets(muscle: "core", kind: "full", sets: 2)],
            planned: [Sets(muscle: "pecho", kind: "empuje", sets: 8), Sets(muscle: "hombros", kind: "empuje", sets: 4),
                      Sets(muscle: "espalda", kind: "tiron", sets: 8)],
            goal: 10)
        let byMuscle = Dictionary(uniqueKeysWithValues: volume.rows.map { ($0.muscle, $0) })
        #expect(byMuscle["pecho"]?.count == 11)
        #expect(byMuscle["pecho"]?.done == ["full", "full", "full"])
        #expect(byMuscle["espalda"]?.done == Array(repeating: "tiron", count: 8) + Array(repeating: "full", count: 3))
        #expect(byMuscle["espalda"]?.count == 19)
        #expect(byMuscle["hombros"]?.count == 6)
        #expect(byMuscle["core"]?.count == 4)
        #expect(volume.shortRows.map(\.muscle) == ["hombros", "core"])
        #expect(volume.doneTotal == 20)
        #expect(volume.plannedTotal == 20)
    }

    @Test("Un músculo sin series aparece vacío y corto")
    func emptyMuscle() {
        let volume = MuscleVolume<String, String>(muscles: ["brazos"], done: [], planned: [], goal: 10)
        #expect(volume.rows.count == 1)
        #expect(volume.rows[0].count == 0)
        #expect(volume.isShort(volume.rows[0]))
        let met = MuscleVolume(muscles: ["piernas"], done: [Sets(muscle: "piernas", kind: "pierna", sets: 10)], planned: [], goal: 10)
        #expect(met.shortRows.isEmpty)
    }

    @Test("La zona buena va del mínimo al doble: 20 cuenta como parejo y 21 ya es de más")
    func zone() {
        let volume = MuscleVolume(
            muscles: ["piernas", "pecho", "core"],
            done: [Sets(muscle: "piernas", kind: "pierna", sets: 21), Sets(muscle: "pecho", kind: "empuje", sets: 20),
                   Sets(muscle: "core", kind: "full", sets: 9)],
            planned: [], goal: 10)
        #expect(volume.ceiling == 20)
        #expect(volume.rows.map(volume.level) == [.over, .even, .short])
        #expect(volume.overRows.map(\.muscle) == ["piernas"])
    }
}

@Suite("Constancia")
struct ConsistencyTests {
    @Test("17 semanas de lunes a domingo; la última es la de hoy y lo que no ha pasado queda vacío")
    func grid() {
        let today = Week.date(10, 22, hour: 9)
        let workouts: [(date: Date, kind: String)] = [
            (Week.date(10, 19, hour: 19), "pierna"), (Week.date(10, 20, hour: 19), "tiron"), (Week.date(10, 21, hour: 19), "full"),
            (Week.date(7, 1, hour: 19), "full"), (Week.date(6, 1, hour: 19), "pierna"),
        ]
        let grid = ConsistencyCalendar(today: today, weeks: 17, calendar: Week.calendar, workouts: workouts, todayPlan: "empuje")
        #expect(grid.columns.count == 17)
        #expect(grid.columns.allSatisfy { $0.count == 7 })
        // La primera columna empieza el lunes 29 de junio, como el diseño.
        #expect(Week.calendar.isDate(grid.columns[0][0].date, inSameDayAs: Week.date(6, 29)))
        let last = grid.columns[16]
        #expect(last[0].cell == .done("pierna"))
        #expect(last[2].cell == .done("full"))
        #expect(last[3].cell == .today("empuje"))
        #expect(last[4].cell == .future)
        #expect(last[6].cell == .future)
        #expect(grid.columns[0][2].cell == .done("full"))
        #expect(grid.columns[0][0].cell == .rest)
        // Lo de antes del calendario no cuenta.
        #expect(grid.activeDays == 4)
        #expect(grid.activeWeeks == 2)
        // Los meses: julio, agosto y septiembre; octubre ya no cabe con sus cuatro columnas.
        let months = grid.months.map { Week.calendar.component(.month, from: $0.date) }
        #expect(months == [7, 8, 9])
        #expect(grid.months.map(\.column) == [1, 5, 10])
        #expect(grid.day(on: Week.date(10, 21, hour: 12), calendar: Week.calendar)?.cell == .done("full"))
    }

    @Test("Hoy ya entrenado se ve hecho; hoy de descanso queda sin tipo")
    func todayStates() {
        let today = Week.date(10, 22, hour: 20)
        let done = ConsistencyCalendar(today: today, weeks: 2, calendar: Week.calendar,
                                       workouts: [(Week.date(10, 22, hour: 9), "empuje")], todayPlan: "empuje")
        #expect(done.columns[1][3].cell == .done("empuje"))
        let rest = ConsistencyCalendar<String>(today: today, weeks: 2, calendar: Week.calendar, workouts: [], todayPlan: nil)
        #expect(rest.columns[1][3].cell == .today(nil))
        // Con un calendario que empieza en domingo, las filas siguen siendo de lunes a domingo.
        var sunday = Week.calendar
        sunday.firstWeekday = 1
        let us = ConsistencyCalendar<String>(today: today, weeks: 1, calendar: sunday, workouts: [], todayPlan: nil)
        #expect(sunday.component(.weekday, from: us.columns[0][0].date) == 2)
    }
}
