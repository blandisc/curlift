import Foundation
import CenitCore

/// Tu peso anotado en Cénit también va a Apple Salud.
///
/// - **Uno por día y con identidad propia:** la muestra lleva `HKMetadataKeySyncIdentifier` = `cenit.peso.AAAA-MM-DD` (el
///   día de la anotación). Anotar otra vez el mismo día o corregir una anotación vieja guarda con la misma identidad y una
///   versión nueva: Salud reemplaza la muestra en lugar de juntar dos. Quitar la anotación borra esa muestra (Salud solo
///   deja borrar lo que guardó esta app: las lecturas de la báscula nunca se tocan).
/// - **Sin cambio de esquema:** la identidad sale del día, así que `BodyWeightEntry` no guarda nada nuevo. (Un UUID de
///   `HKSample` tampoco serviría: cambia cada vez que la muestra se reemplaza.)
/// - **Sin permiso** no se intenta: se guarda solo en Cénit y la hoja lo dice (`Permission`).
/// - **Sin duplicar en la curva:** la muestra que Cénit escribió vuelve al leer Salud marcada `fromCenit`; el día que tienes
///   tu anotación manda la tuya (`BodyWeightLog.merged`).
enum BodyWeightHealth {
    /// Lo que la hoja "Tu peso de hoy" dice que pasa al guardar.
    enum Permission: String, Hashable, Sendable {
        /// Hay permiso: se guarda en Cénit y en Salud.
        case saves
        /// Nunca se pidió: al guardar, Cénit pide permiso (en contexto) y luego guarda.
        case asks
        /// Se negó: solo en Cénit, con la acción para darlo en Salud.
        case denied
        /// Este equipo no tiene Salud.
        case unavailable
    }

    static func permission(store: (any HealthStoring)?) -> Permission {
        guard let store else { return .saves }
        guard store.isAvailable else { return .unavailable }
        switch store.shareStatus(.bodyMass) {
        case .authorized: return .saves
        case .notDetermined: return .asks
        case .denied: return .denied
        }
    }

    /// La identidad de la muestra del día de `date`.
    static func syncIdentifier(for date: Date, calendar: Calendar = WeekPlan.calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "cenit.peso.%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Guarda (o reemplaza) la muestra de ese día. Devuelve si llegó a Salud.
    @discardableResult
    static func push(date: Date, kilograms: Double, store: any HealthStoring, calendar: Calendar = WeekPlan.calendar) async -> Bool {
        guard store.isAvailable, store.shareStatus(.bodyMass) == .authorized else { return false }
        do {
            try await store.saveBodyMass(HealthBodyMassDraft(date: date, kilograms: kilograms,
                                                             syncIdentifier: syncIdentifier(for: date, calendar: calendar)))
            healthLog.info("Peso guardado en Salud: \(syncIdentifier(for: date, calendar: calendar), privacy: .public)")
            return true
        } catch {
            healthLog.error("No se guardó el peso en Salud: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// Borra la muestra de ese día que guardó Cénit. Devuelve si se borró.
    @discardableResult
    static func remove(date: Date, store: any HealthStoring, calendar: Calendar = WeekPlan.calendar) async -> Bool {
        guard store.isAvailable, store.shareStatus(.bodyMass) == .authorized else { return false }
        do {
            try await store.deleteBodyMass(syncIdentifier: syncIdentifier(for: date, calendar: calendar))
            return true
        } catch {
            healthLog.error("No se borró el peso de Salud: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
