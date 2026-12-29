import Foundation
import Testing
@testable import CenitCore

/// El programa "Empuje, tirón, pierna" del diseño: 12 semanas, tres días (lunes, martes y jueves), descarga en la semana 8 y
/// prueba en la 12.
enum ProgramFixture {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
        return calendar
    }

    static func date(_ month: Int, _ day: Int, hour: Int = 19) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    /// Jueves 22 de octubre de 2026 a las 9:41.
    static let today = calendar.date(from: DateComponents(year: 2026, month: 10, day: 22, hour: 9, minute: 41))!

    static let program = Program(
        id: "epp", name: ProgramText("Empuje, tirón, pierna", en: "Push, pull, legs"), source: .catalog, weeksCount: 12,
        days: [
            ProgramDay(id: "pierna", name: ProgramText("Pierna"), trainingType: "pierna", preferredWeekday: 1, exercises: [
                ProgramExercise(exerciseKey: "squat", sets: 3, reps: 5,
                                rule: .percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5)),
            ]),
            ProgramDay(id: "tiron", name: ProgramText("Tirón A"), trainingType: "tiron", preferredWeekday: 2, exercises: [
                ProgramExercise(exerciseKey: "pull-up", sets: 4, reps: 6, targetRIR: 2,
                                rule: .reserve(reps: 6, targetRIR: 2, increment: 2.5)),
            ]),
            ProgramDay(id: "empuje", name: ProgramText("Empuje B"), trainingType: "empuje", preferredWeekday: 4, exercises: [
                ProgramExercise(exerciseKey: "bench", sets: 4, reps: 6, rule: .linear(increment: 2.5)),
                ProgramExercise(exerciseKey: "incline", sets: 3, reps: 8, maxReps: 10,
                                rule: .doubleProgression(minReps: 8, maxReps: 10, increment: 2)),
            ]),
        ],
        deloadWeeks: [8], testWeeks: [12], keyLifts: ["bench", "squat", "incline", "pull-up"],
        projection: ProgramProjection(exerciseKey: "bench", referenceStart: 100, expectedGain: 0.15))

    static let enrollment = ProgramEnrollment(id: "run-1", programID: "epp", startedAt: date(9, 8, hour: 8))

    /// Cinco semanas completas y dos días de la sexta, como el diseño; la Empuje de la semana 3 se hizo el lunes siguiente
    /// (tarde): "16 de 17 sesiones a tiempo".
    static var records: [ProgramSessionRecord] {
        var result: [ProgramSessionRecord] = []
        for week in 1...5 {
            let monday = calendar.date(byAdding: .day, value: (week - 1) * 7, to: date(9, 8))!
            for (offset, day) in [(0, "pierna"), (1, "tiron"), (3, "empuje")] {
                var when = calendar.date(byAdding: .day, value: offset, to: monday)!
                if week == 3, day == "empuje" { when = calendar.date(byAdding: .day, value: 7, to: monday)!.addingTimeInterval(-3600 * 10) }
                if week >= 4 { when = calendar.date(byAdding: .day, value: 7, to: when)! }
                result.append(ProgramSessionRecord(date: when, week: week, dayID: day, workingDone: 10, workingPlanned: 10))
            }
        }
        // Una semana de viaje entre la 3 y la 4: no se come una semana del programa.
        result.append(ProgramSessionRecord(date: date(10, 19), week: 6, dayID: "pierna", workingDone: 12, workingPlanned: 13))
        result.append(ProgramSessionRecord(date: date(10, 20), week: 6, dayID: "tiron", workingDone: 15, workingPlanned: 16))
        return result
    }
}

@Suite("Programa: semana actual y cumplimiento")
struct ProgramScheduleTests {
    let status = ProgramSchedule.status(program: ProgramFixture.program, enrollment: ProgramFixture.enrollment,
                                        records: ProgramFixture.records, today: ProgramFixture.today, calendar: ProgramFixture.calendar)

    @Test("Se avanza por sesiones hechas: semana 6 de 12 aunque pasaron siete semanas de calendario")
    func currentWeek() {
        #expect(status.currentWeek == 6)
        #expect(status.weeksCount == 12)
        #expect(status.nextDayID == "empuje")
        #expect(status.remainingThisWeek == 1)
        #expect(!status.isFinished)
        #expect(status.weeks[5].days.map(\.state) == [.done, .done, .next])
        #expect(status.weeks[6].days.map(\.state) == [.pending, .pending, .pending])
        #expect(status.weeks[7].kind == .deload)
        #expect(status.weeks[11].kind == .test)
        #expect(status.weeks[0...4].allSatisfy { $0.isComplete })
    }

