import Foundation

/// El peso de una serie de un ejercicio con tu peso, igual en el iPhone, el reloj y la isla.
///
/// Con tu peso el peso guardado lleva signo: negativo es la ayuda de la máquina (−25), 0 es solo tu peso y positivo es
/// lastre (+10). Sin tu peso, el peso de siempre. Todo lugar que muestra el peso de una serie pasa por aquí.
public enum BodyLoadFormat {
    /// «ayuda 25 kg», «+10 kg», «34 kg»; `nil` con solo tu peso (o 0 sin tu peso): ahí van solo las reps.
    public static func mass(_ kilograms: Double, unit: UnitMass = .kilograms, bodyweight: Bool,
                            locale: Locale = .autoupdatingCurrent) -> String? {
        if kilograms < 0 { return assist(CenitFormat.mass(-kilograms, unit: unit, locale: locale)) }
        if kilograms == 0 { return nil }
        return CenitFormat.mass(kilograms, unit: unit, sign: bodyweight, locale: locale)
    }

    /// Como `mass`, pero con solo tu peso dice «tu peso» en vez de nada.
    public static func label(_ kilograms: Double, unit: UnitMass = .kilograms, bodyweight: Bool,
                             locale: Locale = .autoupdatingCurrent) -> String {
        mass(kilograms, unit: unit, bodyweight: bodyweight, locale: locale)
            ?? (bodyweight ? ownWeight : CenitFormat.mass(0, unit: unit, locale: locale))
    }

    /// «ayuda 25 kg».
    public static func assist(_ mass: String) -> String {
        String(localized: "ayuda \(mass)", table: WatchText.table, bundle: WatchText.bundle,
               comment: "Peso de una serie con ayuda de la máquina (fondos o dominadas asistidas): ayuda 25 kg")
    }

    /// «tu peso».
    public static var ownWeight: String {
        String(localized: "tu peso", table: WatchText.table, bundle: WatchText.bundle,
               comment: "Peso de una serie solo con tu peso, sin lastre ni ayuda")
    }
}
