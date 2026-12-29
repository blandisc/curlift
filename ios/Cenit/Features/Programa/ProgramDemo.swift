import Foundation
import SwiftData
import CenitCore

// Solo en compilaciones de demostración (Debug, o "Cénit muestra" con MUESTRA/VACIA); fuera de la app real.
#if DEBUG || MUESTRA || VACIA
/// `-cenitScreen programa | entrenar-con-programa`: el programa del diseño sobre el historial sembrado. "Empuje, tirón,
/// pierna" empezado el martes 8 de septiembre; las cinco semanas sembradas son las semanas 1 a 5 y el lunes y martes de esta
/// semana son la 6 (hoy toca Empuje B). La Empuje B de la semana 3 se hizo el lunes siguiente (tarde): "16 de 17 sesiones a
/// tiempo". La sentadilla va por 5/3/1 con TM 140 y las dominadas del martes se marcaron con 3 en reserva (por eso suben).
@MainActor
enum ProgramDemo {
    static func prepare(context: ModelContext, today: Date) {
        let calendar = WeekPlan.calendar
        guard let thisMonday = WeekPlan.week(containing: today).first,
              let started = calendar.date(from: DateComponents(year: calendar.component(.year, from: today), month: 9, day: 8, hour: 8))
        else { return }
        let program = RetiredPrograms.pushPullLegs
        if ProcessInfo.processInfo.arguments.contains("-cenitProgramaAtrasado") {
            ProgramStore.start(program, context: context, now: thisMonday)
            return
        }
        let enrolled = ProgramStore.start(program, context: context, now: started)
        var maxes = enrolled.trainingMaxes
        maxes["squat"] = 140
        enrolled.trainingMaxes = maxes
        let workouts = ((try? context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))) ?? [])
            .filter { $0.endedAt != nil && $0.startedAt < today }
        for week in 1...6 {
            guard let monday = calendar.date(byAdding: .day, value: (week - 6) * 7, to: thisMonday) else { continue }
            for day in program.days {
                guard let weekday = day.preferredWeekday,
                      let date = calendar.date(byAdding: .day, value: weekday - 1, to: monday),
                      let workout = workouts.first(where: { $0.routineKey == day.routineKey && calendar.isDate($0.startedAt, inSameDayAs: date) })
                else { continue }
                workout.programTag = ProgramSessionTag(runID: enrolled.runID, week: week, dayID: day.id)
                // La Empuje B de la semana 3 se hizo el lunes siguiente por la mañana.
                if week == 3, day.id == "empuje", let late = calendar.date(byAdding: .day, value: 7, to: monday),
                   let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: late) {
                    let shift = morning.timeIntervalSince(workout.startedAt)
                    workout.startedAt = morning
                    workout.endedAt = workout.endedAt?.addingTimeInterval(shift)
                    for set in workout.sets ?? [] { set.completedAt = set.completedAt.addingTimeInterval(shift) }
                }
                // Las dominadas del martes de esta semana: RPE 7 (3 en reserva; el programa pide 2).
                if week == 6, day.id == "tiron" {
                    for set in workout.sets ?? [] where set.exercise?.key == "pull-up" && set.kind.isWorking { set.rpe = 7 }
                }
            }
        }
        try? context.save()
    }
}

// MARK: - Agregados v1: subió tu Training Max

extension ProgramDemo {
    /// El cambio del diseño (parte `tm`): el press banca cerró el ciclo 1 con 9 reps en la AMRAP y su Training Max pasa de
    /// 140 a 145.
    static func benchTrainingMaxUp(at date: Date) -> TrainingMaxUpdate {
        let rule = ProgressionRule.percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5, minimumAMRAPReps: 5)
        return TrainingMaxUpdate(cycle: 1, exerciseKey: "bench-press", previous: 140, trainingMax: 145,
                                 reason: ProgressionReason(rule: rule, trigger: .trainingMaxCycle(previous: 140, amrapReps: 9, minimum: 5),
                                                           input: [SetPerformance(weight: 120, reps: 9)], unroundedWeight: 145,
                                                           equipment: LoadKind.barbell.equipment),
                                 date: date)
    }

    /// `-cenitScreen agregado-tm-programa`: el 5/3/1 de Wendler en curso con dos cambios del Training Max esta semana: el
    /// press banca subió hoy (140 → 145) y la sentadilla se quedó el lunes (130: la AMRAP pedía 5 y salieron 4).
    static func prepareTrainingMax(context: ModelContext, today: Date) {
        let calendar = WeekPlan.calendar
        guard let thisMonday = WeekPlan.week(containing: today).first,
              let started = calendar.date(byAdding: .day, value: -28, to: thisMonday),
              let monday = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: thisMonday) else { return }
        let enrolled = ProgramStore.start(RetiredPrograms.wendler, context: context, now: started)
        var maxes = enrolled.trainingMaxes
        maxes["bench-press"] = 145
        maxes["squat"] = 130
        enrolled.trainingMaxes = maxes
        let squatRule = ProgressionRule.percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5, minimumAMRAPReps: 5)
        let squat = TrainingMaxUpdate(cycle: 1, exerciseKey: "squat", previous: 130, trainingMax: 130,
                                      reason: ProgressionReason(rule: squatRule,
                                                                trigger: .trainingMaxCycle(previous: 130, amrapReps: 4, minimum: 5),
                                                                input: [SetPerformance(weight: 110, reps: 4)], unroundedWeight: 130,
                                                                equipment: LoadKind.barbell.equipment),
                                      date: monday)
        enrolled.trainingMaxLog = [squat, benchTrainingMaxUp(at: today)]
        try? context.save()
    }
}
#endif
