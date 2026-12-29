import Foundation
import SwiftData
import UserNotifications
import CenitCore

/// El aviso del fin del descanso cuando la app no está al frente (iPhone bloqueado o en otra app): una notificación
/// local programada a la hora en que termina el descanso, con el sonido y la vibración del sistema.
///
/// Con la app al frente no se ve (no hay `willPresent`): ahí avisan la sesión (sonido y vibración de Ajustes) y la Live
/// Activity. Cada cambio del descanso la reprograma ("+30 s", pausar, reanudar) y saltarlo, terminarlo, terminar la
/// sesión o descartarla la cancelan (`SessionModel.syncRestAlert`).
struct RestAlertRequest: Hashable, Sendable {
    var fireAt: Date
    var title: String
    var body: String
    var sound: Bool
}

@MainActor
protocol RestAlertSink: AnyObject {
    func schedule(_ request: RestAlertRequest)
    func cancel()
}

/// Las notificaciones de verdad (`UNUserNotificationCenter`). Solo programa si ya hay permiso: el permiso se pide en la
/// sesión, en el primer descanso (`RestAlertPermission`).
@MainActor
final class SystemRestAlerts: RestAlertSink {
    nonisolated static let identifier = "cenit.descanso"
    /// Lo más pronto que se programa un aviso (el sistema no acepta cero).
    nonisolated static let soonest: TimeInterval = 0.6

    func schedule(_ request: RestAlertRequest) {
        let interval = request.fireAt.timeIntervalSinceNow
        guard interval >= Self.soonest - 0.1 else { cancel(); return }
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.sound = request.sound ? .default : nil
        content.interruptionLevel = .active
        content.threadIdentifier = Self.identifier
        let notification = UNNotificationRequest(identifier: Self.identifier, content: content,
                                                 trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false))
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
        Task {
            guard await RestAlertPermission.isAuthorized() else { return }
            try? await center.add(notification)
        }
    }

    func cancel() { Self.cancelAll() }

    nonisolated static func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
}

/// El permiso para avisar el fin del descanso. Se pide una sola vez, en el primer descanso, con una explicación antes del
/// diálogo del sistema (si la bienvenida ya lo pidió, no se vuelve a preguntar).
@MainActor
enum RestAlertPermission {
    private static let askedKey = "cenitAvisoDescansoPreguntado"

    static func isAuthorized() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// ¿Toca la explicación? Solo si nunca se ha preguntado (ni aquí ni en la bienvenida).
    static func shouldAsk(defaults: UserDefaults = .standard) async -> Bool {
        guard RestAlerts.isOn(defaults: defaults), !defaults.bool(forKey: askedKey) else { return false }
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        if status != .notDetermined { defaults.set(true, forKey: askedKey) }
        return status == .notDetermined
    }

    /// Dijo que no en iOS (que nunca le hayan preguntado no cuenta).
    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    static func markAsked(defaults: UserDefaults = .standard) { defaults.set(true, forKey: askedKey) }

    /// El diálogo del sistema. Devuelve si dijo que sí.
    static func request(defaults: UserDefaults = .standard) async -> Bool {
        markAsked(defaults: defaults)
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }
}

enum RestAlerts {
    /// Ajustes, Avisos, apaga solo este aviso. Fuera del almacén, para no cambiar su formato.
    static let enabledKey = "cenit.avisoDescanso"
    static func isOn(defaults: UserDefaults = .standard) -> Bool { defaults.object(forKey: enabledKey) as? Bool ?? true }

    /// El aviso de verdad en la app; nada en las demos y las pruebas.
    @MainActor
    static func makeSink() -> RestAlertSink? {
        let testing = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        return testing || DemoScreen.fromLaunchArguments() != nil ? nil : SystemRestAlerts()
    }

    /// "Descanso terminado" · "Serie 2 de Press banca" (o "Sigue con Press inclinado" si cambia de ejercicio).
    static func text(for upcoming: Upcoming, in session: WorkoutSession) -> (title: String, body: String) {
        let title = String(localized: "Descanso terminado")
        switch upcoming {
        case .set(let ref, let number, _, _):
            let name = session.exercise(ref.slot)?.name ?? ""
            return (title, String(localized: "Serie \(number) de \(name)"))
        case .exercise(_, _, let name):
            return (title, String(localized: "Sigue con \(name)"))
        }
    }

    /// Los segundos tras los que se avisa: el temporizador o, por pulso, el tiempo de respaldo (si la app está al frente,
    /// el pulso lo termina antes y el aviso se cancela). Nil sin meta (manual o sin descanso).
    static func seconds(for plan: RestPlan) -> Int? {
        switch plan {
        case .timer(let seconds, _): seconds
        case .heartRate(_, _, _, let fallback, _): fallback
        case .open, .none: nil
        }
    }
}

extension SessionModel {
    /// Programa, mueve o cancela el aviso del fin del descanso según el descanso de ahora. Se llama con cada cambio
    /// (`publishActivity`) y al terminar o descartar (`endActivity`).
    func syncRestAlert() {
        guard let restAlert else { return }
        guard restAlertsOn(), summary == nil, !isPaused, let rest, let seconds = RestAlerts.seconds(for: rest.plan) else {
            if let pending = restAlertRequest {
                if restAlertsOn(), rest == nil, restEndedForActivity, summary == nil {
                    // El descanso terminó solo. Si fue a su hora, la notificación ya está sonando (en el iPhone y, con el
                    // iPhone bloqueado, en el reloj): no se borra. Si el pulso lo terminó antes, avisa ya.
                    if pending.fireAt.timeIntervalSince(clock.now) > 1 {
                        restAlert.schedule(RestAlertRequest(fireAt: Date.now.addingTimeInterval(SystemRestAlerts.soonest),
                                                            title: pending.title, body: pending.body, sound: pending.sound))
                    }
                } else {
                    restAlert.cancel()
                }
            }
            restAlertRequest = nil
            return
        }
        let text = RestAlerts.text(for: rest.then, in: session)
        let request = RestAlertRequest(fireAt: rest.startedAt.addingTimeInterval(Double(seconds)), title: text.title,
                                       body: text.body, sound: restAlertSound)
        guard request != restAlertRequest else { return }
        guard request.fireAt > clock.now else {
            if restAlertRequest != nil { restAlert.cancel() }
            restAlertRequest = nil
            return
        }
        restAlertRequest = request
        restAlert.schedule(request)
    }
}
