import CenitDesign
import Foundation
import UserNotifications

/// El fin del descanso cuando Salud no tiene la app despierta (otra app tomó el entrenamiento, o no hay permiso): con la muñeca
/// abajo el reloj la duerme y su propia vibración no llega. Con la app abierta el sistema no lo enseña: vibra ella.
@MainActor
protocol RestNoticing {
    func schedule(at date: Date)
    func cancel()
}

@MainActor
final class SystemRestNotice: RestNoticing {
    private static let id = "cenit.descanso"
    private var pending: Task<Void, Never>?

    func schedule(at date: Date) {
        cancel()
        pending = Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true, !Task.isCancelled else { return }
            let left = date.timeIntervalSinceNow
            guard left > 0 else { return }
            let content = UNMutableNotificationContent()
            content.title = WatchText.restEnded
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            try? await center.add(UNNotificationRequest(identifier: Self.id, content: content,
                                                       trigger: UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false)))
            // Se saltó el descanso mientras se guardaba.
            if Task.isCancelled { center.removePendingNotificationRequests(withIdentifiers: [Self.id]) }
        }
    }

    func cancel() {
        pending?.cancel()
        pending = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.id])
    }
}
