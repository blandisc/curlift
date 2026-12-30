import Foundation
import Testing
@testable import CenitCore

/// Sesiones completas del programa del diseño en las semanas y días dados (cada día en su día preferido de esa semana de
/// calendario; la semana 1 es la del 7 de septiembre).
private func records(_ done: [(week: Int, day: String)], dates: [String: Date] = [:]) -> [ProgramSessionRecord] {
    let program = ProgramFixture.program
    return done.map { week, dayID in
        let weekday = program.day(dayID)?.preferredWeekday ?? 1
        let date = dates["\(week)-\(dayID)"]
            ?? ProgramFixture.calendar.date(byAdding: .day, value: (week - 1) * 7 + weekday - 1, to: ProgramFixture.date(9, 7))!
        return ProgramSessionRecord(date: date, week: week, dayID: dayID, workingDone: 10, workingPlanned: 10)
    }
}

private func status(_ records: [ProgramSessionRecord], paused: Bool = false, today: Date = ProgramFixture.today) -> ProgramStatus {
    var enrollment = ProgramEnrollment(id: "r1", programID: "epp", startedAt: ProgramFixture.date(9, 7))
    if paused { enrollment.pausedAt = ProgramFixture.date(10, 20) }
    return ProgramSchedule.status(program: ProgramFixture.program, enrollment: enrollment, records: records, today: today,
                                  calendar: ProgramFixture.calendar)
}

/// Las semanas 1 a 5 completas (el 7 de septiembre al 11 de octubre).
private let fiveWeeks: [(week: Int, day: String)] = (1...5).flatMap { w in ["pierna", "tiron", "empuje"].map { (w, $0) } }

@Suite("Hoy con programa: la semana de calendario")
struct ProgramCalendarTests {
    let program = ProgramFixture.program
    let calendar = ProgramFixture.calendar

