import Foundation
import SwiftData
import CenitCore
import CenitTools
import CenitConnect

/// Lo que le toca a una rutina la próxima vez, ejercicio por ejercicio, como lo ve la persona al empezar: con su
/// progresión, no lo que dice la rutina guardada. La copia, «Hoy» en la tarjeta y lo que se revisa al recibir salen de aquí.
@MainActor
struct AssistantPlan {
    struct Row {
        var exercise: Exercise
        var sets: [SetSpec]
        /// El programa (o un porcentaje de tu máximo) decide sus series: no se puede proponer otra cosa.
        var isFixed: Bool
    }

    let history: TrainingHistory
    let now: Date

    /// `leavesPhone`: lo que ve el asistente, calculado sin el esfuerzo. «Hoy» en la tarjeta sí lo usa, porque se queda aquí.
    init(context: ModelContext, now: Date, leavesPhone: Bool) {
        var history = TrainingHistory(context: context, before: now)
        // Una semana ligera es de paso: lo que se propone es para lo normal.
        history.lightWeeks = []
        history.usesEffort = !leavesPhone
        self.history = history
        self.now = now
    }

    /// En el mismo orden que `Routine.toolItems`: la posición es la misma en los dos.
    func rows(of routine: Routine) -> [Row] {
        let program = ProgramStore.sessionPlan(for: routine, now: now)
        let deload = program.map { $0.program.kind(ofWeek: $0.week, extraDeloads: $0.acceptedDeloads) == .deload } ?? false
        let items = routine.sortedItems.filter { $0.exercise != nil }
        return zip(items, Planner.plan(for: routine, history: history, now: now).exercises).compactMap { item, planned in
            guard let exercise = item.exercise else { return nil }
            var fixed = deload || program?.day.exercises.contains { $0.exerciseKey == exercise.key } == true
            if (item.progression ?? exercise.progression)?.isPercent == true { fixed = true }
            return Row(exercise: exercise, sets: planned.sets, isFixed: fixed)
        }
    }
}

extension CopyShape.Serie {
    init(_ spec: SetSpec) {
        self.init(k: spec.weight, r: spec.kind.isTimed ? nil : spec.reps, s: spec.kind.isTimed ? spec.seconds : nil,
                  t: spec.kind.rawValue, l: spec.side.rawValue, d: spec.dropWeights)
    }
}

