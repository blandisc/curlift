import CenitMotion
import Foundation
import Observation
import WidgetKit

/// Escribe lo que se ve en la carátula (Smart Stack y complicaciones) en `WatchGlanceStore`, y recarga los widgets solo
/// cuando cambia algo que se ve.
///
/// No vive dentro de `WorkoutManager`: lo observa (`withObservationTracking`) y lee lo que ya publica (la fase, el estado
/// de la sesión, quién la lleva y el resumen al terminar) y la rutina de hoy de `WatchConnector`. La cuenta del descanso
/// no se escribe cada segundo: la extensión la dibuja sola con `Text(timerInterval:)`.
@MainActor
final class WatchGlanceWriter {
    static let shared = WatchGlanceWriter()

    private let manager: WorkoutManager
    private let connector: WatchConnector
    private var glance: WatchGlance
    /// El tipo de la última sesión que se vio (el resumen no lo trae).
    private var lastType: String?
    private var recordedFinish = false
    /// Lo de antes de anotar este final, por si se descarta.
    private var beforeFinish: (finished: WatchGlance.Finished?, starts: [Int])?
    private var started = false

    init(manager: WorkoutManager = .shared, connector: WatchConnector = .shared) {
        self.manager = manager
        self.connector = connector
        glance = WatchGlanceStore.load() ?? WatchGlance(updatedAt: .now)
    }

    /// Empieza a seguir la app (una vez, al abrir).
    func start() {
        guard !started else { return }
        started = true
        observe()
    }

    private func observe() {
        withObservationTracking {
            update()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
    }

    private func update(now: Date = .now) {
        var next = glance
        next.updatedAt = now
        let plan = connector.plan
        next.today = plan?.today.map(WatchGlance.Routine.init)
        next.next = plan?.next.map(WatchGlance.Routine.init)
        next.timeZoneID = plan?.timeZoneID

        let training = manager.phase == .running || manager.phase == .starting
        if training, let state = manager.currentState, let display = state.display {
            next.session = WatchGlance.Session(routineName: state.routineName, display: display,
                                               phoneLeads: manager.mode == .online)
            lastType = display.trainingType
            recordedFinish = false
            beforeFinish = nil
        } else {
            next.session = nil
        }

        // Al terminar: «Hecha hoy» y un inicio más para la hora de siempre (una vez por entrenamiento).
        if let summary = manager.finishedSummary, !recordedFinish {
            recordedFinish = true
            beforeFinish = (next.lastFinished, next.usualStarts)
            let end = manager.finishedAt ?? now
            let start = manager.workoutStart ?? end.addingTimeInterval(-Double(summary.minutes) * 60)
            next.lastFinished = WatchGlance.Finished(routineName: summary.routineName,
                                                     trainingType: lastType ?? next.today?.trainingType ?? "",
                                                     startedAt: start, endedAt: end, sets: summary.summary.sets)
            next.remember(start: start)
        }

        // Lo que se descartó no es «Hecha hoy» ni cuenta para la hora de siempre.
        switch manager.outcome {
        case .discarded?, .discardPending?, .discardedOnPhone?:
            if let before = beforeFinish {
                next.lastFinished = before.finished
                next.usualStarts = before.starts
                beforeFinish = nil
            }
        default: break
        }

        guard !next.sameContent(as: glance) else { return }
        glance = next
        WatchGlanceStore.save(next)
        WidgetCenter.shared.reloadTimelines(ofKind: WatchGlanceStore.widgetKind)
    }
}
