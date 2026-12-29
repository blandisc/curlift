import Foundation
import Testing
@testable import CenitCore

/// Un historial chico para Progreso: press banca y sentadilla que suben, dominadas que aparecen tarde.
private enum History {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return calendar
    }

    static func date(_ month: Int, _ day: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 19))!
    }

    static func work(_ id: String, _ weight: Double, _ reps: Int, count: Int = 3) -> [LoggedSet] {
        Array(repeating: LoggedSet(exerciseID: id, kind: .normal, performance: SetPerformance(weight: weight, reps: reps)), count: count)
    }

    static func workout(_ id: Int, _ date: Date, _ kind: String = "empuje", _ sets: [LoggedSet]) -> LoggedWorkout<Int, String> {
        LoggedWorkout(id: id, startedAt: date, duration: 55 * 60, kind: kind, sets: sets)
    }

    /// Julio a octubre: press banca de 80 a 100, sentadilla de 100 a 120.
    static let workouts: [LoggedWorkout<Int, String>] = [
        workout(1, date(7, 1), "empuje", [LoggedSet(exerciseID: "bench", kind: .warmup, performance: SetPerformance(weight: 60, reps: 10))]
            + work("bench", 80, 6)),
        workout(2, date(7, 2), "pierna", work("squat", 100, 5)),
        workout(3, date(8, 15), "empuje", work("bench", 90, 6)),
        workout(4, date(8, 16), "pierna", work("squat", 110, 5)),
        workout(5, date(10, 15), "pierna", work("squat", 110, 5)),
        workout(6, date(10, 20), "tiron", work("pullup", 10, 8)),
        workout(7, date(10, 22), "empuje", work("bench", 100, 6) + work("incline", 34, 10)),
    ]
}

@Suite("Progreso: periodo")
struct ProgressPeriodTests {
    @Test("Mes, 3 meses y año cuentan hacia atrás desde hoy; Todo, desde la primera sesión")
    func starts() {
        let now = History.date(10, 22)
        let calendar = History.calendar
        let first = History.date(3, 4, year: 2024)
        #expect(ProgressPeriod.month.start(endingAt: now, firstDate: first, calendar: calendar)
                == calendar.startOfDay(for: History.date(9, 22)))
        #expect(ProgressPeriod.threeMonths.start(endingAt: now, firstDate: first, calendar: calendar)
                == calendar.startOfDay(for: History.date(7, 22)))
        #expect(ProgressPeriod.year.start(endingAt: now, firstDate: first, calendar: calendar)
                == calendar.startOfDay(for: History.date(10, 22, year: 2025)))
        #expect(ProgressPeriod.all.start(endingAt: now, firstDate: first, calendar: calendar) == calendar.startOfDay(for: first))
    }
}

@Suite("Progreso: tu fuerza")
struct StrengthTrendTests {
    @Test("Promedia cuánto subió cada marca que existe desde el principio; las dominadas, que llegan tarde, no")
    func averageOfChanges() throws {
        let calendar = History.calendar
        let trend = StrengthTrend(workouts: History.workouts, lifts: ["bench", "squat", "deadlift", "pullup"],
                                  start: History.date(7, 10), end: History.date(10, 22), step: DateComponents(day: 7), calendar: calendar)
        #expect(trend.lifts == ["bench", "squat"])
        // El primer punto vale 100 y el último es hoy.
        #expect(abs(try #require(trend.points.first?.value) - 100) < 1e-9)
        #expect(trend.points.last?.date == History.date(10, 22))
        let change = try #require(trend.change)
        #expect(change > 0.1 && change < 0.3)
    }

    @Test("Cada levantamiento pesa igual: si uno sube 20 % y otro no cambia, la fuerza sube cerca de 10 %")
    func equalWeight() throws {
        let workouts = [History.workout(1, History.date(9, 1), "pierna", History.work("deadlift", 200, 5)),
                        History.workout(2, History.date(9, 1), "empuje", History.work("bench", 50, 5)),
                        History.workout(3, History.date(9, 28), "empuje", History.work("bench", 60, 5)),
                        History.workout(4, History.date(9, 28), "pierna", History.work("deadlift", 200, 5))]
        let trend = StrengthTrend(workouts: workouts, lifts: ["bench", "deadlift"], start: History.date(9, 2), end: History.date(10, 1),
                                  step: DateComponents(day: 7), calendar: History.calendar)
        let change = try #require(trend.change)
        #expect(abs(change - (sqrt(1.2) - 1)) < 0.005)
    }