    @Test("El intercambio conserva fechas, identidades, rotación y sesiones hechas",
          arguments: [[5, 3, 1], [3, 1, 5], [4, 2, 1]])
    func exchangedDays(_ slots: [Int]) throws {
        let monday = ProgramFixture.date(9, 7)
        var swapped = program
        swapped.rotation = Array(program.days.prefix(2))
        for i in swapped.days.indices { swapped.days[i].preferredWeekday = slots[i] }
        let expected = Dictionary(uniqueKeysWithValues: zip(slots, program.days.map(\.id)))
        let enrollment = ProgramEnrollment(id: "r", programID: program.id, startedAt: monday)
        let first = try #require(expected[1])
        let state = ProgramSchedule.status(program: swapped, enrollment: enrollment, records: [], today: monday, calendar: calendar)
        #expect(state.nextDayID == first)
        let today = ProgramEngine.today(program: swapped, status: state, today: monday, calendar: calendar)
        #expect(today?.day.id == first && today?.isScheduledToday == true)
        for offset in 0...1 {
            let projected = try #require(ProgramCalendar.projection(program: swapped, status: state, today: monday,
                                                                    calendar: calendar, weekOffset: offset))
            #expect(projected.week == offset + 1)
            #expect(projected.days == expected)
            let index = try #require(slots.firstIndex(of: 1))
            #expect(swapped.inWeek(projected.week).day(first)?.name == program.days[(index + offset) % 2].name)
        }
        let record = ProgramSessionRecord(date: monday, week: 1, dayID: first, workingDone: 3, workingPlanned: 3)
        let after = ProgramSchedule.status(program: swapped, enrollment: enrollment, records: [record], today: monday, calendar: calendar)
        #expect(after.completedSessions == 1)
        #expect(after.nextDayID == expected[slots.sorted()[1]])
        #expect(ProgramCalendar.upcoming(program: swapped, status: after, today: monday, calendar: calendar) == expected.filter { $0.key != 1 })
    }

    @Test("Al día: el jueves toca Empuje B, como su día preferido")
    func onSchedule() {
        // Semana del 19 de octubre = semana 7 del calendario; el programa va en la 6 (lunes y martes hechos).
        let dates = ["6-pierna": ProgramFixture.date(10, 19), "6-tiron": ProgramFixture.date(10, 20)]
        let s = status(records(fiveWeeks + [(6, "pierna"), (6, "tiron")], dates: dates))
        #expect(ProgramCalendar.upcoming(program: program, status: s, today: ProgramFixture.today, calendar: calendar) == [4: "empuje"])
    }

    @Test("Atrasado: el martes no se hizo, el jueves toca Tirón A y Empuje B pasa al viernes")
    func late() {
        let dates = ["6-pierna": ProgramFixture.date(10, 19)]
        let s = status(records(fiveWeeks + [(6, "pierna")], dates: dates))
        let week = ProgramCalendar.upcoming(program: program, status: s, today: ProgramFixture.today, calendar: calendar)
        #expect(week == [4: "tiron", 5: "empuje"])
        #expect(ProgramEngine.today(program: program, status: s, today: ProgramFixture.today, calendar: calendar)?.day.id == "tiron")
    }

    @Test("Hoy ya se entrenó: lo que sigue empieza mañana")
    func doneToday() {
        let dates = ["6-pierna": ProgramFixture.date(10, 19), "6-tiron": ProgramFixture.date(10, 22, hour: 8)]
        let s = status(records(fiveWeeks + [(6, "pierna"), (6, "tiron")], dates: dates))
        #expect(ProgramCalendar.upcoming(program: program, status: s, today: ProgramFixture.today, calendar: calendar) == [5: "empuje"])
        #expect(ProgramEngine.today(program: program, status: s, today: ProgramFixture.today, calendar: calendar)?.isScheduledToday == false)
    }

    @Test("La semana del programa se cerró esta semana: la siguiente empieza el lunes que entra")
    func closedThisWeek() {
        let dates = ["6-pierna": ProgramFixture.date(10, 19), "6-tiron": ProgramFixture.date(10, 20),
                     "6-empuje": ProgramFixture.date(10, 21)]
        let s = status(records(fiveWeeks + [(6, "pierna"), (6, "tiron"), (6, "empuje")], dates: dates))
        #expect(s.currentWeek == 7)
        #expect(ProgramCalendar.upcoming(program: program, status: s, today: ProgramFixture.today, calendar: calendar).isEmpty)
    }

    @Test("Volver tras una semana sin entrenar: la semana del programa empieza hoy")
    func afterGap() {
        let s = status(records(fiveWeeks))
        #expect(s.currentWeek == 6)
        let week = ProgramCalendar.upcoming(program: program, status: s, today: ProgramFixture.today, calendar: calendar)
        #expect(week == [4: "pierna", 5: "tiron", 6: "empuje"])
        #expect(ProgramEngine.today(program: program, status: s, today: ProgramFixture.today, calendar: calendar)?.isScheduledToday == true)
    }

    @Test("No se copia el retraso a la semana siguiente ni se repite la sesión del domingo")
    func forecastAcrossWeeks() {
        let current = status(records(fiveWeeks))
        let sunday = ProgramFixture.date(10, 25)
        #expect(ProgramCalendar.forecast(program: program, status: current, today: ProgramFixture.today,
                                         calendar: calendar, weekOffset: 1) == [1: "pierna", 2: "tiron", 4: "empuje"])
        let done = status(records(fiveWeeks + [(6, "pierna")], dates: ["6-pierna": sunday]), today: sunday)
        #expect(ProgramCalendar.forecast(program: program, status: done, today: sunday,
                                         calendar: calendar, weekOffset: 1) == [2: "tiron", 4: "empuje"])
        #expect(ProgramCalendar.forecast(program: program, status: current, today: ProgramFixture.today,
                                         calendar: calendar, weekOffset: program.weeksCount) == nil)
    }

    @Test("En pausa no reparte nada")
    func paused() {
        let s = status(records(fiveWeeks), paused: true)
        #expect(ProgramCalendar.upcoming(program: program, status: s, today: ProgramFixture.today, calendar: calendar).isEmpty)
    }
}

@Suite("El Training Max sube al cerrar el ciclo")
struct TrainingMaxCycleTests {
    /// 5/3/1 de cuatro semanas, una sentadilla con TM 140.
    let program = Program(
        id: "531", name: ProgramText("5/3/1"), weeksCount: 8,
        days: [ProgramDay(id: "sentadilla", name: ProgramText("Sentadilla"), trainingType: "pierna", preferredWeekday: 1,
                          exercises: [ProgramExercise(exerciseKey: "squat", sets: 3, reps: 5,
                                                      rule: .percentOfTrainingMax(weeks: PercentWeek.wendler,
                                                                                  cycleIncrement: 5, minimumAMRAPReps: 1))])],
        cycleLength: 4)

    func status(weeksDone: Int) -> ProgramStatus {
        let records = (0..<weeksDone).map { w in
            ProgramSessionRecord(date: ProgramFixture.calendar.date(byAdding: .day, value: w * 7, to: ProgramFixture.date(9, 7))!, week: w + 1, dayID: "sentadilla", workingDone: 3,
                                 workingPlanned: 3)
        }
        return ProgramSchedule.status(program: program,
                                      enrollment: ProgramEnrollment(id: "r", programID: "531", startedAt: ProgramFixture.date(9, 7)),
                                      records: records, today: ProgramFixture.today, calendar: ProgramFixture.calendar)
    }

