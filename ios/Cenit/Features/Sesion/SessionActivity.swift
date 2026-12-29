import OSLog
import ActivityKit
import CenitActivity
import CenitCore
import CenitDesign
import Foundation

/// A dónde va el estado de la sesión para la Live Activity. En la app es `LiveActivitySink`; en las pruebas, uno que anota.
@MainActor
protocol SessionActivitySink: AnyObject {
    func start(_ attributes: CenitActivityAttributes, state: CenitActivityAttributes.ContentState)
    /// Retoma una actividad viva tras relanzar la app. `false` si no había.
    func resume() -> Bool
    /// `alert`: el sistema la muestra al frente. Solo para "descanso terminado".
    func update(_ state: CenitActivityAttributes.ContentState, alert: Bool)
    func end()
}

// MARK: - De la sesión al estado de la actividad

extension SessionModel {
    typealias ActivityState = CenitActivityAttributes.ContentState

    var activityAttributes: CenitActivityAttributes {
        CenitActivityAttributes(routineName: session.routineName, trainingType: type, startedAt: session.startedAt,
                                weightUnit: WeightDisplay.unit.activityUnit)
    }

    /// El estado de la Live Activity ahora: de `WorkoutSession`, `NextStep` y `RestPlan` a datos (la extensión los localiza).
    /// En serie muestra lo que toca levantar; en descanso, la serie que se acaba de hacer, el temporizador o el pulso, y lo que sigue.
    func activityState(now date: Date) -> ActivityState {
        let exercises = session.exercises
        let progress = exercises.map { ex in
            ActivityExerciseProgress(sets: ex.sets.count,
                                     done: ex.sets.indices.filter { session.status(of: SetRef(slot: ex.id, index: $0)) == .done }.count)
        }
        let done = session.progress.done
        let total = session.progress.total
        // El reloj de la cabecera corre desde el inicio más las pausas, y se detiene mientras está en pausa.
        let clockStart = session.startedAt.addingTimeInterval(session.pausedSeconds)
        let clockPausedAt = session.pausedAt

        if let rest, let ex = session.exercise(rest.after.slot) {
            let log = session.log(rest.after)
            let reference = session.pausedAt ?? date
            return ActivityState(
                exercise: ex.name, exerciseKey: ex.exerciseID, set: setNumber(rest.after), setCount: session.number(of: rest.after)?.count ?? ex.sets.count,
                load: .init(weight: log?.performance.weight ?? 0, reps: log?.performance.reps ?? 0),
                rir: log?.rpe.map { Int((10 - $0).rounded()) }, lastTime: lastTime(of: ex), phase: .resting,
                rest: activityRest(rest, at: reference), next: activityNext(rest.then),
                setsDone: done, setsTotal: total, exercises: progress,
                currentExercise: exercises.firstIndex { $0.id == ex.id } ?? 0, clockStart: clockStart, clockPausedAt: clockPausedAt,
                weightUnit: WeightDisplay.unit.activityUnit, isBodyweight: info(for: ex)?.isBodyweight ?? false)
        }

        guard let ref = current, let ex = session.exercise(ref.slot), let spec = session.spec(ref) else {
            let last = exercises.last
            return ActivityState(exercise: last?.name ?? session.routineName, exerciseKey: last?.exerciseID, set: last?.sets.count ?? 0, setCount: last?.sets.count ?? 0,
                                 load: .init(weight: 0, reps: 0), phase: .working, next: .finish, setsDone: done, setsTotal: total,
                                 exercises: progress, currentExercise: max(0, exercises.count - 1), clockStart: clockStart,
                                 clockPausedAt: clockPausedAt, weightUnit: WeightDisplay.unit.activityUnit)
        }
        let weight = spec.kind.isTimed ? 0 : draftWeight
        let reps = spec.kind.isTimed ? (spec.seconds ?? 0) : draftReps
        let next: ActivityState.Next = switch nextStep {
        case .rest(_, let then): activityNext(then)
        case .supersetNoRest(let then): activityNext(then)
        case .dropNoRest(let dropWeight): .set(number: setNumber(ref), exercise: ex.name, load: .init(weight: dropWeight, reps: draftReps))
        case .finish: .finish
        }
        return ActivityState(
            exercise: ex.name, exerciseKey: ex.exerciseID, set: setNumber(ref), setCount: session.number(of: ref)?.count ?? ex.sets.count, load: .init(weight: weight, reps: reps),
            rir: spec.targetRPE.map { Int((10 - $0).rounded()) }, lastTime: lastTime(of: ex), phase: .working,
            next: next, setsDone: done, setsTotal: total, exercises: progress,
            currentExercise: exercises.firstIndex { $0.id == ex.id } ?? 0, clockStart: clockStart, clockPausedAt: clockPausedAt,
            weightUnit: WeightDisplay.unit.activityUnit, needsWeight: weightMissing,
            restEnded: restEndedForActivity && rest == nil, isBodyweight: info(for: ex)?.isBodyweight ?? false)
    }

    private func lastTime(of exercise: SessionExercise) -> ActivityState.Load? {
        info(for: exercise)?.lastTime.map { .init(weight: $0.weight, reps: $0.reps) }
    }

