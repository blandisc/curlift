import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitActivity
@testable import Cenit

@MainActor
private func routine(_ key: String, _ context: ModelContext) throws -> Routine {
    try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
}

@MainActor
private func hoy(_ context: ModelContext, now: Date = canvasToday, weekOffset: Int = 0) throws -> HoyData {
    HoyData(now: now, routines: try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
            workouts: try context.fetch(FetchDescriptor<Workout>()), program: ProgramStore.active(in: context), weekOffset: weekOffset)
}

/// El lunes 19 de octubre de 2026 a las 8:00 (la semana del diseño).
private let canvasMonday = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 10, day: 19, hour: 8))!

// MARK: - 1. Hoy lee el programa activo

@MainActor
@Suite("Hoy con el programa activo")
struct HoyProgramTests {
    @Test("Sin programa: como siempre, el jueves toca Empuje B y el sábado Tirón A")
    func noProgram() throws {
        let context = try makeContext()
        let data = try hoy(context)
        #expect(data.days.map(\.kind) == [.done, .done, .done, .today, .rest, .planned, .rest])
        #expect(data.days[3].routineKey == Seed.pushKey)
        #expect(data.days[5].routineKey == Seed.pullKey)
    }

    @Test("Con programa al día (semana 6, lunes y martes hechos): hoy toca Empuje B; Tirón A ya no va el sábado")
    func withProgram() throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        let data = try hoy(context)
        #expect(data.days[3].kind == .today)
        #expect(data.days[3].routineKey == Seed.pushKey)
        // El sábado era de Tirón A por sus días; con programa, sus días los pone el programa (la semana 6 ya lo hizo).
        #expect(data.days[5].kind == .rest)
        #expect(data.days.prefix(3).allSatisfy { $0.kind == .done })
    }

    @Test("Día atrasado: el programa empezó el lunes sin entrenar; hoy toca Pierna, el viernes Tirón A y el sábado Empuje B")
    func lateDay() throws {
        let context = try makeContext()
        ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasMonday)
        let data = try hoy(context)
        #expect(data.days[3].kind == .today)
        #expect(data.days[3].routineKey == Seed.legsKey)
        #expect(data.days[4].routineKey == Seed.pullKey)
        #expect(data.days[5].routineKey == Seed.pushKey)
        #expect(data.days[6].kind == .rest)
        let following = try hoy(context, weekOffset: 1)
        #expect(following.days[0].routineKey == Seed.legsKey)
        #expect(following.days[3].routineKey == Seed.pushKey)
        #expect(following.days[4].routineKey == nil)
        #expect(following.days[5].kind == .rest)
    }

    @Test("Programa en pausa: manda el plan de cada rutina, como sin programa")
    func paused() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasMonday)
        ProgramStore.setPaused(true, enrolled, context: context, now: canvasMonday)
        let data = try hoy(context)
        #expect(data.days.map(\.kind) == [.done, .done, .done, .today, .rest, .planned, .rest])
        #expect(data.days[3].routineKey == Seed.pushKey)
    }
}

// MARK: - 2. El Training Max al cerrar el ciclo

@MainActor
@Suite("El Training Max sube solo al cerrar el ciclo")
struct TrainingMaxCloseTests {
    /// Una sesión terminada del programa: una serie por ejercicio del día; en Pierna, la sentadilla con su AMRAP.
    private func session(_ context: ModelContext, enrolled: EnrolledProgram, week: Int, day: ProgramDay, date: Date,
                         squatAMRAP: Int) {
        let workout = Workout(startedAt: date, routineName: day.name.es, routineKey: day.routineKey ?? "", type: .pierna)
        workout.endedAt = date.addingTimeInterval(3600)
        workout.programTag = ProgramSessionTag(runID: enrolled.runID, week: week, dayID: day.id)
        context.insert(workout)
        for (order, exercise) in day.exercises.enumerated() {
            let key = exercise.exerciseKey
            let found = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
            let kind: SetKind = key == "squat" ? .amrap : .normal
            let log = SetLog(ref: SetRef(slot: key, index: 0), exerciseID: key, kind: kind, side: .both,
                             performance: SetPerformance(weight: 120, reps: key == "squat" ? squatAMRAP : exercise.reps),
                             completedAt: date)
            let set = WorkoutSet(order: order, exercise: found, log: log, target: nil)
            context.insert(set)
            set.workout = workout
        }
    }