    @Test("16 de 17 sesiones a tiempo; el cumplimiento cuenta 17 de 17")
    func compliance() {
        #expect(status.completedSessions == 17)
        #expect(status.plannedToDate == 17)
        #expect(status.onTimeSessions == 16)
        #expect(status.compliance == 1)
    }

    @Test("Una sesión con menos del 70 % de sus series no cuenta ni avanza")
    func underSeventyPercent() {
        var records = ProgramFixture.records
        records.append(ProgramSessionRecord(date: ProgramFixture.today, week: 6, dayID: "empuje", workingDone: 6, workingPlanned: 10))
        let partial = ProgramSchedule.status(program: ProgramFixture.program, enrollment: ProgramFixture.enrollment,
                                             records: records, today: ProgramFixture.today, calendar: ProgramFixture.calendar)
        #expect(partial.currentWeek == 6)
        #expect(partial.completedSessions == 17)
        records[records.count - 1].workingDone = 7
        let counted = ProgramSchedule.status(program: ProgramFixture.program, enrollment: ProgramFixture.enrollment,
                                             records: records, today: ProgramFixture.today, calendar: ProgramFixture.calendar)
        #expect(counted.currentWeek == 7)
        #expect(counted.nextDayID == "pierna")
    }

    @Test("Lo que ya tocaba y no se hizo baja el cumplimiento")
    func overdue() {
        let friday = ProgramFixture.date(10, 23, hour: 9)
        let late = ProgramSchedule.status(program: ProgramFixture.program, enrollment: ProgramFixture.enrollment,
                                          records: ProgramFixture.records, today: friday, calendar: ProgramFixture.calendar)
        #expect(late.plannedToDate == 18)
        #expect(abs(late.compliance - 17.0 / 18) < 1e-9)
    }

    @Test("Al hacer todo, el programa termina")
    func finished() {
        var records: [ProgramSessionRecord] = []
        for week in 1...12 {
            for day in ["pierna", "tiron", "empuje"] {
                records.append(ProgramSessionRecord(date: ProgramFixture.date(9, 8).addingTimeInterval(Double(week * 7 * 86_400)),
                                                    week: week, dayID: day, workingDone: 1, workingPlanned: 1))
            }
        }
        let done = ProgramSchedule.status(program: ProgramFixture.program, enrollment: ProgramFixture.enrollment, records: records,
                                          today: ProgramFixture.today, calendar: ProgramFixture.calendar)
        #expect(done.isFinished)
        #expect(done.nextDayID == nil)
        #expect(done.currentWeek == 12)
        #expect(ProgramEngine.today(program: ProgramFixture.program, status: done, today: ProgramFixture.today,
                                    calendar: ProgramFixture.calendar) == nil)
    }

    @Test("Lo que toca hoy: Empuje B, semana 6, y es su día")
    func today() throws {
        let today = try #require(ProgramEngine.today(program: ProgramFixture.program, status: status, today: ProgramFixture.today,
                                                     calendar: ProgramFixture.calendar))
        #expect(today.day.id == "empuje")
        #expect(today.week == 6)
        #expect(today.weekKind == .normal)
        #expect(today.isScheduledToday)
    }

    @Test("En pausa no toca nada")
    func paused() {
        var enrollment = ProgramFixture.enrollment
        enrollment.pausedAt = ProgramFixture.date(10, 21)
        let paused = ProgramSchedule.status(program: ProgramFixture.program, enrollment: enrollment, records: ProgramFixture.records,
                                            today: ProgramFixture.today, calendar: ProgramFixture.calendar)
        #expect(paused.isPaused)
        #expect(ProgramEngine.today(program: ProgramFixture.program, status: paused, today: ProgramFixture.today,
                                    calendar: ProgramFixture.calendar) == nil)
    }
}