/// Lee de Cénit lo que se copia para Claude y ChatGPT, y nada más. Aquí es donde se decide qué sale: **no se leen** las
/// notas, el esfuerzo, las reservas, el pulso, las calorías, el peso corporal, las fotos ni si se terminó antes.
@MainActor
enum AssistantCopyReader {
    static func source(container: ModelContainer, now: Date, historyInPlan: Bool = false) async -> CopySource {
        // Años de historial se leen fuera de la pantalla.
        await WorkoutDigest.warm(container)
        async let workouts = Task.detached(priority: .utility) { Self.workouts(container) }.value
        let context = container.mainContext
        let calendar = WeekPlan.calendar
        let plan = historyInPlan ? AssistantPlan(context: context, now: now, leavesPhone: true) : nil
        let routines = (try? context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt), SortDescriptor(\.key)]))) ?? []
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let swaps = historyInPlan ? [] : (try? context.fetch(FetchDescriptor<DaySwap>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        let enrolled = ProgramStore.active(in: context)
        let fixedKeys = Set(enrolled?.program?.days.compactMap(\.routineKey) ?? [])
        var planned: [String: String] = [:]
        for week in 0...1 {
            // Con lectores mixtos la copia es única: todos reciben el plan guardado, sin pistas del historial.
            let schedule = historyInPlan
                ? HoyData.load(in: context, now: now, weekOffset: week, countsRecords: false)
                : HoyData(now: now, routines: routines, workouts: [], weekOffset: week,
                          swaps: swaps.map(\.value), startedAt: .distantPast, countsRecords: false)
            for day in schedule.days {
                planned[ToolCodec.day(day.date, calendar: calendar)] = day.routineKey
            }
        }
        return CopySource(
            now: now, calendar: calendar, pounds: WeightDisplay.unit == .pounds,
            exercises: exercises.map { .init(id: $0.key, es: $0.name, en: $0.nameEN.isEmpty ? $0.name : $0.nameEN, bodyweight: $0.isBodyweight) },
            routines: routines.map { routine in
                let items = routine.sortedItems.filter { $0.exercise != nil }
                let rows = plan?.rows(of: routine) ?? items.compactMap { item -> AssistantPlan.Row? in
                    guard let exercise = item.exercise else { return nil }
                    let fixed = fixedKeys.contains(routine.key) || (item.progression ?? exercise.progression)?.isPercent == true
                    return .init(exercise: exercise, sets: item.specs, isFixed: fixed)
                }
                return .init(id: routine.key, name: routine.localizedName, weekdays: routine.weekdays.sorted(), minutes: routine.estimatedMinutes,
                             items: zip(items, rows).map { item, row in
                                 .init(exercise: row.exercise.key, sets: row.sets.map(CopyShape.Serie.init), reps: item.repRange, weightFromProgram: row.isFixed)
                             })
            },
            workouts: await workouts, program: program(in: context, now: now, historyInPlan: historyInPlan), planned: planned,
            weeklyGoal: (try? context.fetch(FetchDescriptor<WeeklyGoals>()).first)?.workouts)
    }

    private static func program(in context: ModelContext, now: Date, historyInPlan: Bool) -> CopySource.Program? {
        guard let enrolled = ProgramStore.active(in: context), let program = enrolled.program else { return nil }
        let status = ProgramStore.status(of: enrolled, program: program, workouts: historyInPlan ? ((try? context.fetch(FetchDescriptor<Workout>())) ?? []) : [], now: now)
        guard !status.isFinished else { return nil }
        return .init(es: program.name.es, en: program.name.en, week: status.currentWeek, weeks: status.weeksCount, paused: enrolled.pausedAt != nil,
                     days: program.days.map { .init(es: $0.name.es, en: $0.name.en, routine: $0.routineKey) })
    }

    nonisolated static func workouts(_ container: ModelContainer) -> [CopySource.Workout] {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        var finished = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }, sortBy: [SortDescriptor(\.startedAt)])
        finished.relationshipKeyPathsForPrefetching = [\.sets]
        return ((try? context.fetch(finished)) ?? []).map { workout in
            var order: [String] = []
            var byKey: [String: [CopyShape.Serie]] = [:]
            for set in workout.sortedSets {
                guard let key = set.exercise?.key else { continue }
                if byKey[key] == nil { order.append(key) }
                byKey[key, default: []].append(.init(k: set.weight, r: set.kind.isTimed ? nil : set.reps, s: set.kind.isTimed ? set.seconds : nil,
                                                     t: set.kind.rawValue, l: set.side.rawValue, d: set.dropSegments.map(\.weight)))
            }
            return .init(start: workout.startedAt, routine: workout.routineName, minutes: Int((PastSession.duration(of: workout) / 60).rounded()),
                         items: order.map { .init(exercise: $0, sets: byKey[$0] ?? []) })
        }
    }
}

/// Lo que el enlace le pide a la app.
@MainActor
final class AssistantBridge: AssistantLinkHost {
    private let clock: any SessionClock
    init(clock: any SessionClock) { self.clock = clock }

    func copySource(historyInPlan: Bool) async -> CopySource? {
        guard let container = CenitAgents.container else { return nil }
        return await AssistantCopyReader.source(container: container, now: clock.now, historyInPlan: historyInPlan)
    }

    var copyStamp: String { "\(ModelSaves.revision)|\(ToolCodec.day(clock.now, calendar: WeekPlan.calendar))|\(WeightDisplay.unit.rawValue)" }

    func review(_ proposals: [AssistantProposal]) -> [String: AssistantProposal.Outcome] {
        guard let context = CenitAgents.context else { return [:] }
        return AssistantProposals(context: context, now: clock.now).review(proposals)
    }
}
