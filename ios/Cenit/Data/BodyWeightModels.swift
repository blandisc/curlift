import Foundation
import SwiftData

/// Tu peso anotado a mano en Cénit (segunda versión del esquema). Lo que anotas vive aquí, en el almacén y en el respaldo, y Cuerpo lo junta
/// con las lecturas de Salud. También va a Apple Salud si hay permiso (`BodyWeightHealth`: una muestra por día con
/// su identidad; corregir la reemplaza y quitar la borra). Uno por día: anotar otra vez el mismo día lo corrige. Listo para
/// CloudKit: todo con valor por omisión, sin relaciones ni atributos únicos.
@Model
final class BodyWeightEntry {
    /// Cuándo te pesaste.
    var date: Date = Date.distantPast
    var kilograms: Double = 0

    init(date: Date, kilograms: Double) {
        self.date = date
        self.kilograms = kilograms
    }

    /// Como lectura, para juntarla con las de Salud.
    var reading: BodyMassReading { BodyMassReading(date: date, kilograms: kilograms, isOwn: true) }
}

enum BodyWeightSchema {
    static let models: [any PersistentModel.Type] = [BodyWeightEntry.self]
}

/// Anotar, corregir y quitar tu peso.
@MainActor
enum BodyWeightLog {
    /// Lo que se acepta (kilos): ni menos ni más de lo que pesa una persona.
    static let range: ClosedRange<Double> = 20...350

    /// Todas, de la más vieja a la más nueva.
    static func entries(in context: ModelContext) -> [BodyWeightEntry] {
        (try? context.fetch(FetchDescriptor<BodyWeightEntry>(sortBy: [SortDescriptor(\.date)]))) ?? []
    }

    /// La de ese día, si ya anotaste.
    static func entry(on day: Date, in context: ModelContext, calendar: Calendar = WeekPlan.calendar) -> BodyWeightEntry? {
        entries(in: context).last { calendar.isDate($0.date, inSameDayAs: day) }
    }

    /// Anota tu peso de hoy (si ya habías anotado hoy, lo corrige) y lo deja como tu peso del perfil (las calorías de la
    /// sesión salen de ahí). Fuera del rango, nada.
    @discardableResult
    static func record(_ kilograms: Double, now: Date, in context: ModelContext,
                       calendar: Calendar = WeekPlan.calendar,
                       health: (any HealthStoring)? = HealthServices.store) -> BodyWeightEntry? {
        guard range.contains(kilograms) else { return nil }
        let entry: BodyWeightEntry
        if let today = self.entry(on: now, in: context, calendar: calendar) {
            today.kilograms = kilograms
            today.date = now
            entry = today
        } else {
            entry = BodyWeightEntry(date: now, kilograms: kilograms)
            context.insert(entry)
        }
        UserProfile.current(in: context).bodyMassKilograms = kilograms
        context.saveOrReport()
        sendToHealth(date: entry.date, kilograms: kilograms, health: health, calendar: calendar)
        return entry
    }

    /// Corrige una anotación (de cualquier día). En Salud se reemplaza la muestra de ese día.
    static func correct(_ entry: BodyWeightEntry, to kilograms: Double, in context: ModelContext,
                        health: (any HealthStoring)? = HealthServices.store) {
        guard range.contains(kilograms) else { return }
        entry.kilograms = kilograms
        if entries(in: context).last === entry { UserProfile.current(in: context).bodyMassKilograms = kilograms }
        context.saveOrReport()
        sendToHealth(date: entry.date, kilograms: kilograms, health: health, calendar: WeekPlan.calendar)
    }

    /// Quita una anotación tuya. En Salud se borra solo la muestra que guardó Cénit ese día (las de la báscula no se tocan).
    static func delete(_ entry: BodyWeightEntry, in context: ModelContext, health: (any HealthStoring)? = HealthServices.store) {
        let date = entry.date
        context.delete(entry)
        context.saveOrReport()
        guard let health else { return }
        Task { await BodyWeightHealth.remove(date: date, store: health) }
    }

    private static func sendToHealth(date: Date, kilograms: Double, health: (any HealthStoring)?, calendar: Calendar) {
        guard let health else { return }
        Task { await BodyWeightHealth.push(date: date, kilograms: kilograms, store: health, calendar: calendar) }
    }

    /// Tus lecturas de Salud con las tuyas, en orden de fecha. El día que anotaste tú, manda lo tuyo (lo escribiste a
    /// propósito) y la de Salud de ese día se deja fuera: la curva no brinca dos veces el mismo día. Así tampoco cuenta dos
    /// veces la muestra que Cénit guardó en Salud con tu anotación (`fromCenit`).
    nonisolated static func merged(_ health: [BodyMassReading], own: [BodyMassReading],
                                   calendar: Calendar = WeekPlan.calendar) -> [BodyMassReading] {
        let days = Set(own.map { calendar.startOfDay(for: $0.date) })
        return (health.filter { !days.contains(calendar.startOfDay(for: $0.date)) } + own).sorted { $0.date < $1.date }
    }
}
