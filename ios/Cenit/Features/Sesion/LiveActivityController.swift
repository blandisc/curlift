import ActivityKit
import AppIntents
import CenitActivity
import Foundation
import OSLog

/// Lo que el controlador necesita de ActivityKit. En la app es `ActivityKitStore`; en las pruebas, uno en memoria.
@MainActor
protocol LiveActivityStore: AnyObject {
    /// Los ids de las actividades de Cénit que el sistema muestra o va a mostrar, la más nueva al final.
    func liveIDs() -> [String]
    func request(_ attributes: CenitActivityAttributes, content: ActivityContent<CenitActivityAttributes.ContentState>) throws -> String
    func update(id: String, content: ActivityContent<CenitActivityAttributes.ContentState>, alert: AlertConfiguration?) async
    func end(id: String, content: ActivityContent<CenitActivityAttributes.ContentState>?) async
    /// Avisa cada vez que el sistema da a conocer una actividad de Cénit (también las que ya existían y llegan tarde al
    /// relanzar la app).
    func observe(_ appeared: @escaping @MainActor (String) -> Void)
}

/// Empieza, actualiza y termina la Live Activity de la sesión (pantalla bloqueada y Dynamic Island).
///
/// Solo sabe de `CenitActivityAttributes.ContentState`: no conoce la sesión. La sesión le habla por medio de
/// `LiveActivitySink` (`SessionActivity.swift`):
/// - al empezar la sesión (`AppModel.start`) la empieza con `SessionModel.activityState(now:)`;
/// - al marcar o saltar una serie, al empezar, saltar o terminar un descanso, al sumar 30 s, al pausar y en los
///   subflujos (reemplazar, quitar, ordenar…) la actualiza; con el pulso, como mucho cada 5 s
///   (`NSSupportsLiveActivitiesFrequentUpdates` ya está en la Info.plist). Los temporizadores corren solos.
/// - el aviso al frente (`alert`) solo se usa cuando el descanso termina solo;
/// - al terminar o descartar la sesión, la quita.
///
/// UNA-SESION (iPhone Duo): cada sesión habla solo de **su** actividad, por su id. Antes había un solo `activityID` para
/// todas: al «Terminar y empezar otra», el fin de la primera (que llega después, en su cola) quitaba la actividad de la
/// nueva, sus últimas actualizaciones pisaban a la nueva, y una actividad recién pedida (todavía `pending`) no se quitaba al
/// empezar otra: quedaban dos sesiones, una encima de otra, en la pantalla bloqueada y en la pantalla de fuera del Duo. Los
/// botones llegan por `CenitActivityActions.handler = SessionActivityBridge(app)` (se registra en `CenitApp`).
@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()

    typealias State = CenitActivityAttributes.ContentState

    private let log = Logger(subsystem: "com.cenit.app", category: "LiveActivity")
    private let store: LiveActivityStore
    /// El id de la actividad de la sesión abierta (la demo y `isRunning`). Se guarda el id y no la `Activity`, que no es
    /// `Sendable`.
    private(set) var activityID: String?

    init(store: LiveActivityStore = ActivityKitStore()) {
        self.store = store
        store.observe { [weak self] _ in self?.keepOnlyCurrent() }
    }

    /// DOS-AVISOS: al relanzar la app, `Activity.activities` puede venir vacía unos instantes aunque la actividad de antes
    /// siga en pantalla. `resume` no la veía, la sesión pedía otra y quedaban dos «Serie 1 de 8». Cada vez que el sistema da
    /// a conocer una actividad (llegue cuando llegue) se deja solo la de la sesión abierta; sin sesión, la más nueva.
    func keepOnlyCurrent() {
        let live = store.liveIDs()
        guard live.count > 1 else {
            if activityID == nil { activityID = live.last }
            return
        }
        let keep = activityID.flatMap { live.contains($0) ? $0 : nil } ?? live.last!
        activityID = keep
        log.info("Había \(live.count, privacy: .public) Live Activities; se deja \(keep, privacy: .public)")
        for id in live where id != keep { Task { await store.end(id: id, content: nil) } }
    }

    /// Si la persona permite Live Activities para Cénit.
    var isEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// Hay una actividad viva.
    var isRunning: Bool { activityID.map { store.liveIDs().contains($0) } ?? false }

    /// Recupera la actividad que siga viva tras relanzar la app (la del sistema sobrevive al proceso). Si quedaron varias,
    /// se queda la más nueva y las demás se quitan: nunca dos a la vez. Devuelve el id retomado.
    @discardableResult
    func resume() -> String? {
        let live = store.liveIDs()
        activityID = live.last
        for id in live.dropLast() { Task { await store.end(id: id, content: nil) } }
        return activityID
    }

    /// Empieza la actividad y quita cualquier otra de Cénit (solo hay una sesión a la vez). Necesita la app al frente.
    @discardableResult
    func start(_ attributes: CenitActivityAttributes, state: State, checksAuthorization: Bool = true) throws -> String? {
        if checksAuthorization, !isEnabled {
            log.info("Live Activities desactivadas por la persona")
            return nil
        }
        for old in store.liveIDs() { Task { await store.end(id: old, content: nil) } }
        let started = try store.request(attributes, content: content(state))
        activityID = started
        log.info("Live Activity empezada: \(started, privacy: .public)")
        return started
    }

    /// Cambia lo que muestra la actividad `id` (la de quien llama). Los temporizadores corren solos.
    /// Con `alert`, el sistema la muestra al frente (isla expandida o, sin isla, como aviso arriba): úsalo solo
    /// para lo importante, por ejemplo "descanso terminado".
    func update(id: String, _ state: State, alert: AlertConfiguration? = nil) async {
        await store.update(id: id, content: content(state), alert: alert)
    }

    /// Cambia lo que muestra la actividad de la sesión abierta (la demo).
    func update(_ state: State, alert: AlertConfiguration? = nil) async {
        guard let activityID else { return }
        await update(id: activityID, state, alert: alert)
    }

    /// Quita todas las actividades de Cénit, también las que quedaron sin sesión (la app se cerró a la fuerza): al borrar
    /// todo o restaurar un respaldo no debe quedar una isla de una sesión que ya no existe.
    func endAll() async {
        activityID = nil
        for id in store.liveIDs() { await store.end(id: id, content: nil) }
    }

    /// Termina la actividad `id` y solo esa: la de otra sesión que ya empezó no se toca. Con `state` deja ese último
    /// estado visible un rato; sin él, la quita ya.
    func end(id: String, _ state: State? = nil) async {
        if activityID == id { activityID = nil }
        await store.end(id: id, content: state.map(content))
    }

    /// La actividad se marca vieja si el descanso terminó hace un minuto y nadie la actualizó
    /// (la app murió): el sistema lo indica y deja de prometer un tiempo que ya pasó.
    private func content(_ state: State) -> ActivityContent<State> {
        let stale = state.rest?.endsAt.map { $0.addingTimeInterval(60) }
        // El descanso que acaba de empezar es lo más relevante para la isla.
        return ActivityContent(state: state, staleDate: stale, relevanceScore: state.phase == .resting ? 100 : 50)
    }
}