@Suite("Programa: motores de progresión")
struct ProgramEngineTests {
    @Test("5/3/1: TM 140, semana 1 del ciclo → 65/75/85 %, redondeado a discos (91, 105, 119 → 90, 105, 120)")
    func wendlerWeekOne() {
        let rule = ProgressionRule.percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5)
        let proposal = Progression.next(rule: rule, history: [], equipment: .standardBarbell,
                                        context: ProgressionContext(trainingMax: 140, weekInCycle: 1))
        #expect(proposal.prescribedSets?.map(\.weight) == [90, 105, 120])
        #expect(proposal.prescribedSets?.map(\.reps) == [5, 5, 5])
        #expect(proposal.prescribedSets?.map(\.kind) == [.normal, .normal, .amrap])
        #expect(proposal.weight == 120)
        #expect(proposal.reason.unroundedWeight == 140 * 0.85)
        #expect(proposal.reason.trigger == .percentOfTrainingMax(trainingMax: 140, percent: 0.85, weekInCycle: 1, estimated: false))
    }

    @Test("5/3/1: semanas 2, 3 y 4 (descarga) con barra de discos limitados")
    func wendlerCycle() {
        let rule = ProgressionRule.percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5)
        let few = LoadEquipment.barbell(bar: 20, plates: [20, 10, 5].map { PlateStock(weight: $0) })
        func weights(_ week: Int, _ equipment: LoadEquipment = .standardBarbell) -> [Double] {
            Progression.next(rule: rule, history: [], equipment: equipment, context: ProgressionContext(trainingMax: 100, weekInCycle: week))
                .prescribedSets?.map(\.weight) ?? []
        }
        #expect(weights(2) == [70, 80, 90])
        #expect(weights(3) == [75, 85, 95])
        #expect(weights(4) == [40, 50, 60])
        // Solo pasos de 10 kg: 75 → 70 (empate hacia abajo), 85 → 80, 95 → 90.
        #expect(weights(3, few) == [70, 80, 90])
        // La semana 5 vuelve a la 1 del ciclo.
        #expect(weights(5) == [65, 75, 85])
    }

    @Test("5/3/1 sin TM: el 90 % del e1RM de la última vez")
    func wendlerEstimatedTM() throws {
        let rule = ProgressionRule.percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5)
        let history = [ExerciseOutcome(targetWeight: 100, targetReps: 5, plannedSets: 1, sets: [SetPerformance(weight: 100, reps: 5)])]
        let proposal = Progression.next(rule: rule, history: history, equipment: .free, context: ProgressionContext(weekInCycle: 1))
        guard case .percentOfTrainingMax(let tm, _, _, let estimated) = proposal.reason.trigger else {
            Issue.record("Falta el porqué")
            return
        }
        #expect(estimated)
        let band = try #require(OneRepMax.estimate(sets: [EffortSet(weight: 100, reps: 5)]))
        #expect(abs(tm - band.central * 0.9) < 1e-9)
    }

    @Test("El TM sube al cerrar el ciclo si el AMRAP llegó al mínimo")
    func trainingMaxCycle() {
        let rule = ProgressionRule.percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5, minimumAMRAPReps: 1)
        #expect(Progression.nextTrainingMax(current: 140, rule: rule, amrapReps: 3).trainingMax == 145)
        #expect(Progression.nextTrainingMax(current: 140, rule: rule, amrapReps: 0).trainingMax == 140)
    }

    @Test("Por reserva: más fácil de lo planeado sube; más dura baja (tabla RTS)")
    func reserveTable() {
        let rule = ProgressionRule.reserve(reps: 8, targetRIR: 2, increment: 2.5)
        func outcome(rpe: Double) -> [ExerciseOutcome] {
            [ExerciseOutcome(targetWeight: 80, targetReps: 8, plannedSets: 3, sets: Array(repeating: SetPerformance(weight: 80, reps: 8), count: 3),
                             rpes: [rpe, rpe, rpe])]
        }
        let easy = Progression.next(rule: rule, history: outcome(rpe: 6), equipment: .standardBarbell)
        #expect(easy.change == .increase)
        #expect(easy.weight > 80)
        let planned = Progression.next(rule: rule, history: outcome(rpe: 8), equipment: .standardBarbell)
        #expect(planned.change == .hold)
        #expect(planned.weight == 80)
        let hard = Progression.next(rule: rule, history: outcome(rpe: 9.5), equipment: .standardBarbell)
        #expect(hard.change == .decrease)
        #expect(hard.weight < 80)
        guard case .reserveTable(let e1RM, 8, 2, let percent, let logged) = easy.reason.trigger else {
            Issue.record("Falta el porqué")
            return
        }
        #expect(abs(percent - OneRepMax.rtsPercentage(reps: 8, rpe: 8) / 100) < 1e-9)
        #expect(logged == 4)
        // Sobre la carga completa (con la barra de 20) y nunca más de 10 % de una vez.
        #expect(abs(e1RM + 20 - OneRepMax.value(.rts, weight: 100, reps: 8, rpe: 6)) < 1e-9)
        #expect(easy.weight <= 90)
    }

    @Test("Por reserva con lastre y sin peso corporal: un paso (dominadas 10 → 12.5 kg extra)")
    func reserveStep() {
        let rule = ProgressionRule.reserve(reps: 6, targetRIR: 2, increment: 2.5)
        let history = [ExerciseOutcome(targetWeight: 10, targetReps: 6, plannedSets: 4, sets: Array(repeating: SetPerformance(weight: 10, reps: 6), count: 4),
                                       rpes: [7, 7, 7, 7])]
        let stack = LoadEquipment.stack(step: 2.5, minimum: 0, maximum: nil)
        let up = Progression.next(rule: rule, history: history, equipment: stack, context: ProgressionContext(loadIsExtra: true))
        #expect(up.weight == 12.5)
        #expect(up.reason.trigger == .reserveStep(loggedRIR: 3, targetRIR: 2))
        let noEffort = Progression.next(rule: rule, history: [ExerciseOutcome(targetWeight: 10, targetReps: 6, plannedSets: 1,
                                                                              sets: [SetPerformance(weight: 10, reps: 6)])],
                                        equipment: stack, context: ProgressionContext(loadIsExtra: true))
        #expect(noEffort.change == .hold)
        #expect(noEffort.reason.trigger == .noEffortData)
    }

    @Test("Prescripción de hoy: lineal con AMRAP y descarga fija (60 % de las series y −10 %)")
    func prescription() {
        let program = ProgramFixture.program
        let bench = program.days[2].exercises[0]
        let history = [ExerciseOutcome(targetWeight: 100, targetReps: 6, plannedSets: 4, sets: Array(repeating: SetPerformance(weight: 100, reps: 6), count: 4))]
        let normal = ProgramEngine.prescribe(bench, week: 6, program: program, history: history, equipment: .standardBarbell)
        #expect(normal.sets.map(\.weight) == [102.5, 102.5, 102.5, 102.5])
        #expect(normal.weekKind == .normal)
        let deload = ProgramEngine.prescribe(bench, week: 8, program: program, history: history, equipment: .standardBarbell)
        #expect(deload.weekKind == .deload)
        #expect(deload.sets.count == 3)
        #expect(deload.sets.allSatisfy { $0.weight == 92.5 })
        #expect(deload.proposal.reason.weekKind == .deload)
        // La sentadilla en 5/3/1 con el TM de la inscripción, semana 6 → semana 2 del ciclo.
        let squat = ProgramEngine.prescribe(program.days[0].exercises[0], week: 6, program: program, history: [], trainingMax: 140,
                                            equipment: .standardBarbell)
        #expect(squat.sets.map(\.weight) == [97.5, 112.5, 125])
    }

    @Test("Sin historial: el peso de arranque de la plantilla")
    func startWeight() {
        var program = ProgramFixture.program
        program.days[2].exercises[0].startWeight = 61
        let first = ProgramEngine.prescribe(program.days[2].exercises[0], week: 1, program: program, history: [], equipment: .standardBarbell)
        #expect(first.sets.allSatisfy { $0.weight == 60 })
    }
}

