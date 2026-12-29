import Foundation
import Testing
@testable import CenitCore

/// Un programa de tres días con descanso entre ellos (5 × 5: lunes, miércoles y viernes).
private let fiveByFive = Program(
    id: "5x5", name: ProgramText("Fuerza 5 × 5"), weeksCount: 12,
    days: [
        ProgramDay(id: "a", name: ProgramText("A"), trainingType: "full", preferredWeekday: 1, exercises: [
            ProgramExercise(exerciseKey: "squat", sets: 5, reps: 5, startWeight: 60, rule: .linear(increment: 2.5)),
        ]),
        ProgramDay(id: "b", name: ProgramText("B"), trainingType: "full", preferredWeekday: 3, exercises: [
            ProgramExercise(exerciseKey: "squat", sets: 5, reps: 5, startWeight: 60, rule: .linear(increment: 2.5)),
        ]),
        ProgramDay(id: "c", name: ProgramText("C"), trainingType: "full", preferredWeekday: 5, exercises: [
            ProgramExercise(exerciseKey: "squat", sets: 5, reps: 5, startWeight: 60, rule: .linear(increment: 2.5)),
        ]),
    ])

private let calendar = ProgramFixture.calendar

private func day(_ month: Int, _ day: Int, hour: Int = 9) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: 41))!
}

private func status(startedAt: Date, done: [(String, Date)] = [], today: Date) -> ProgramStatus {
    let records = done.map { ProgramSessionRecord(date: $1, week: 1, dayID: $0, workingDone: 5, workingPlanned: 5) }
    return ProgramSchedule.status(program: fiveByFive,
                                  enrollment: ProgramEnrollment(id: "r", programID: "5x5", startedAt: startedAt),
                                  records: records, today: today, calendar: calendar)
}

private func upcoming(_ status: ProgramStatus, today: Date) -> [Int: String] {
    ProgramCalendar.upcoming(program: fiveByFive, status: status, today: today, calendar: calendar)
}

@Suite("Empezar un programa a media semana")
struct ProgramStartTests {
    @Test("Empezar el 5 × 5 un viernes: solo A hoy, no A, B y C tres días seguidos")
    func startOnFriday() {
        let friday = day(10, 30)
        let s = status(startedAt: friday, today: friday)
        #expect(upcoming(s, today: friday) == [5: "a"])
        // Los días que tocaban antes de empezar no cuentan como atrasados.
        #expect(s.plannedToDate == 0)
    }

    @Test("Después de A el viernes, el lunes siguen B y C en los días del programa")
    func continueNextWeek() {
        let s = status(startedAt: day(10, 30), done: [("a", day(10, 30, hour: 19))], today: day(11, 2))
        #expect(upcoming(s, today: day(11, 2)) == [1: "b", 3: "c"])
    }

    @Test("Empezar un miércoles: A el miércoles y B el viernes, con descanso entre ellos")
    func startOnWednesday() {
        let wednesday = day(10, 28)
        let s = status(startedAt: wednesday, today: wednesday)
        #expect(upcoming(s, today: wednesday) == [3: "a", 5: "b"])
    }

    @Test("Empezar un lunes: cada día en su día preferido")
    func startOnMonday() {
        let monday = day(10, 26)
        let s = status(startedAt: monday, today: monday)
        #expect(upcoming(s, today: monday) == [1: "a", 3: "b", 5: "c"])
    }

    @Test("A se hizo el domingo: B no cae el lunes pegado, sino el miércoles")
    func restAfterOffDay() {
        let s = status(startedAt: day(10, 30), done: [("a", day(11, 1, hour: 19))], today: day(11, 2))
        #expect(upcoming(s, today: day(11, 2)) == [3: "b", 5: "c"])
    }

    @Test("Un lugar de la semana cambia de contenido, no de día ni de id")
    func rotation() {
        let a = ProgramDay(id: "a", name: ProgramText("A"), trainingType: "full", exercises: [])
        let b = ProgramDay(id: "b", name: ProgramText("B"), trainingType: "full", exercises: [])
        var places = [a, b, a]
        for index in places.indices { places[index].id = "\(index + 1)"; places[index].preferredWeekday = index * 2 + 1 }
        let program = Program(id: "r", name: ProgramText("R"), weeksCount: 12, days: places, rotation: [a, b])
        #expect((1...3).map { program.inWeek($0).days.map(\.name.es) } == [["A", "B", "A"], ["B", "A", "B"], ["A", "B", "A"]])
        #expect(program.inWeek(2).days.map(\.id) == ["1", "2", "3"])
        #expect(program.inWeek(2).days.map(\.preferredWeekday) == [1, 3, 5])
        #expect(fiveByFive.inWeek(2) == fiveByFive)
    }

    @Test("Con tu puro peso (incremento 0), en el tope del rango se queda: no propone lastre")
    func noIncrement() {
        let done = ExerciseOutcome(targetWeight: 0, targetReps: 12, plannedSets: 3, sets: Array(repeating: SetPerformance(weight: 0, reps: 12), count: 3))
        let equipment = LoadEquipment.stack(step: 2.5, minimum: -100, maximum: nil)
        let hold = Progression.next(rule: .doubleProgression(minReps: 8, maxReps: 12, increment: 0), history: [done], equipment: equipment)
        #expect(hold.weight == 0 && hold.reps == 12)
        let up = Progression.next(rule: .doubleProgression(minReps: 8, maxReps: 12, increment: 2.5), history: [done], equipment: equipment)
        #expect(up.weight == 2.5 && up.reps == 8)
    }

    @Test("Por tiempo: sube si llegaste al mínimo y no pasa del tope")
    func seconds() {
        let plank = ProgramExercise(exerciseKey: "plank", sets: 3, reps: 0, rule: .linear(increment: 0), seconds: 30, maxSeconds: 60)
        #expect([nil, 20, 30, 58, 90].map { plank.seconds(after: $0) } == [30, 30, 35, 60, 60])
        var fixed = plank
        fixed.maxSeconds = nil
        #expect(fixed.seconds(after: 50) == 30)
        #expect(fiveByFive.days[0].exercises[0].seconds(after: 50) == nil)
    }
}
