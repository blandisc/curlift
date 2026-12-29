import Foundation
import CenitCore

/// Números de los textos, en la unidad y el idioma del contexto. Lo mismo para la plantilla, los datos que ve el modelo
/// y la revisión (`InsightGuard`), así un número bien dicho se reconoce.
enum InsightFormat {
    /// "2 kg", "97.5 kg", "5 lb"; con `sign`, "+10 kg".
    static func mass(_ kilograms: Double, _ context: InsightContext, sign: Bool = false) -> String {
        let unit: UnitMass = context.unit == .pounds ? .pounds : .kilograms
        let value = context.unit.value(kilograms)
        let number: FloatingPointFormatStyle<Double> = .number.precision(.fractionLength(0...1)).grouping(.never)
        return Measurement(value: value, unit: unit).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: sign ? number.sign(strategy: .always()) : number)
                .locale(context.locale))
    }

    /// Solo el número: "34", "97.5".
    static func number(_ kilograms: Double, _ context: InsightContext) -> String {
        context.unit.value(kilograms).formatted(.number.precision(.fractionLength(0...1)).grouping(.never).locale(context.locale))
    }

    /// "32 × 10", con lastre "+10 × 8" y, con ayuda de la máquina, "−25 × 8": el número con su signo, que el modelo y la
    /// revisión (`InsightGuard`) reconocen igual.
    static func performance(_ p: SetPerformance, _ context: InsightContext, bodyweight: Bool = false) -> String {
        let weight = number(p.weight, context).replacingOccurrences(of: "-", with: "\u{2212}")
        return "\(bodyweight && p.weight > 0 ? "+" : "")\(weight) × \(p.reps)"
    }

    /// "10 %" o "10%".
    static func percent(_ fraction: Double, _ context: InsightContext) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)).locale(context.locale))
    }

    static func integer(_ value: Double, _ context: InsightContext) -> String {
        value.formatted(.number.precision(.fractionLength(0)).locale(context.locale))
    }

    /// "8.4 t" o, en libras, "18520 lb".
    static func volume(_ kilograms: Double, _ context: InsightContext) -> String {
        if context.unit == .pounds { return mass(kilograms.rounded(), context) }
        return Measurement(value: kilograms / 1000, unit: UnitMass.metricTons).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)))
                .locale(context.locale))
    }

    /// Primera letra en mayúscula (el nombre del ejercicio abre la frase).
    static func capitalized(_ text: String, _ context: InsightContext) -> String {
        text.prefix(1).uppercased(with: context.locale) + text.dropFirst()
    }

    /// El nombre dentro de la frase ("del press banca").
    static func lowercased(_ text: String, _ context: InsightContext) -> String {
        text.lowercased(with: context.locale)
    }
}