@Suite("Programa: descarga detectada, proyección y formato")
struct ProgramDeloadAndFormatTests {
    let calendar = ProgramFixture.calendar

    @Test("Se propone si el e1RM baja 5 % en 6 semanas con el mismo esfuerzo")
    func detectedDrop() throws {
        let today = ProgramFixture.today
        let points = [OneRepMaxPoint(date: today.addingTimeInterval(-35 * 86_400), oneRepMax: 120, rpe: 8),
                      OneRepMaxPoint(date: today.addingTimeInterval(-7 * 86_400), oneRepMax: 113, rpe: 8.5)]
        let suggestion = try #require(DeloadDetector.suggest(trends: ["bench": points], weeksSinceDeload: 2, today: today, calendar: calendar))
        guard case .oneRepMaxDrop("bench", let drop, 4) = suggestion.trigger else {
            Issue.record("Falta el porqué: \(suggestion.trigger)")
            return
        }
        #expect(abs(drop - 7.0 / 120) < 1e-9)
    }

    @Test("Con menos esfuerzo no es fatiga; tampoco con una caída pequeña")
    func noDrop() {
        let today = ProgramFixture.today
        let easier = [OneRepMaxPoint(date: today.addingTimeInterval(-30 * 86_400), oneRepMax: 120, rpe: 9),
                      OneRepMaxPoint(date: today, oneRepMax: 110, rpe: 7)]
        #expect(DeloadDetector.suggest(trends: ["bench": easier], weeksSinceDeload: 2, today: today, calendar: calendar) == nil)
        let small = [OneRepMaxPoint(date: today.addingTimeInterval(-30 * 86_400), oneRepMax: 120, rpe: 8),
                     OneRepMaxPoint(date: today, oneRepMax: 117, rpe: 8)]
        #expect(DeloadDetector.suggest(trends: ["bench": small], weeksSinceDeload: 2, today: today, calendar: calendar) == nil)
    }

