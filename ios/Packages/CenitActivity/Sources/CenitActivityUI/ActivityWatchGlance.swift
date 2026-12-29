import CenitActivity
import CenitDesign
import Foundation

/// La Live Activity en el Smart Stack del Apple Watch (`ActivityFamily.small`). En vez de la versión que watchOS arma sola
/// achicando la pantalla bloqueada, se dibuja con las mismas piezas que la tarjeta del reloj (`WatchGlanceRectangular`): la
/// carátula se ve igual la lleve el iPhone o el reloj.
extension ActivityPresentation {
    public var watchGlance: WatchGlanceContent {
        let progress = state.setsTotal > 0 ? min(Double(state.setsDone) / Double(state.setsTotal), 1) : nil
        switch state.phase {
        case .working:
            return WatchGlanceContent(routine: attributes.routineName, trainingType: attributes.trainingType,
                                      moment: .working(exercise: state.exercise, set: state.set, of: state.setCount,
                                                       load: glanceLoad(state.load)),
                                      progress: progress)
        case .resting:
            let rest = state.rest
            let (name, number, count): (String, Int, Int) = switch state.next {
            case .set(let number, let exercise, _): (exercise, number, state.setCount)
            case .exercise(let name, let sets, _): (name, 1, sets)
            case .finish: (state.exercise, state.setCount, state.setCount)
            }
            let pulse = self.pulse
            return WatchGlanceContent(routine: attributes.routineName, trainingType: attributes.trainingType,
                                      moment: .resting(next: name, set: number, of: count, since: rest?.startedAt ?? .now,
                                                       until: pulse == nil ? rest?.endsAt : nil,
                                                       heartRate: pulse?.heartRate, goal: pulse?.goal),
                                      progress: progress)
        }
    }

    /// «34 kg × 10» (sin peso: «10 reps»), como en el reloj.
    private func glanceLoad(_ load: State.Load) -> String? {
        guard load.reps > 0 else { return nil }
        if load.weight < 0, let assist = BodyLoadFormat.mass(load.weight, unit: unit, bodyweight: true) {
            return WatchText.times(assist, load.reps)
        }
        guard load.weight > 0 else { return "\(load.reps) \(WatchText.reps)" }
        return WatchText.times("\(number(load.weight)) \(unit.symbol)", load.reps)
    }
}
