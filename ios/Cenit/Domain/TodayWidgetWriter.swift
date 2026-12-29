import CenitActivity
import CenitCore
import CenitDesign
import Foundation
import SwiftData
import WidgetKit

/// WG: deja lista la semana para el widget de hoy. Sale de `HoyData`, así que dice lo mismo que Hoy (con el programa y los
/// días movidos).
@MainActor
enum TodayWidgetWriter {
    static func refresh(context: ModelContext, now: Date = .now) {
        if TodayGlanceStore.save(glance(context: context, now: now)) {
            WidgetCenter.shared.reloadTimelines(ofKind: TodayGlanceStore.widgetKind)
        }
    }

    static func glance(context: ModelContext, now: Date) -> TodayGlance {
        let routines = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        let byKey = Dictionary(routines.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        func routine(_ key: String?, name: String? = nil, type: TrainingType? = nil, exercises: Int? = nil, minutes: Int? = nil) -> TodayGlance.Routine? {
            let saved = key.flatMap { byKey[$0] }
            guard let shown = name.flatMap({ $0.isEmpty ? nil : $0 }) ?? saved?.localizedName, let type = type ?? saved?.trainingType else { return nil }
            return .init(name: saved?.localizedName ?? shown, type: type, exercises: exercises ?? saved?.sortedItems.count ?? 0,
                         minutes: minutes ?? saved?.estimatedMinutes ?? 0)
        }
        let days = [0, 1].flatMap { offset in
            HoyData.load(in: context, now: now, weekOffset: offset, countsRecords: false).days
        }.map { day in
            let done = day.kind == .done
            let workout = done ? workouts.first { $0.persistentModelID == day.workoutID } : nil
            return TodayGlance.Day(stamp: TodayGlance.stamp(day.date, calendar: WeekPlan.calendar),
                                   routine: day.kind == .rest ? nil : routine(day.routineKey, name: day.workoutName, type: day.type,
                                                    exercises: workout.map { Set($0.sortedSets.compactMap { $0.exercise?.key }).count }, minutes: day.minutes),
                                   isDone: done)
        }
        let open = workouts.first { $0.endedAt == nil }
        return TodayGlance(days: days, goal: WeeklyGoals.current(in: context).workouts,
                           openSession: open.flatMap { routine($0.routineKey, name: $0.routineName, type: $0.trainingType) }, openedAt: open?.startedAt)
    }
}
