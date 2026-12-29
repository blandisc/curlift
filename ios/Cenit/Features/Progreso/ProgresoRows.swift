import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

extension ProgressPeriod {
    var title: Text {
        switch self {
        case .month: Text("Mes")
        case .threeMonths: Text("3 meses")
        case .year: Text("Año")
        case .all: Text("Todo")
        }
    }
}

// MARK: - Historial y Peso corporal

/// Lo de Apple Salud para la fila "Cuerpo": el último peso, cuánto cambió en 3 meses y la última grasa corporal. Sin
/// lecturas (o sin permiso), vacío: la fila dice "Conecta Apple Salud".
struct BodyWeightSummary: Equatable {
    var latest: Double?
    var change: Double?
    /// «−1.2 kg en 3 meses» o «Sin cambios en 3 meses»: la frase con la que abre su hoja.
    var changeLine: String?
    /// La última grasa corporal (0 a 100).
    var bodyFat: Double?
    /// Tu peso en los últimos 3 meses (la curva de la ficha Cuerpo del bento).
    var curve: [Double] = []
    /// Las lecturas de esos 3 meses, con su fecha (la curva suave y cuándo te pesaste).
    var readings: [BodyMassReading] = []
    /// Hay pesos anotados en Cénit: la fila ya no dice solo "Apple Salud".
    var hasOwn = false

    /// Lo de Salud junto con tu peso anotado en Cénit (`own`).
    static func load(now: Date, own: [BodyMassReading] = []) async -> BodyWeightSummary {
        let start = WeekPlan.calendar.date(byAdding: .year, value: -1, to: now) ?? .distantPast
        let readings = await HealthServices.health.bodyMassHistory(from: start, to: now)
        let fat = await HealthServices.health.bodyHistory(.bodyFat, from: start, to: now).last?.kilograms
        return make(health: readings, own: own.filter { $0.date >= start }, bodyFat: fat, now: now)
    }

    static func make(health: [BodyMassReading], own: [BodyMassReading], bodyFat: Double?, now: Date) -> BodyWeightSummary {
        let data = BodyWeightData(readings: BodyWeightLog.merged(health, own: own), period: .threeMonths, now: now, strengthChange: nil)
        return BodyWeightSummary(latest: data.latest?.kilograms, change: data.change,
                                 changeLine: data.change == nil ? nil : data.sentence, bodyFat: bodyFat, curve: data.curveValues,
                                 readings: data.inPeriod.count >= 2 ? data.inPeriod : data.readings, hasOwn: !own.isEmpty)
        // Con menos de dos lecturas en 3 meses, la curva usa todo el año en lugar de quedar vacía.
    }

    /// "18.4 % grasa · −1.2 kg en 3 meses", "−1.2 kg en 3 meses · Apple Salud", "Apple Salud" o "Conecta Apple Salud".
    var detail: String {
        guard latest != nil || bodyFat != nil else { return String(localized: "Conecta Apple Salud") }
        if let bodyFat {
            let fat = BodyMetric.bodyFat.text(bodyFat)
            let shown = String(localized: "\(fat) grasa", comment: "La fila Cuerpo: 18.4 % grasa")
            return [shown, changeLine].compactMap(\.self).joined(separator: " · ")
        }
        if hasOwn {
            return changeLine ?? String(localized: "Anotado en Curlift")
        }
        return [changeLine, String(localized: "Apple Salud")].compactMap(\.self).joined(separator: " · ")
    }
}

/// Cuándo fue algo, corto (la ficha Cuerpo).
enum HistoryRow {
    /// "hoy", "ayer", "hace 4 días", "12 oct".
    static func when(_ date: Date, now: Date) -> String {
        let calendar = WeekPlan.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        if days <= 0 { return String(localized: "hoy", comment: "Récord de hoy") }
        if days == 1 { return String(localized: "ayer", comment: "Récord de ayer") }
        if days < 7 { return String(localized: "hace \(days) días", comment: "Récord de hace unos días") }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}