    @Test("Un mal día no baja la curva: cuenta la mejor marca de las últimas tres semanas")
    func badDay() throws {
        let workouts = [History.workout(1, History.date(9, 1), "empuje", History.work("bench", 100, 5)),
                        History.workout(2, History.date(9, 20), "empuje", History.work("bench", 105, 5)),
                        History.workout(3, History.date(9, 27), "empuje", History.work("bench", 90, 5))]
        let trend = StrengthTrend(workouts: workouts, lifts: ["bench"], start: History.date(9, 2), end: History.date(10, 1),
                                  step: DateComponents(day: 7), calendar: History.calendar)
        #expect(try #require(trend.change) > 0)
    }

    @Test("Perder fuerza de verdad sí baja la curva: pasadas tres semanas, la marca vieja ya no cuenta")
    func realLoss() throws {
        let workouts = [History.workout(1, History.date(9, 1), "empuje", History.work("bench", 100, 5)),
                        History.workout(2, History.date(9, 28), "empuje", History.work("bench", 90, 5))]
        let trend = StrengthTrend(workouts: workouts, lifts: ["bench"], start: History.date(9, 2), end: History.date(10, 1),
                                  step: DateComponents(day: 7), calendar: History.calendar)
        #expect(try #require(trend.change) < 0)
    }

    @Test("En las dominadas cuenta el cuerpo: de 5 a 7.5 kg de lastre con 75 kg de cuerpo es poco más de 3 %")
    func bodyLoad() throws {
        let workouts = [History.workout(1, History.date(9, 1), "tiron", History.work("pullup", 5, 6)),
                        History.workout(2, History.date(9, 28), "tiron", History.work("pullup", 7.5, 6))]
        let trend = StrengthTrend(workouts: workouts, lifts: ["pullup"], start: History.date(9, 2), end: History.date(10, 1),
                                  step: DateComponents(day: 7), calendar: History.calendar, bodyLoad: ["pullup": 75])
        let change = try #require(trend.change)
        #expect(abs(change - (82.5 / 80 - 1)) < 0.005)
    }

    @Test("Relativa a tu peso: la mejor marca de tres semanas entre tu peso; en dominadas cuenta el cuerpo")
    func relativeToBody() throws {
        let workouts = [History.workout(1, History.date(9, 20), "empuje", History.work("bench", 100, 1)),
                        History.workout(2, History.date(9, 25), "tiron", History.work("pullup", 0, 1)),
                        History.workout(3, History.date(8, 1), "pierna", History.work("squat", 140, 1))]
        let ratios = StrengthTrend.relative(workouts: workouts, lifts: ["bench", "squat", "pullup"], bodyweightLifts: ["pullup"],
                                            bodyMass: 80, end: History.date(10, 1), calendar: History.calendar)
        #expect(ratios.map(\.lift) == ["bench", "pullup"])
        #expect(abs(try #require(ratios.first?.ratio) - 1.25) < 0.01)
        #expect(abs(try #require(ratios.last?.ratio) - 1.0) < 0.01)
    }

    @Test("Las series de más de 12 reps no cuentan para la marca")
    func highReps() {
        let workouts = [History.workout(1, History.date(9, 1), "empuje", History.work("bench", 40, 20))]
        let trend = StrengthTrend(workouts: workouts, lifts: ["bench"], start: History.date(9, 2), end: History.date(10, 1),
                                  step: DateComponents(day: 7), calendar: History.calendar)
        #expect(trend.points.isEmpty)
    }

    @Test("Sin marcas al principio, la curva empieza cuando las hay")
    func shortHistory() {
        let trend = StrengthTrend(workouts: History.workouts, lifts: ["pullup"], start: History.date(7, 1), end: History.date(10, 22),
                                  step: DateComponents(day: 7), calendar: History.calendar)
        #expect(trend.lifts == ["pullup"])
        #expect(trend.points.allSatisfy { $0.date >= History.date(10, 20) })
        #expect(trend.change == 0)
    }

