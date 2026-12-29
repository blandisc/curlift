import SwiftUI
import SwiftData
import CenitCore
import CenitDesign

/// Cómo se lee cada medida de Cuerpo.
extension BodyMetric {
    /// El segmento: "Peso", "Grasa", "Magra", "IMC".
    var title: Text {
        switch self {
        case .bodyMass: Text("Peso")
        case .bodyFat: Text("Grasa")
        case .leanMass: Text("Magra", comment: "Cuerpo: segmento de masa magra")
        case .bmi: Text("IMC")
        }
    }

    /// El nombre completo: "Peso corporal", "Grasa corporal", "Masa magra", "Índice de masa corporal".
    var name: String {
        switch self {
        case .bodyMass: String(localized: "Peso corporal")
        case .bodyFat: String(localized: "Grasa corporal")
        case .leanMass: String(localized: "Masa magra")
        case .bmi: String(localized: "Índice de masa corporal")
        }
    }

    /// "78.4 kg", "18.4 %", "24.7"; con `sign`, "−1.2 kg", "−1.4 %".
    func text(_ value: Double, sign: Bool = false) -> String {
        switch self {
        case .bodyMass, .leanMass: MassText.string(value, sign: sign)
        // Los negativos con el signo menos de verdad, como los kilos (`MassText`).
        case .bodyFat:
            CenitFormat.minus((value / 100).formatted(.percent.precision(.fractionLength(0...1)).sign(strategy: sign ? .always() : .automatic)))
        case .bmi: CenitFormat.minus(value.formatted(.number.precision(.fractionLength(1)).sign(strategy: sign ? .always() : .automatic)))
        }
    }

    /// Solo el número grande ("78.4", "18.4", "24.7").
    func number(_ value: Double) -> String {
        switch self {
        case .bodyMass, .leanMass: MassText.number(value)
        case .bodyFat, .bmi: value.formatted(.number.precision(.fractionLength(0...1)))
        }
    }

    /// Lo que va junto al número grande: "kg", "%" o nada.
    var symbol: String? {
        switch self {
        case .bodyMass, .leanMass: MassText.symbol()
        case .bodyFat: "%"
        case .bmi: nil
        }
    }
}

/// Lo que muestra Cuerpo, calculado de las lecturas de Apple Salud de una medida: el último valor, cuánto cambió en el
/// periodo (y, si hay datos, junto a tu fuerza), la curva y las últimas lecturas.
struct BodyWeightData {
    /// Lecturas que se listan abajo.
    static let recentCount = 3

    let now: Date
    let period: ProgressPeriod
    let start: Date
    /// Todas las lecturas, de la más vieja a la más nueva.
    let readings: [BodyMassReading]
    /// Las del periodo.
    let inPeriod: [BodyMassReading]
    /// Cuánto cambió tu fuerza en el mismo periodo (0.12 es +12 %). Nil sin datos.
    let strengthChange: Double?
    /// Qué se mide (el valor de cada lectura va en `kilograms`: kilos, porcentaje o el índice).
    let metric: BodyMetric

    init(readings: [BodyMassReading], period: ProgressPeriod, now: Date, strengthChange: Double?,
         metric: BodyMetric = .bodyMass, calendar: Calendar = WeekPlan.calendar) {
        let sorted = readings.filter { $0.date <= now }.sorted { $0.date < $1.date }
        self.metric = metric
        self.now = now
        self.period = period
        self.readings = sorted
        self.strengthChange = strengthChange
        start = period.start(endingAt: now, firstDate: sorted.first?.date, calendar: calendar)
        let start = start
        inPeriod = sorted.filter { $0.date >= start }
    }

    var isEmpty: Bool { readings.isEmpty }
    var latest: BodyMassReading? { readings.last }

    /// Del primero al último del periodo (kilos). Nil con menos de dos lecturas.
    var change: Double? {
        guard inPeriod.count >= 2, let first = inPeriod.first, let last = inPeriod.last else { return nil }
        return last.kilograms - first.kilograms
    }

    /// "en 3 meses", "en un año", "desde marzo de 2024".
    var periodSpan: String {
        switch period {
        case .month: String(localized: "en un mes", comment: "Tu fuerza +12 % en un mes")
        case .threeMonths: String(localized: "en 3 meses", comment: "Tu fuerza +12 % en 3 meses")
        case .year: String(localized: "en un año", comment: "Tu fuerza +12 % en un año")
        case .all:
            String(localized: "desde \(start.formatted(.dateTime.month(.wide).year()))", comment: "Tu fuerza +40 % desde marzo de 2024")
        }
    }

