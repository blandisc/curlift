import Foundation

/// La estatura se guarda en centímetros. Quien usa libras la ve y la cambia en pies y pulgadas: el paso es una pulgada.
/// Mostrarla no la reescribe; solo al cambiarla se guarda el equivalente exacto en centímetros.
public enum HeightUnit {
    public static let centimetersPerInch = 2.54

    /// El número que mueve el − y +: pulgadas (con libras) o centímetros.
    public static func shown(_ centimeters: Double, imperial: Bool) -> Int {
        Int((imperial ? centimeters / centimetersPerInch : centimeters).rounded())
    }

    /// Lo que se guarda al elegir ese número.
    public static func centimeters(_ shown: Int, imperial: Bool) -> Double {
        imperial ? Double(shown) * centimetersPerInch : Double(shown)
    }

    /// El mismo tramo en las dos (100 a 230 cm).
    public static func range(imperial: Bool) -> ClosedRange<Int> { imperial ? 39...91 : 100...230 }

    public static func feetAndInches(_ inches: Int) -> (feet: Int, inches: Int) { (inches / 12, inches % 12) }

    /// "5 ft 7 in" o "170 cm".
    public static func label(_ shown: Int, imperial: Bool, locale: Locale = .autoupdatingCurrent) -> String {
        func text(_ value: Int, _ unit: UnitLength) -> String {
            Measurement(value: Double(value), unit: unit)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided).locale(locale))
        }
        guard imperial else { return text(shown, .centimeters) }
        let parts = feetAndInches(shown)
        return "\(text(parts.feet, .feet)) \(text(parts.inches, .inches))"
    }
}