    /// Hace las semanas `weeks` completas (desde el 7 de septiembre), con la AMRAP de la sentadilla en `amrap` reps.
    private func complete(_ weeks: ClosedRange<Int>, _ context: ModelContext, enrolled: EnrolledProgram, amrap: Int) throws {
        let program = try #require(enrolled.program)
        for week in weeks {
            for (offset, day) in program.days.enumerated() {
                let date = WeekPlan.calendar.date(byAdding: .day, value: (week - 1) * 7 + offset, to: enrolled.startedAt)!
                session(context, enrolled: enrolled, week: week, day: day, date: date, squatAMRAP: amrap)
            }
        }
        try context.save()
    }

    private func start(_ context: ModelContext) -> EnrolledProgram {
        let start = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 9, day: 7, hour: 8))!
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: start)
        enrolled.trainingMaxes = ["squat": 140]
        return enrolled
    }

    @Test("Sube 5 kg al cerrar la semana 4 si la AMRAP llegó, con su porqué guardado")
    func increases() throws {
        let context = try makeContext()
        let enrolled = start(context)
        try complete(1...3, context, enrolled: enrolled, amrap: 6)
        #expect(ProgramStore.closeCycles(context: context, now: canvasToday).isEmpty)
        #expect(enrolled.trainingMaxes["squat"] == 140)
        try complete(4...4, context, enrolled: enrolled, amrap: 6)
        let updates = ProgramStore.closeCycles(context: context, now: canvasToday)
        #expect(updates.count == 1)
        #expect(enrolled.trainingMaxes["squat"] == 145)
        let logged = try #require(enrolled.trainingMaxLog.first)
        #expect(logged.reason.trigger == .trainingMaxCycle(previous: 140, amrapReps: 6, minimum: 1))
        #expect(logged.cycle == 1)
        #expect(logged.date == canvasToday, "Guarda cuándo se cerró (Programa dice \"subió hoy\")")
    }

    @Test("Se queda si la AMRAP no llegó")
    func holds() throws {
        let context = try makeContext()
        let enrolled = start(context)
        try complete(1...4, context, enrolled: enrolled, amrap: 0)
        ProgramStore.closeCycles(context: context, now: canvasToday)
        #expect(enrolled.trainingMaxes["squat"] == 140)
        #expect(enrolled.trainingMaxLog.first?.change == .hold)
    }

    @Test("Nunca se aplica dos veces el mismo ciclo")
    func once() throws {
        let context = try makeContext()
        let enrolled = start(context)
        try complete(1...4, context, enrolled: enrolled, amrap: 6)
        ProgramStore.closeCycles(context: context, now: canvasToday)
        ProgramStore.closeCycles(context: context, now: canvasToday)
        try complete(5...5, context, enrolled: enrolled, amrap: 6)
        ProgramStore.closeCycles(context: context, now: canvasToday)
        #expect(enrolled.trainingMaxes["squat"] == 145)
        #expect(enrolled.trainingMaxLog.count == 1)
        #expect(enrolled.closedCycles == ["squat#1"])
    }

    @Test("Terminar la sesión que cierra el ciclo lo aplica")
    func onFinish() throws {
        let context = try makeContext()
        let enrolled = start(context)
        try complete(1...3, context, enrolled: enrolled, amrap: 6)
        let program = try #require(enrolled.program)
        // La semana 4: Pierna y Tirón A hechos; Empuje B se hace con la sesión de verdad.
        for (offset, day) in program.days.prefix(2).enumerated() {
            let date = WeekPlan.calendar.date(byAdding: .day, value: 21 + offset, to: enrolled.startedAt)!
            session(context, enrolled: enrolled, week: 4, day: day, date: date, squatAMRAP: 6)
        }
        try context.save()
        let date = WeekPlan.calendar.date(byAdding: .day, value: 24, to: enrolled.startedAt)!
        let model = SessionModel(routine: try routine(Seed.pushKey, context), context: context, clock: FixedClock(now: date))
        model.simulate(count: model.progress.total, from: date)
        model.finish()
        #expect(enrolled.trainingMaxes["squat"] == 145)
    }
}