    @Test("El último punto de la semana no va pegado al de hoy: a menos de tres días se salta", arguments: [(1, 5), (2, 5), (3, 6)])
    func lastWeeklyPointNearToday(days: Int, count: Int) {
        let workouts = [History.workout(1, History.date(9, 1), "empuje", History.work("bench", 100, 5)),
                        History.workout(2, History.date(9, 30), "empuje", History.work("bench", 110, 5))]
        // Los puntos de cada semana: 2, 9, 16, 23 y 30 de septiembre.
        let end = History.calendar.date(byAdding: .day, value: days, to: History.date(9, 30))!
        let trend = StrengthTrend(workouts: workouts, lifts: ["bench"], start: History.date(9, 2), end: end,
                                  step: DateComponents(day: 7), calendar: History.calendar)
        #expect(trend.points.count == count)
        #expect(trend.points.first?.date == History.date(9, 2) && trend.points.last?.date == end)
    }

    @Test("Con menos de tres días de periodo, el primer punto se queda")
    func firstPointStays() {
        let workouts = [History.workout(1, History.date(9, 1), "empuje", History.work("bench", 100, 5))]
        let trend = StrengthTrend(workouts: workouts, lifts: ["bench"], start: History.date(9, 30), end: History.date(10, 1),
                                  step: DateComponents(day: 7), calendar: History.calendar)
        #expect(trend.points.map(\.date) == [History.date(9, 30), History.date(10, 1)])
    }

    @Test("Sin historial no hay curva")
    func empty() {
        let trend = StrengthTrend(workouts: [LoggedWorkout<Int, String>](), lifts: ["bench"], start: History.date(7, 1),
                                  end: History.date(10, 22), step: DateComponents(day: 7), calendar: History.calendar)
        #expect(trend.points.isEmpty)
        #expect(trend.change == nil)
    }
}

@Suite("Progreso: récords")
struct RecordTimelineTests {
    @Test("Cada sesión se revisa contra todo lo anterior; la primera vez no es récord")
    func perWorkout() {
        let timeline = RecordTimeline(workouts: History.workouts)
        #expect(timeline.recordExercises(in: 1).isEmpty)
        #expect(timeline.recordExercises(in: 3) == ["bench"])
        #expect(timeline.recordExercises(in: 5).isEmpty)  // 110 × 5 igual que antes: un empate no es récord
        #expect(timeline.recordExercises(in: 7) == ["bench"])  // el inclinado es primera vez
        #expect(timeline.recordCounts[7] == 1)
    }

    @Test("Récords recientes: uno por sesión, lo más nuevo primero, con el tipo de mayor prioridad")
    func recent() throws {
        let timeline = RecordTimeline(workouts: History.workouts)
        let recent = timeline.recent(since: History.date(7, 22), limit: 3)
        #expect(recent.map(\.workoutID) == [7, 4, 3])
        let latest = try #require(recent.first)
        #expect(latest.exerciseID == "bench")
        #expect(latest.recordKinds.first == .heaviestWeight)
        #expect(latest.performance == SetPerformance(weight: 100, reps: 6))
        #expect(latest.previous == SetPerformance(weight: 90, reps: 6))
        #expect(timeline.recent(since: History.date(10, 1), limit: 3).map(\.workoutID) == [7])
    }

    @Test("Tus récords: uno por ejercicio en cada sesión, lo más nuevo primero, y desde una fecha")
    func highlights() throws {
        let timeline = RecordTimeline(workouts: History.workouts)
        let all = timeline.highlights()
        // Una fila por ejercicio con récord en cada sesión (no una por sesión, como los recientes).
        #expect(all.count == timeline.recordCounts.values.reduce(0, +))
        #expect(all.map(\.date) == all.map(\.date).sorted(by: >))
        let latest = try #require(all.first)
        #expect(latest.workoutID == 7)
        #expect(latest.performance == SetPerformance(weight: 100, reps: 6))
        #expect(latest.previous == SetPerformance(weight: 90, reps: 6))
        #expect(timeline.highlights(since: History.date(10, 1)).map(\.workoutID) == [7])
        #expect(timeline.highlights(since: History.date(12, 1)).isEmpty)
    }

