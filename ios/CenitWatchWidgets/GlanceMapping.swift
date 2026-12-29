import CenitCore
import CenitDesign
import CenitMotion
import Foundation

/// De la línea de tiempo de la carátula (`WatchGlance.Moment`, CenitMotion) a lo que dibujan sus piezas
/// (`WatchGlanceContent`, CenitDesign). El peso sale con el formato del reloj («34 kg × 10», «45 s»).
enum GlanceMapping {
    static func content(_ moment: WatchGlance.Moment, in glance: WatchGlance) -> WatchGlanceContent {
        if case .idle(let routine?, nil) = moment.kind, glance.isUpcoming(routine, on: moment.date) {
            var day = Date.FormatStyle.dateTime.weekday(.wide)
            day.timeZone = glance.calendar.timeZone
            return WatchGlanceContent(routine: routine.name, trainingType: type(routine.trainingType),
                                      moment: .upcoming(day: routine.day.formatted(day), exercises: routine.exerciseCount), progress: 0)
        }
        return content(moment.kind)
    }

    static func content(_ kind: WatchGlance.Moment.Kind) -> WatchGlanceContent {
        switch kind {
        case .paused(let s):
            WatchGlanceContent(routine: s.routineName, trainingType: type(s.trainingType), moment: .paused(exercise: s.exercise),
                               progress: progress(s))
        case .idle(let routine?, let done?):
            WatchGlanceContent(routine: routine.name, trainingType: type(done.trainingType), moment: .doneToday(sets: done.sets),
                               progress: 1)
        case .idle(nil, let done?):
            WatchGlanceContent(routine: done.routineName, trainingType: type(done.trainingType),
                               moment: .doneToday(sets: done.sets), progress: 1)
        case .idle(let routine?, nil):
            WatchGlanceContent(routine: routine.name, trainingType: type(routine.trainingType),
                               moment: .today(exercises: routine.exerciseCount), progress: 0)
        case .idle(nil, nil):
            WatchGlanceContent(routine: nil, trainingType: nil, moment: .noRoutine)
        case .working(let s):
            WatchGlanceContent(routine: s.routineName, trainingType: type(s.trainingType),
                               moment: .working(exercise: s.exercise, set: s.setNumber, of: s.setCount, load: load(s)),
                               progress: progress(s))
        case .resting(let s):
            WatchGlanceContent(routine: s.routineName, trainingType: type(s.trainingType),
                               moment: .resting(next: s.exercise, set: s.setNumber, of: s.setCount,
                                                since: s.restStartedAt ?? .now, until: s.restEndsAt),
                               progress: progress(s))
        case .finished(let s):
            WatchGlanceContent(routine: s.routineName, trainingType: type(s.trainingType), moment: .finished, progress: 1)
        }
    }

    private static func type(_ raw: String) -> TrainingType? { TrainingType(rawValue: raw) }

    private static func progress(_ s: WatchGlance.Session) -> Double? {
        guard let done = s.setsDone, let total = s.setsTotal, total > 0 else { return nil }
        return min(Double(done) / Double(total), 1)
    }

    private static func load(_ s: WatchGlance.Session) -> String? {
        if let seconds = s.seconds { return "\(seconds) \(WatchText.seconds)" }
        guard s.load.reps > 0 else { return nil }
        let unit: UnitMass = s.unit == .pounds ? .pounds : .kilograms
        if s.load.weight < 0, let assist = BodyLoadFormat.mass(s.load.weight, unit: unit, bodyweight: true) {
            return WatchText.times(assist, s.load.reps)
        }
        guard s.load.weight > 0 else { return "\(s.load.reps) \(WatchText.reps)" }
        return WatchText.times("\(CenitFormat.weight(s.load.weight, unit: unit)) \(unit.symbol)", s.load.reps)
    }
}