    /// Por tiempo: termina en `startedAt + segundos`. Por pulso: la meta, el pico, la curva y el máximo; sin señal, el tiempo de respaldo.
    /// Manual: sin fin, cuenta hacia arriba.
    private func activityRest(_ run: RestRun, at date: Date) -> ActivityState.Rest {
        let bpm = heartRate.heartRate(at: date, restStartedAt: run.startedAt).map { Int($0.rounded()) }
        switch run.plan {
        case .timer(let seconds, _):
            return .init(kind: .time, startedAt: run.startedAt, endsAt: run.startedAt.addingTimeInterval(TimeInterval(seconds)),
                         heartRate: bpm, canShorten: canShortenRest)
        case .heartRate(_, let minimum, let maximum, let fallback, _):
            let peak = heartRate.peak(restStartedAt: run.startedAt)
            let live = heartRate.heartRate(at: date, restStartedAt: run.startedAt)
            let status = RestClock.status(run.plan, elapsed: date.timeIntervalSince(run.startedAt),
                                          heartRate: live, peak: peak, zones: heartRate.zones)
            guard let live, let goal = status.targetHeartRate else {
                return .init(kind: .time, startedAt: run.startedAt,
                             endsAt: run.startedAt.addingTimeInterval(TimeInterval(fallback)), usesPulseFallback: true,
                             canShorten: canShortenRest)
            }
            let reading = Int(live.rounded(status.phase == .waitingForHeartRate ? .up : .toNearestOrAwayFromZero))
            let samples = heartRate.readings(from: run.startedAt, to: date).map { Int($0.rounded()) }
            return .init(kind: .heartRate, startedAt: run.startedAt, endsAt: run.startedAt.addingTimeInterval(TimeInterval(maximum)),
                         heartRate: reading, heartRateGoal: Int(goal.rounded(.down)),
                         heartRatePeak: peak.map { Int($0.rounded()) }, heartRateSamples: samples, minimumSeconds: minimum,
                         canShorten: canShortenRest, minimumReached: date.timeIntervalSince(run.startedAt) >= Double(minimum))
        case .open, .none:
            return .init(kind: .time, startedAt: run.startedAt, endsAt: nil, heartRate: bpm)
        }
    }

    /// "Serie 3 · Press inclinado, 34 × 10" o "Elevaciones laterales, 3 × 12 · 8 kg".
    private func activityNext(_ upcoming: Upcoming) -> ActivityState.Next {
        switch upcoming {
        case .set(let ref, let number, _, _):
            let spec = session.spec(ref)
            return .set(number: number, exercise: session.exercise(ref.slot)?.name ?? "",
                        load: .init(weight: spec?.weight ?? 0, reps: spec?.reps ?? spec?.seconds ?? 0))
        case .exercise(let ref, _, let name):
            let working = session.exercise(ref.slot)?.sets.filter(\.kind.isWorking) ?? []
            let first = working.first
            return .exercise(name: name, sets: working.count,
                             load: .init(weight: first?.weight ?? 0, reps: first?.reps ?? first?.seconds ?? 0))
        }
    }
}

// MARK: - La Live Activity de verdad

/// Manda los estados a `LiveActivityController`, uno detrás de otro (sin que se crucen), y solo a **su** actividad
/// (UNA-SESION): el fin de una sesión que se terminó para empezar otra ya no quita ni pisa la actividad de la nueva.
@MainActor
final class LiveActivitySink: SessionActivitySink {
    private let controller: LiveActivityController
    private let checksAuthorization: Bool
    private var last: Task<Void, Never>?
    /// La actividad de esta sesión (la que empezó o la que retomó).
    private(set) var activityID: String?

    init(controller: LiveActivityController = .shared, checksAuthorization: Bool = true) {
        self.controller = controller
        self.checksAuthorization = checksAuthorization
    }

    /// Espera a que se mande todo lo pendiente (las pruebas).
    func settle() async { await last?.value }

    func start(_ attributes: CenitActivityAttributes, state: CenitActivityAttributes.ContentState) {
        do {
            activityID = try controller.start(attributes, state: state, checksAuthorization: checksAuthorization)
        } catch {
            activityID = nil
            Logger(subsystem: "com.cenit.app", category: "LiveActivity")
                .error("ActivityKit rechazó el inicio de la Actividad en Vivo: \(error, privacy: .public)")
        }
    }

    func resume() -> Bool {
        activityID = controller.resume()
        return controller.isRunning
    }

    func update(_ state: CenitActivityAttributes.ContentState, alert: Bool) {
        guard let id = activityID else { return }
        let previous = last
        let controller = controller
        let configuration = alert
            ? AlertConfiguration(title: "Descanso terminado", body: "Sigue tu siguiente serie", sound: .default)
            : nil
        last = Task {
            await previous?.value
            await controller.update(id: id, state, alert: configuration)
        }
    }

    func end() {
        guard let id = activityID else { return }
        activityID = nil
        let previous = last
        let controller = controller
        last = Task {
            await previous?.value
            await controller.end(id: id)
        }
    }
}

// MARK: - Los botones de la actividad

/// Atiende los botones de la Live Activity y de la isla (el intent corre en el proceso de la app) y se los pasa a la
/// sesión abierta. Se registra al arrancar: `CenitActivityActions.handler = SessionActivityBridge(app:)`.
@MainActor
final class SessionActivityBridge: CenitActivityActionHandling {
    private weak var app: AppModel?

    init(app: AppModel) {
        self.app = app
    }

    func handle(_ action: CenitActivityAction) async {
        app?.session?.handle(action)
    }
}

extension WeightUnit {
    /// La unidad para la Live Activity (los pesos del estado van en kilos; la placa los muestra en esta).
    var activityUnit: CenitActivityAttributes.WeightUnit { self == .pounds ? .pounds : .kilograms }
}
