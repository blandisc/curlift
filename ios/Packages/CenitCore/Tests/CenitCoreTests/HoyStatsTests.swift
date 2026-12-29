import Foundation
import Testing
@testable import CenitCore

private enum Days {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return calendar
    }

    static func date(_ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    /// `count` entrenamientos en la semana del lunes `monday` (de octubre), desde ese lunes.
    static func week(_ monday: Int, count: Int) -> [Date] {
        week(10, monday, count: count)
    }

    /// Lo mismo en otro mes.
    static func week(_ month: Int, _ monday: Int, count: Int) -> [Date] {
        (0..<count).map { date(month, monday + $0) }
    }
}

@Suite("Hoy v10: semanas seguidas")
struct WeekStreakTests {
    // Hoy es el jueves 29 de octubre de 2026; los lunes de octubre son 5, 12, 19 y 26.
    let today = Days.date(10, 29)

    @Test("Cuenta hacia atrás las semanas que cumplieron; la en curso no rompe si aún no cumple")
    func countsBackwards() {
        let workouts = Days.week(5, count: 3) + Days.week(12, count: 3) + Days.week(19, count: 3) + Days.week(26, count: 2)
        #expect(WeekStreak.current(workouts: workouts, goal: 3, today: today, calendar: Days.calendar) == 3)
    }

    @Test("La semana en curso suma cuando ya cumplió")
    func currentWeekCountsWhenMet() {
        let workouts = Days.week(19, count: 3) + Days.week(26, count: 3)
        #expect(WeekStreak.current(workouts: workouts, goal: 3, today: today, calendar: Days.calendar) == 2)
    }

    @Test("Una semana corta rompe la racha")
    func shortWeekBreaks() {
        let workouts = Days.week(5, count: 3) + Days.week(12, count: 1) + Days.week(19, count: 3)
        #expect(WeekStreak.current(workouts: workouts, goal: 3, today: today, calendar: Days.calendar) == 1)
    }

    @Test("Sin entrenamientos, cero; lo que viene después de hoy no cuenta; meta de 0 vale como 1")
    func edges() {
        #expect(WeekStreak.current(workouts: [], goal: 3, today: today, calendar: Days.calendar) == 0)
        let future = [Days.date(10, 30), Days.date(10, 31), Days.date(11, 1)]
        #expect(WeekStreak.current(workouts: future, goal: 3, today: today, calendar: Days.calendar) == 0)
        #expect(WeekStreak.current(workouts: Days.week(19, count: 1), goal: 0, today: today, calendar: Days.calendar) == 1)
    }

    @Test("Cuántos entrenamientos hubo cada semana, de la más vieja a la en curso")
    func weekCounts() {
        let workouts = Days.week(5, count: 3) + Days.week(19, count: 2) + Days.week(26, count: 1) + [Days.date(10, 31)]
        #expect(WeekStreak.counts(workouts: workouts, weeks: 4, today: today, calendar: Days.calendar) == [3, 0, 2, 1])
        #expect(WeekStreak.counts(workouts: [], weeks: 0, today: today, calendar: Days.calendar).isEmpty)
    }

    @Test("La mejor racha: la serie más larga, aunque hoy esté rota")
    func bestStreak() {
        // Septiembre 7, 14, 21 y 28 cumplen (4 seguidas); octubre 5 no; 12 y 19 cumplen (2); 26, la en curso, aún no.
        let workouts = Days.week(9, 7, count: 3) + Days.week(9, 14, count: 3) + Days.week(9, 21, count: 3)
            + Days.week(9, 28, count: 3) + Days.week(5, count: 1) + Days.week(12, count: 3) + Days.week(19, count: 3)
            + Days.week(26, count: 1)
        #expect(WeekStreak.best(workouts: workouts, goal: 3, today: today, calendar: Days.calendar) == 4)
        #expect(WeekStreak.current(workouts: workouts, goal: 3, today: today, calendar: Days.calendar) == 2)
    }

    @Test("Al volver de una semana en pausa la frase no dice que retomes la racha: sigue viva")
    func outlookAfterAPause() {
        let paused = Days.calendar.dateInterval(of: .weekOfYear, for: Days.date(10, 19))!.start
        let done = Days.week(12, count: 3) + Days.week(26, count: 1)
        #expect(WeekStreak.outlook(workouts: done, goal: 3, today: today, calendar: Days.calendar, excused: [paused]) == .onTrack(left: 2, daysLeft: 4))
    }

    @Test("Cómo va la semana: cumplida, con holgura, en riesgo o ya sin días (jueves: quedan 4)")
    func outlook() {
        func outlook(_ workouts: [Date], goal: Int) -> WeekStreak.Outlook {
            WeekStreak.outlook(workouts: workouts, goal: goal, today: today, calendar: Days.calendar)
        }
        #expect(outlook(Days.week(19, count: 3) + Days.week(26, count: 3), goal: 3) == .met)
        #expect(outlook(Days.week(19, count: 3) + Days.week(26, count: 1), goal: 3) == .onTrack(left: 2, daysLeft: 4))
        #expect(outlook(Days.week(19, count: 5) + Days.week(26, count: 1), goal: 5) == .atRisk(left: 4, daysLeft: 4))
        #expect(outlook(Days.week(19, count: 6) + Days.week(26, count: 1), goal: 6) == .out(left: 5, daysLeft: 4))
        // Hoy ya entrenaste: hoy no suma otra.
        #expect(outlook(Days.week(19, count: 4) + [Days.date(10, 29, hour: 8)], goal: 4) == .atRisk(left: 3, daysLeft: 3))
    }

