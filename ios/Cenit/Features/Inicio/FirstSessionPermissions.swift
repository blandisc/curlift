import Foundation
import SwiftData

/// Los permisos de la primera vez, pedidos donde sirven (onboarding): los avisos en el primer descanso («Avísame al acabar»)
/// y Apple Salud en el Fin de la primera sesión («Guardar en Apple Salud»). Si pedir no se puede, lo dice; nunca falla en
/// silencio.
@MainActor
@Observable
final class FirstSessionPermissions {
    /// Por qué no se conectó Apple Salud.
    enum HealthProblem: Hashable {
        /// La hoja del sistema no se pudo abrir.
        case failed
        /// Este equipo no tiene Apple Salud.
        case unavailable
    }

    private(set) var isRequesting = false
    private(set) var healthProblem: HealthProblem?

    private let context: ModelContext
    private let now: () -> Date

    init(context: ModelContext, now: @escaping () -> Date = { .now }) {
        self.context = context
        self.now = now
    }

    /// Ya se pidió Apple Salud: el Fin no vuelve a ofrecerlo.
    var healthAsked: Bool { OnboardingState.existing(in: context)?.healthRequestedAt != nil }

    /// «Avísame al acabar»: pide el permiso del sistema para el aviso del descanso, y nada más. El recordatorio para
    /// entrenar (`AppSettings.reminderEnabled`) es otra cosa: lo prende y lo apaga solo la persona, en Ajustes. Devuelve si
    /// dio el permiso.
    @discardableResult
    func allowRestAlerts(notifications: any NotificationAuthorizing) async -> Bool {
        isRequesting = true
        defer { isRequesting = false }
        return await notifications.requestAuthorization()
    }

    /// «Guardar en Apple Salud»: abre la hoja del sistema. Devuelve si se completó; si no, `healthProblem` dice por qué.
    @discardableResult
    func connectHealth(_ health: any HealthAuthorizing) async -> Bool {
        isRequesting = true
        defer { isRequesting = false }
        healthProblem = nil
        let completed = health.isAvailable ? await health.requestAuthorization() : false
        OnboardingState.current(in: context).healthRequestedAt = now()
        if !completed { healthProblem = health.isAvailable ? .failed : .unavailable }
        context.saveOrReport()
        return completed
    }
}