    @Test("Seis semanas sin descargar")
    func weeksWithoutDeload() {
        let suggestion = DeloadDetector.suggest(trends: [:], weeksSinceDeload: 6, today: ProgramFixture.today, calendar: calendar)
        #expect(suggestion?.trigger == .weeksWithoutDeload(weeks: 6))
        #expect(DeloadDetector.suggest(trends: [:], weeksSinceDeload: 5, today: ProgramFixture.today, calendar: calendar) == nil)
    }

    @Test("La política: el 60 % de las series, redondeado hacia arriba y al menos una")
    func deloadPolicy() {
        #expect(DeloadPolicy.standard.sets(from: 4) == 3)
        #expect(DeloadPolicy.standard.sets(from: 5) == 3)
        #expect(DeloadPolicy.standard.sets(from: 1) == 1)
        #expect(DeloadPolicy.standard.sets(from: 0) == 0)
    }

    @Test("La escalera: 100 → 115 kg en 12 semanas, con la descarga de la semana 8")
    func stairs() {
        let stairs = ProgramProjector.stairs(program: ProgramFixture.program, start: 100, equipment: .standardBarbell)
        #expect(stairs.count == 12)
        #expect(stairs.first == 100)
        #expect(stairs.last == 115)
        #expect(stairs[7] < stairs[6])
        #expect(stairs[6] == 107.5)
        #expect(stairs[7] == 100)
        let load = ProgramProjector.weeklyLoad(program: ProgramFixture.program)
        #expect(load.max() == 1)
        #expect(load.min() == 0.3)
    }

    @Test("El programa ida y vuelta en JSON, y un JSON mínimo con valores por omisión")
    func codable() throws {
        let data = try JSONEncoder().encode(ProgramFixture.program)
        #expect(try JSONDecoder().decode(Program.self, from: data) == ProgramFixture.program)
        let minimal = Data("""
        {"id":"x","name":{"es":"Mi plan","en":"My plan"},"weeksCount":4,
         "days":[{"id":"d1","name":{"es":"Día 1","en":"Day 1"},
                  "exercises":[{"exerciseKey":"squat","rule":{"linear":{"increment":2.5,"failuresBeforeDeload":3,"deloadFraction":0.1}}}]}]}
        """.utf8)
        let program = try JSONDecoder().decode(Program.self, from: minimal)
        #expect(program.source == .imported)
        #expect(program.days[0].trainingType == "full")
        #expect(program.days[0].exercises[0].sets == 3)
        #expect(program.deload == .standard)
        #expect(program.validate().isEmpty)
    }

    @Test("Validar un programa importado")
    func validate() {
        let broken = Program(id: "b", name: ProgramText("Roto"), weeksCount: 0,
                             days: [ProgramDay(id: "d", name: ProgramText("D"), trainingType: "full", preferredWeekday: 9)],
                             deloadWeeks: [3])
        let issues = broken.validate()
        #expect(issues.contains(.noWeeks))
        #expect(issues.contains(.emptyDay(dayID: "d")))
        #expect(issues.contains(.invalidWeekday(dayID: "d")))
        #expect(issues.contains(.weekOutOfRange(3)))
    }

    @Test("Semana dentro del ciclo")
    func cycle() {
        var program = ProgramFixture.program
        program.cycleLength = 4
        #expect(program.weekInCycle(1) == 1)
        #expect(program.weekInCycle(4) == 4)
        #expect(program.weekInCycle(6) == 2)
        #expect(program.completedCycles(before: 9) == 2)
    }
}