    @Test("Borrar la sesión que tenía la marca recalcula los récords de las siguientes")
    func deletingRecomputes() {
        let without = History.workouts.filter { $0.id != 4 }
        let timeline = RecordTimeline(workouts: without)
        // Sin los 110 × 5 de agosto, los 110 × 5 de octubre ya son récord.
        #expect(timeline.recordExercises(in: 5) == ["squat"])
    }
}

@Suite("Progreso: series por semana")
struct WeeklySetAverageTests {
    @Test("El promedio por semana del periodo, sin calentamiento, con todos los músculos aunque no tengan series")
    func average() throws {
        let muscles = ["bench": "pecho", "incline": "pecho", "squat": "piernas", "pullup": "espalda"]
        let start = History.date(9, 22)
        let end = History.date(10, 22)
        let average = WeeklySetAverage(workouts: History.workouts, muscles: ["pecho", "espalda", "piernas", "core"],
                                       start: start, end: end) { muscles[$0] }
        let weeks = end.timeIntervalSince(start) / (7 * 24 * 3600)
        #expect(abs(average.weeks - weeks) < 1e-9)
        let byMuscle = Dictionary(uniqueKeysWithValues: average.rows.map { ($0.muscle, $0.perWeek) })
        #expect(abs(try #require(byMuscle["pecho"]) - 6 / weeks) < 1e-9)
        #expect(abs(try #require(byMuscle["piernas"]) - 3 / weeks) < 1e-9)
        #expect(byMuscle["core"] == 0)
        #expect(average.rows.map(\.muscle) == ["pecho", "espalda", "piernas", "core"])
        #expect(average.shortRows(goal: 10).count == 4)
    }
}

@Suite("Historial agrupado")
struct HistoryGroupingTests {
    @Test("Por mes, de lo más nuevo a lo más viejo")
    func byMonth() {
        let groups = HistoryGrouping.byMonth(History.workouts, date: \.startedAt, calendar: History.calendar)
        #expect(groups.map { History.calendar.component(.month, from: $0.start) } == [10, 8, 7])
        #expect(groups.first?.items.map(\.id) == [7, 6, 5])
        #expect(groups.last?.items.map(\.id) == [2, 1])
        #expect(groups.first?.start == History.calendar.date(from: DateComponents(year: 2026, month: 10, day: 1)))
    }
}

@Suite("Sesión pasada")
struct PastSessionTests {
    @Test("Repetir: mismos ejercicios y superseries, con lo que se hizo; lo no hecho, como estaba")
    func repeated() throws {
        var session = Fixture.session()
        Fixture.complete(&session, count: 3)  // dos calentamientos y la primera serie de press banca
        let first = try #require(session.steps.first { session.spec($0)?.kind == .normal })
        session.editLog(first, performance: SetPerformance(weight: 102.5, reps: 5))
        session.finish(at: Fixture.at(40))
        let repeated = session.repeated(history: RecordBook(), restPreferences: RestPreferences(always: .automatic),
                                        startedAt: Fixture.at(60 * 24 * 7))
        #expect(repeated.exercises.map(\.exerciseID) == Fixture.empujeB.map(\.exerciseID))
        #expect(repeated.exercises.map(\.supersetGroup) == Fixture.empujeB.map(\.supersetGroup))
        #expect(repeated.logs.isEmpty)
        #expect(repeated.endedAt == nil)
        #expect(repeated.startedAt == Fixture.at(60 * 24 * 7))
        let bench = repeated.exercises[0].sets
        #expect(bench[2].weight == 102.5 && bench[2].reps == 5)
        #expect(bench[3].weight == 100 && bench[3].reps == 6)
        #expect(bench[0].kind == .warmup)
    }