    @Test("Sin racha: retomas si hubo una mejor; si nunca hubo, empiezas")
    func outlookWithoutStreak() {
        let broken = Days.week(5, count: 3) + Days.week(12, count: 1)
        #expect(WeekStreak.outlook(workouts: broken, goal: 3, today: today, calendar: Days.calendar) == .comeback(best: 1))
        #expect(WeekStreak.outlook(workouts: Days.week(26, count: 1), goal: 3, today: today, calendar: Days.calendar)
            == .start(left: 2))
    }

    @Test("La mejor racha: retomas hoy (actual en 0, la mejor sigue); sin historial, cero; la en curso cuenta si cumplió")
    func bestStreakEdges() {
        let broken = Days.week(5, count: 3) + Days.week(12, count: 3)
        #expect(WeekStreak.current(workouts: broken, goal: 3, today: today, calendar: Days.calendar) == 0)
        #expect(WeekStreak.best(workouts: broken, goal: 3, today: today, calendar: Days.calendar) == 2)
        #expect(WeekStreak.best(workouts: [], goal: 3, today: today, calendar: Days.calendar) == 0)
        let current = Days.week(19, count: 3) + Days.week(26, count: 3)
        #expect(WeekStreak.best(workouts: current, goal: 3, today: today, calendar: Days.calendar) == 2)
        let future = [Days.date(10, 30), Days.date(10, 31), Days.date(11, 1)]
        #expect(WeekStreak.best(workouts: future, goal: 3, today: today, calendar: Days.calendar) == 0)
        #expect(WeekStreak.best(workouts: Days.week(5, count: 1), goal: 0, today: today, calendar: Days.calendar) == 1)
    }
}

@Suite("Hoy v10: próximo récord")
struct NextRecordTests {
    @Test("Banca 100 kg, te faltan 2.5: el de mayor avance hacia su mejor peso más el incremento")
    func picksClosest() throws {
        let pick = try #require(NextRecord.pick([
            .init(exerciseID: "bench-press", best: 97.5, last: 97.5, increment: 2.5),
            .init(exerciseID: "squat", best: 140, last: 130, increment: 2.5),
            .init(exerciseID: "curl", best: 14, last: 12, increment: 2),
        ]))
        #expect(pick.exerciseID == "bench-press")
        #expect(pick.target == 100)
        #expect(pick.remaining == 2.5)
        #expect(abs(pick.progress - 0.975) < 1e-9)
    }

    @Test("En empate de avance, el que pide menos kilos; sin peso no hay candidato")
    func tiesAndEmpty() throws {
        let pick = try #require(NextRecord.pick([
            .init(exerciseID: "a", best: 190, last: 190, increment: 10),
            .init(exerciseID: "b", best: 95, last: 95, increment: 5),
        ]))
        #expect(pick.exerciseID == "b")
        #expect(NextRecord.pick([]) == nil)
        #expect(NextRecord.pick([.init(exerciseID: "dips", best: 0, last: 0, increment: 2.5)]) == nil)
    }
}

@Suite("Hoy v10: mover un día")
struct WeekSwapTests {
    // Lunes Pierna, martes Tirón, jueves Empuje, viernes Pierna, domingo Full body.
    let plan: [Int: String] = [1: "pierna", 2: "tiron", 4: "empuje", 5: "pierna", 7: "full"]

    @Test("Dos días con rutina se intercambian; a un descanso, la rutina se pasa")
    func swaps() {
        let swapped = WeekSwap.apply(plan, swaps: [(from: 4, to: 5)])
        #expect(swapped[4] == "pierna" && swapped[5] == "empuje")
        let moved = WeekSwap.apply(plan, swaps: [(from: 4, to: 6)])
        #expect(moved[4] == nil && moved[6] == "empuje")
        // En orden: el segundo mueve lo que dejó el primero.
        let both = WeekSwap.apply(plan, swaps: [(from: 4, to: 6), (from: 6, to: 7)])
        #expect(both[6] == "full" && both[7] == "empuje" && both[4] == nil)
    }

    @Test("Solo de hoy en adelante, a otro día y nunca a un día hecho")
    func rules() {
        #expect(WeekSwap.canMove(from: 4, to: 5, plan: plan, todayWeekday: 4, done: [1, 2]))
        #expect(WeekSwap.canMove(from: 4, to: 6, plan: plan, todayWeekday: 4, done: [1, 2]))
        #expect(!WeekSwap.canMove(from: 4, to: 2, plan: plan, todayWeekday: 4, done: [1, 2]), "Un día que pasó")
        #expect(!WeekSwap.canMove(from: 4, to: 4, plan: plan, todayWeekday: 4, done: []), "El mismo día")
        #expect(!WeekSwap.canMove(from: 6, to: 7, plan: plan, todayWeekday: 4, done: []), "El origen es descanso")
        #expect(!WeekSwap.canMove(from: 5, to: 7, plan: plan, todayWeekday: 4, done: [7]), "El destino ya está hecho")
    }
}