    /// La frase útil, corta y sin punto: "−1.2 kg en 3 meses, mientras tu fuerza subió 12 %".
    var sentence: String {
        guard let change else {
            return inPeriod.isEmpty ? String(localized: "Sin lecturas en este periodo") : String(localized: "Una sola lectura en este periodo")
        }
        let amount = metric.text(change, sign: true)
        let same = abs(change) < Self.sameWeight
        guard let strength = strengthChange else {
            return same ? String(localized: "Sin cambios \(periodSpan)", comment: "Peso corporal: igual en el periodo")
                : String(localized: "\(amount) \(periodSpan)", comment: "Peso corporal: −1.2 kg en 3 meses")
        }
        let percent = abs(strength).formatted(.percent.precision(.fractionLength(0)))
        if same {
            if strength > Self.sameStrength { return String(localized: "Sin cambios \(periodSpan), mientras tu fuerza subió \(percent)") }
            if strength < -Self.sameStrength { return String(localized: "Sin cambios \(periodSpan), mientras tu fuerza bajó \(percent)") }
            return String(localized: "Sin cambios \(periodSpan), igual que tu fuerza")
        }
        if strength > Self.sameStrength { return String(localized: "\(amount) \(periodSpan), mientras tu fuerza subió \(percent)") }
        if strength < -Self.sameStrength { return String(localized: "\(amount) \(periodSpan), mientras tu fuerza bajó \(percent)") }
        return String(localized: "\(amount) \(periodSpan), y tu fuerza se mantuvo")
    }

    /// Menos de 0.1 kg es "sin cambios"; menos de medio punto de fuerza, "se mantuvo".
    static let sameWeight = 0.1
    static let sameStrength = 0.005

    /// Los valores de la curva.
    var curveValues: [Double] { inPeriod.map(\.kilograms) }

    /// Las fechas bajo la curva: los meses ("ago", "sep", "oct") y "hoy" al final; en un mes, el primer día y "hoy".
    func curveLabels(calendar: Calendar = WeekPlan.calendar) -> [String] {
        guard let first = inPeriod.first?.date else { return [] }
        // "hoy" en minúscula al final del eje, como los meses ("ago sep oct hoy") y las fichas.
        let today = String(localized: "hoy")
        if period == .month { return [first.formatted(.dateTime.day().month(.abbreviated)), today] }
        // El mes de hoy lleva etiqueta si ya va en su segunda semana; si no, "Hoy" le gana.
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
        let thisMonth = now.timeIntervalSince(monthStart) >= 7 * 86_400 ? now : monthStart
        var months: [Date] = [first]
        var cursor = calendar.date(from: calendar.dateComponents([.year, .month], from: first)) ?? first
        while let next = calendar.date(byAdding: .month, value: 1, to: cursor), next < thisMonth {
            months.append(next)
            cursor = next
        }
        var labels: [String]
        if months.count > 18 {
            var years: [Int] = []
            for date in months where !years.contains(calendar.component(.year, from: date)) {
                years.append(calendar.component(.year, from: date))
            }
            labels = years.map { String($0) }
        } else if months.count > 4 {
            labels = months.enumerated().filter { $0.offset % 3 == 0 }.map { Self.month($0.element) }
        } else {
            labels = months.map(Self.month)
        }
        return Array(labels.prefix(4)) + [today]
    }

    /// "ago", "sep" (sin el punto de la abreviatura, como el diseño).
    static func month(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated)).replacingOccurrences(of: ".", with: "")
    }

    /// VoiceOver de la curva: "Peso corporal en 3 meses: de 79.6 kg a 78.4 kg".
    var curveAccessibility: String {
        guard let first = inPeriod.first, let last = inPeriod.last else {
            return String(localized: "\(metric.name): sin lecturas", comment: "VoiceOver de Cuerpo sin lecturas: Peso corporal: sin lecturas")
        }
        return String(localized: "\(metric.name) \(periodSpan): de \(metric.text(first.kilograms)) a \(metric.text(last.kilograms))",
                      comment: "VoiceOver de la curva de Cuerpo: Peso corporal en 3 meses: de 79.6 kg a 78.4 kg")
    }

    /// Las últimas lecturas, de la más nueva a la más vieja.
    var recent: [BodyMassReading] { Array(readings.suffix(Self.recentCount).reversed()) }

    /// "Hoy", "Ayer", "Lunes 19".
    func dayLabel(_ date: Date, calendar: Calendar = WeekPlan.calendar) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return String(localized: "Hoy") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return String(localized: "Ayer")
        }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        let style: Date.FormatStyle = days < 28 ? .dateTime.weekday(.wide).day() : .dateTime.day().month(.wide)
        return date.formatted(style).replacingOccurrences(of: ",", with: "").sentenceCased
    }
}