/// ActivityKit de verdad. Cuenta como viva también la recién pedida (`pending`): si no, al empezar otra sesión enseguida
/// no se quitaba y se veían dos.
@MainActor
final class ActivityKitStore: LiveActivityStore {
    typealias Content = ActivityContent<CenitActivityAttributes.ContentState>

    func liveIDs() -> [String] { Self.live().map(\.id) }

    func request(_ attributes: CenitActivityAttributes, content: Content) throws -> String {
        try Activity.request(attributes: attributes, content: content, pushType: nil).id
    }

    func update(id: String, content: Content, alert: AlertConfiguration?) async {
        await Self.update(id: id, content: content, alert: alert)
    }

    func end(id: String, content: Content?) async {
        await Self.end(id: id, content: content)
    }

    private var watcher: Task<Void, Never>?

    func observe(_ appeared: @escaping @MainActor (String) -> Void) {
        watcher?.cancel()
        watcher = Task { @MainActor in
            for await activity in Activity<CenitActivityAttributes>.activityUpdates {
                appeared(activity.id)
            }
        }
    }

    // Fuera del actor principal: `Activity` no es `Sendable`; cada operación la busca por su id.
    private nonisolated static func live() -> [Activity<CenitActivityAttributes>] {
        Activity<CenitActivityAttributes>.activities
            .filter { $0.activityState == .active || $0.activityState == .stale || $0.activityState == .pending }
    }

    private nonisolated static func update(id: String, content: Content, alert: AlertConfiguration?) async {
        await live().first { $0.id == id }?.update(content, alertConfiguration: alert)
    }

    private nonisolated static func end(id: String, content: Content?) async {
        await live().first { $0.id == id }?.end(content, dismissalPolicy: content == nil ? .immediate : .default)
    }
}

/// Registra en la app los intents del paquete `CenitActivity` (el botón de la Live Activity corre aquí).
struct CenitAppIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [CenitActivityIntents.self] }
}

#if DEBUG
extension LiveActivityController {
    private static func demoPulseFallback(now: Date) -> State {
        var fallback = State.sampleTimeRest(now: now)
        fallback.rest?.usesPulseFallback = true
        return fallback
    }

    /// `-cenitScreen live-demo [-cenitLiveState activo|tiempo|pulso|pulso-tras-minimo]`: empieza la actividad con el ejemplo
    /// del diseño.
    func startDemo(_ defaults: UserDefaults = .standard) {
        let now = Date.now
        let mode = LaunchFlags.argument("-cenitLiveState") ?? LaunchFlags.string("cenitLiveState", defaults)
        var state: State = switch mode {
        case "tiempo": .sampleTimeRest(now: now)
        case "sin-pulso":
            Self.demoPulseFallback(now: now)
        case "pulso": .samplePulseRest(now: now)
        case "pulso-transicion": .samplePulseRest(now: now.addingTimeInterval(-38))
        case "pulso-tras-minimo": .samplePulseRest(now: now.addingTimeInterval(-60))
        default: .sampleWorking
        }
        if mode == "pulso-transicion" { state.rest?.minimumReached = false }
        let initialState = state
        do {
            let id = try start(.sample(now: now), state: initialState)
            if mode == "pulso-transicion", let id,
               let rest = state.rest, let minimum = rest.minimumSeconds {
                let cutoff = rest.startedAt.addingTimeInterval(Double(minimum))
                BackgroundWork.finish("Curlift: prueba del mínimo") {
                    try? await Task.sleep(for: .seconds(max(0, cutoff.timeIntervalSinceNow)))
                    var updated = initialState
                    updated.rest?.minimumReached = true
                    await self.update(id: id, updated)
                }
            }
            // Con `-cenitLiveAlert YES`, a los 4 s la actualiza con aviso: en un iPhone sin isla la pantalla
            // bloqueada aparece como aviso arriba, y así se puede capturar en el simulador.
            if LaunchFlags.bool("cenitLiveAlert", defaults) {
                Task {
                    try? await Task.sleep(for: .seconds(4))
                    await update(initialState, alert: AlertConfiguration(title: "Curlift", body: "Sesión en curso", sound: .default))
                }
            }
        } catch {
            log.error("No se pudo empezar la Live Activity de ejemplo: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