    @Test("Una sesión armada desde sus series: terminada, con récords contra el historial que se le dé")
    func completedAndRebased() throws {
        let exercises = [SessionExercise(exerciseID: "bench", name: "Press banca", sets: Array(repeating: .work(100, reps: 6), count: 2))]
        let logs = (0..<2).map { index in
            SetLog(ref: SetRef(slot: "bench", index: index), exerciseID: "bench", kind: .normal, side: .both,
                   performance: SetPerformance(weight: 100, reps: 6), completedAt: Fixture.at(Double(index + 1)))
        }
        let session = WorkoutSession.completed(routineID: "push", routineName: "Empuje B", exercises: exercises, logs: logs,
                                               history: RecordBook(history: ["bench": [SetPerformance(weight: 97.5, reps: 6)]]),
                                               startedAt: Fixture.start, endedAt: Fixture.at(50))
        #expect(session.endedAt == Fixture.at(50))
        #expect(!session.endedEarly)
        let summary = session.summary()
        #expect(summary.workingSetsDone == 2)
        #expect(summary.highlights.map(\.exerciseID) == ["bench"])
        // Con un historial donde ya existían los 100 × 6, no hay récord.
        let rebased = session.rebased(on: RecordBook(history: ["bench": [SetPerformance(weight: 100, reps: 6)]]))
        #expect(rebased.summary().highlights.isEmpty)
    }

    @Test("Corregir la hora: las series se recorren con el inicio, quedan dentro del rango y la duración es la nueva")
    func retimed() {
        let exercises = [SessionExercise(exerciseID: "bench", name: "Press banca", sets: Array(repeating: .work(100, reps: 6), count: 3))]
        let logs = [5.0, 20, 45].enumerated().map { index, minute in
            SetLog(ref: SetRef(slot: "bench", index: index), exerciseID: "bench", kind: .normal, side: .both,
                   performance: SetPerformance(weight: 100, reps: 6), completedAt: Fixture.at(minute))
        }
        let session = WorkoutSession.completed(routineID: "push", routineName: "Empuje B", exercises: exercises, logs: logs,
                                               history: RecordBook(), startedAt: Fixture.start, endedAt: Fixture.at(50))
        // Empezó una hora después y duró 30 min: la última serie (a los 45) se queda en el fin.
        let moved = session.retimed(start: Fixture.at(60), end: Fixture.at(90))
        #expect(moved.startedAt == Fixture.at(60) && moved.endedAt == Fixture.at(90))
        #expect(moved.logs.map(\.completedAt) == [Fixture.at(65), Fixture.at(80), Fixture.at(90)])
        #expect(moved.activeDuration(at: .distantFuture) == 30 * 60)
        #expect(moved.summary().duration == 30 * 60)
        #expect(moved.summary().workingSetsDone == 3, "Las series y los pesos no cambian")
        var paused = WorkoutSession(routineName: "Empuje B", exercises: exercises, startedAt: Fixture.start)
        paused.pause(at: Fixture.at(10))
        paused.resume(at: Fixture.at(12))
        paused.finish(at: Fixture.at(50))
        #expect(paused.retimed(start: Fixture.at(60), end: Fixture.at(90)).pauseIntervals == [DateInterval(start: Fixture.at(70), end: Fixture.at(72))])
        // Un fin antes del inicio se queda en el inicio.
        #expect(session.retimed(start: Fixture.at(10), end: Fixture.at(5)).endedAt == Fixture.at(10))
    }

    @Test("Armada con una serie de menos, queda como terminada antes")
    func completedEarly() {
        let exercises = [SessionExercise(exerciseID: "bench", name: "Press banca", sets: Array(repeating: .work(100, reps: 6), count: 2))]
        let log = SetLog(ref: SetRef(slot: "bench", index: 0), exerciseID: "bench", kind: .normal, side: .both,
                         performance: SetPerformance(weight: 100, reps: 6), completedAt: Fixture.at(1))
        let session = WorkoutSession.completed(routineID: nil, routineName: "Empuje B", exercises: exercises, logs: [log, log],
                                               history: RecordBook(), startedAt: Fixture.start, endedAt: Fixture.at(20))
        #expect(session.endedEarly)
        #expect(session.logs.count == 1)
    }
}

