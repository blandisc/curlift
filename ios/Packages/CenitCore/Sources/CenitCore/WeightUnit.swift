import Foundation

/// Kilos o libras (Ajustes → Unidades).
///
/// **Lo guardado siempre está en kilos.** SwiftData y todo CenitCore trabajan en kilos: la unidad solo cambia lo que se
/// muestra, lo que se escribe y a qué se redondea. Un peso escrito o redondeado en libras se guarda en kilos sin redondear
/// (135 lb → 61.23496995 kg) para que vuelva a salir igual (61.23496995 kg → 135 lb, nunca 134.9). Por eso, con libras,
/// nada redondea a centésimas de kilo: se redondea en libras (`clean`) y se pasa a kilos con la constante exacta.
public enum WeightUnit: String, Codable, CaseIterable, Hashable, Sendable {
    case kilograms, pounds

    /// Kilos que pesa una unidad: 1 o 0.45359237 (la libra internacional, exacta por definición).
    public var kilogramsPerUnit: Double { self == .pounds ? 0.45359237 : 1 }

    /// Un valor escrito en esta unidad, en kilos (sin redondear).
    public func kilograms(_ value: Double) -> Double { self == .pounds ? value * kilogramsPerUnit : value }

    /// Kilos en esta unidad.
    public func value(_ kilograms: Double) -> Double { self == .pounds ? kilograms / kilogramsPerUnit : kilograms }

    /// Quita el ruido de punto flotante en esta unidad (centésimas de kilo o de libra) y vuelve a kilos.
    /// En kilos es `(x * 100).rounded() / 100`, lo de siempre.
    public func clean(_ kilograms: Double) -> Double {
        let cleaned = (value(kilograms) * 100).rounded() / 100
        return self.kilograms(cleaned)
    }

    /// Lo que se muestra de un peso (en esta unidad) cuando los discos del gimnasio están en `plates`.
    ///
    /// - Misma unidad: centésimas (61.25 kg, 2.5 lb), como siempre.
    /// - Otra unidad (discos de kilos con la app en libras, o al revés): el peso redondeado a discos no cae en un número
    ///   limpio de esta unidad (60 kg = 132.27735… lb), así que se limpia a una décima: 132.3 lb, nunca 132.27735 lb.
    ///   Lo guardado no cambia: sigue en kilos sobre los discos del gimnasio.
    public func displayValue(_ kilograms: Double, plates: WeightUnit) -> Double {
        let shown = value(kilograms)
        let scale: Double = plates == self ? 100 : 10
        return (shown * scale).rounded() / scale
    }
}