    @Test("Sube 5 kg si la AMRAP de la semana 3 llegó, con su porqué")
    func increases() throws {
        let amraps = [ProgramAMRAP(exerciseKey: "squat", week: 1, weight: 120, reps: 8),
                      ProgramAMRAP(exerciseKey: "squat", week: 3, weight: 135, reps: 3)]
        let result = TrainingMaxCycle.apply(program: program, status: status(weeksDone: 4), trainingMaxes: ["squat": 140],
                                            applied: [], amraps: amraps)
        #expect(result.trainingMaxes["squat"] == 145)
        let update = try #require(result.updates.first)
        #expect(update.cycle == 1)
        #expect(update.change == .increase)
        #expect(update.reason.trigger == .trainingMaxCycle(previous: 140, amrapReps: 3, minimum: 1))
        #expect(update.reason.input == [SetPerformance(weight: 135, reps: 3)])
        #expect(result.applied == ["squat#1"])
    }

    @Test("Se queda si la AMRAP no llegó (o no se hizo)")
    func holds() {
        let missed = TrainingMaxCycle.apply(program: program, status: status(weeksDone: 4), trainingMaxes: ["squat": 140],
                                            applied: [], amraps: [ProgramAMRAP(exerciseKey: "squat", week: 3, weight: 135, reps: 0)])
        #expect(missed.trainingMaxes["squat"] == 140)
        #expect(missed.updates.first?.change == .hold)
        let none = TrainingMaxCycle.apply(program: program, status: status(weeksDone: 4), trainingMaxes: ["squat": 140],
                                          applied: [], amraps: [])
        #expect(none.trainingMaxes["squat"] == 140)
    }

    @Test("El cambio guarda la fecha del cierre y dice si subió hoy, esta semana o antes")
    func recency() throws {
        let closed = ProgramFixture.date(10, 22)
        let result = TrainingMaxCycle.apply(program: program, status: status(weeksDone: 4), trainingMaxes: ["squat": 140],
                                            applied: [], amraps: [ProgramAMRAP(exerciseKey: "squat", week: 3, weight: 135, reps: 4)],
                                            date: closed)
        let update = try #require(result.updates.first)
        #expect(update.date == closed)
        #expect(update.amrap?.reps == 4)
        #expect(update.amrap?.minimum == 1)
        let calendar = ProgramFixture.calendar
        let day: TimeInterval = 86_400
        #expect(update.recency(now: closed.addingTimeInterval(3600), calendar: calendar) == .today)
        #expect(update.recency(now: closed.addingTimeInterval(2 * day), calendar: calendar) == .thisWeek)
        #expect(update.recency(now: closed.addingTimeInterval(7 * day), calendar: calendar) == nil)
        #expect(update.recency(now: closed.addingTimeInterval(-day), calendar: calendar) == nil)
        var undated = update
        undated.date = nil
        #expect(undated.recency(now: closed, calendar: calendar) == nil)
        // Lo guardado antes (sin fecha) se sigue leyendo.
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(update)) as! [String: Any]
        json["date"] = nil
        let old = try JSONDecoder().decode(TrainingMaxUpdate.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.date == nil)
        #expect(old.trainingMax == 145)
    }

    @Test("No cambia antes de cerrar el ciclo y nunca se aplica dos veces")
    func once() {
        let amraps = [ProgramAMRAP(exerciseKey: "squat", week: 3, weight: 135, reps: 4)]
        let open = TrainingMaxCycle.apply(program: program, status: status(weeksDone: 3), trainingMaxes: ["squat": 140],
                                          applied: [], amraps: amraps)
        #expect(open.updates.isEmpty)
        let first = TrainingMaxCycle.apply(program: program, status: status(weeksDone: 5), trainingMaxes: ["squat": 140],
                                           applied: [], amraps: amraps)
        let second = TrainingMaxCycle.apply(program: program, status: status(weeksDone: 5), trainingMaxes: first.trainingMaxes,
                                            applied: first.applied, amraps: amraps)
        #expect(first.trainingMaxes["squat"] == 145)
        #expect(second.updates.isEmpty)
        #expect(second.trainingMaxes["squat"] == 145)
    }

    @Test("Sin ciclo declarado, el largo es el de la tabla (cuatro semanas)")
    func tableLength() {
        let rule = ProgressionRule.percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5)
        #expect(TrainingMaxCycle.cycleLength(program: ProgramFixture.program, rule: rule) == 4)
        #expect(TrainingMaxCycle.cycleLength(program: ProgramFixture.program, rule: .linear(increment: 2.5)) == nil)
    }
}