@Suite("Tu progreso: qué la movió y series por semana")
struct LiftChangeAndWeeklyTotalsTests {
    @Test("Cada levantamiento contra su punto de partida, de mayor a menor; sin sesión en el periodo no sale")
    func liftChanges() throws {
        let changes = StrengthTrend.liftChanges(workouts: History.workouts, lifts: ["bench", "squat", "deadlift", "pullup"],
                                                start: History.date(7, 10), end: History.date(10, 22))
        // Las dominadas tienen una sola sesión y el peso muerto ninguna: no salen.
        #expect(changes.map(\.lift) == ["bench", "squat"])
        let bench = try #require(changes.first)
        // La partida es la última sesión hasta el inicio (1 de julio, 80 × 6); la llegada, la de hoy (100 × 6).
        #expect(bench.from == SetPerformance(weight: 80, reps: 6))
        #expect(bench.to == SetPerformance(weight: 100, reps: 6))
        #expect(abs(bench.change - 0.25) < 1e-9)
        let squat = try #require(changes.last)
        #expect(abs(squat.change - 0.1) < 1e-9)
        // Un periodo sin sesiones de press banca: no sale aunque haya de antes.
        let later = StrengthTrend.liftChanges(workouts: History.workouts, lifts: ["bench", "squat"], start: History.date(10, 1),
                                              end: History.date(10, 18))
        #expect(later.map(\.lift) == ["squat"])
        #expect(try #require(later.first).change == 0)
    }

    @Test("Sin peso, cuentan las reps")
    func bodyweightReps() throws {
        let workouts = [History.workout(1, History.date(9, 1), "tiron", History.work("pullup", 0, 8)),
                        History.workout(2, History.date(10, 1), "tiron", History.work("pullup", 0, 10))]
        let change = try #require(StrengthTrend.liftChanges(workouts: workouts, lifts: ["pullup"], start: History.date(9, 1),
                                                            end: History.date(10, 2)).first)
        #expect(abs(change.change - 0.25) < 1e-9)
        #expect(change.to == SetPerformance(weight: 0, reps: 10))
    }

    @Test("Series de cada semana: la última es la semana en curso y no entra al promedio")
    func weeklyTotals() throws {
        let calendar = History.calendar
        let totals = WeeklySetTotals(workouts: History.workouts, weeks: 12, today: History.date(10, 22), calendar: calendar)
        #expect(totals.weeks.count == 12)
        // Esta semana (19 al 25 de octubre): press banca 3 + inclinado 3 + dominadas 3.
        #expect(totals.weeks.last?.sets == 9)
        #expect(totals.weeks.last?.start == calendar.dateInterval(of: .weekOfYear, for: History.date(10, 22))?.start)
        // La semana del 12 de octubre: la sentadilla del 15.
        #expect(totals.weeks[10].sets == 3)
        // Agosto 15 y 16 caen en la misma semana: 6. El promedio empieza en esa semana (la de antes, sin series, no
        // cuenta): 9 series en 10 semanas.
        #expect(totals.weeks[0].sets == 0 && totals.weeks[1].sets == 6)
        #expect(abs(try #require(totals.average) - 9.0 / 10) < 1e-9)
        #expect(WeeklySetTotals(workouts: History.workouts, weeks: 1, today: History.date(10, 22), calendar: calendar).average == nil)
    }
}

@Suite("Racha en pausa")
struct StreakPauseTests {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    func day(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    @Test("Una semana en pausa no rompe la racha ni suma; sin pausa, sí se rompe")
    func pauseKeepsStreak() {
        // Semanas del 28 sep, 5 oct (vacía) y 12 oct, una sesión cada una que cumple; hoy, 15 oct.
        let workouts = [day(9, 29), day(10, 13)]
        let today = day(10, 15)
        #expect(WeekStreak.current(workouts: workouts, goal: 1, today: today, calendar: calendar) == 1)
        let paused = WeekStreak.excusedWeeks([day(10, 6)...day(10, 9)], calendar: calendar)
        #expect(paused.count == 1)
        #expect(WeekStreak.current(workouts: workouts, goal: 1, today: today, calendar: calendar, excused: paused) == 2)
        #expect(WeekStreak.best(workouts: workouts, goal: 1, today: today, calendar: calendar, excused: paused) == 2)
        #expect(WeekStreak.best(workouts: workouts, goal: 1, today: today, calendar: calendar) == 1)
    }
}
