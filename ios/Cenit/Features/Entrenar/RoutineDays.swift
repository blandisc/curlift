import Foundation
import SwiftData
import CenitDesign

/// Los días de una rutina mientras se eligen en la hoja "Días de <rutina>": quién tiene cada día, qué pasa al tomar uno
/// ajeno y la nota cuando otra rutina se queda sin días. Es un valor: nada toca SwiftData. La hoja devuelve los días con
/// "Listo" y el editor los guarda (y se los quita a las otras rutinas) con su propio "Listo".
struct RoutineDays: Equatable {
    /// Otra rutina, como está guardada.
    struct Other: Equatable, Identifiable {
        var key: String
        var name: String
        var type: TrainingType
        /// Sus días guardados (1 = lunes … 7 = domingo).
        var weekdays: Set<Int>

        var id: String { key }
    }

    /// De quién es un día.
    enum Owner: Equatable {
        /// De esta rutina. Si era de otra, cuál (pasa a esta al guardar).
        case this(movedFrom: Other?)
        case other(Other)
        case free
    }

    /// Las otras rutinas, en el orden en que se crearon.
    let others: [Other]
    /// Los días elegidos para esta rutina.
    var selected: Set<Int>

    init(others: [Other], selected: Set<Int>) {
        self.others = others
        self.selected = selected.filter { (1...7).contains($0) }
    }

    /// Las otras rutinas guardadas (todas menos `routineKey`).
    @MainActor
    init(routineKey: String?, selected: Set<Int>, context: ModelContext) {
        let routines = (try? context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        self.init(others: routines.filter { $0.key != routineKey }.map {
            Other(key: $0.key, name: $0.localizedName, type: $0.trainingType, weekdays: $0.weekdays)
        }, selected: selected)
    }

    /// Los siete días, de lunes a domingo.
    static let week = Array(1...7)

    func owner(of weekday: Int) -> Owner {
        let previous = others.first { $0.weekdays.contains(weekday) }
        if selected.contains(weekday) { return .this(movedFrom: previous) }
        return previous.map(Owner.other) ?? .free
    }

    mutating func toggle(_ weekday: Int) {
        guard (1...7).contains(weekday) else { return }
        if selected.contains(weekday) { selected.remove(weekday) } else { selected.insert(weekday) }
    }

    /// Las otras rutinas que tenían días y, con lo elegido, se quedan sin ninguno.
    var emptied: [Other] {
        others.filter { !$0.weekdays.isEmpty && $0.weekdays.isSubset(of: selected) }
    }

    // MARK: Textos

    /// "Pierna se queda sin días. Sigue en Tus rutinas y la puedes hacer cuando quieras." Con varias, en plural.
    func note(bundle: Bundle = .main, locale: Locale = .autoupdatingCurrent) -> String? {
        let names = emptied.map(\.name)
        guard !names.isEmpty else { return nil }
        let list = names.formatted(.list(type: .and).locale(locale))
        if names.count == 1 {
            return String(localized: "\(list) se queda sin días. Sigue en Tus rutinas y la puedes hacer cuando quieras.",
                          bundle: bundle, locale: locale, comment: "Una rutina perdió todos sus días")
        }
        return String(localized: "\(list) se quedan sin días. Siguen en Tus rutinas y las puedes hacer cuando quieras.",
                      bundle: bundle, locale: locale, comment: "Varias rutinas perdieron todos sus días")
    }

    /// Lo que dice la fila bajo el día: "Pierna", "Esta rutina", "Libre" o "Era de Pierna · pasa a esta".
    static func ownerText(_ owner: Owner, bundle: Bundle = .main, locale: Locale = .autoupdatingCurrent) -> String {
        switch owner {
        case .this(nil): String(localized: "Esta rutina", bundle: bundle, locale: locale)
        case .this(let other?): String(localized: "Era de \(other.name) · pasa a esta", bundle: bundle, locale: locale)
        case .other(let other): other.name
        case .free: String(localized: "Libre", bundle: bundle, locale: locale)
        }
    }

    /// Para VoiceOver: "de Pierna", "de esta rutina", "libre" o "era de Pierna, pasa a esta".
    static func ownerAccessibility(_ owner: Owner, bundle: Bundle = .main, locale: Locale = .autoupdatingCurrent) -> String {
        switch owner {
        case .this(nil): String(localized: "de esta rutina", bundle: bundle, locale: locale)
        case .this(let other?): String(localized: "era de \(other.name), pasa a esta", bundle: bundle, locale: locale)
        case .other(let other): String(localized: "Día de %@", defaultValue: "de \(other.name)", bundle: bundle, locale: locale,
                                       comment: "Para VoiceOver: de quién es un día (\"Lunes, de Pierna\")")
        case .free: String(localized: "libre", bundle: bundle, locale: locale, comment: "Un día sin rutina")
        }
    }

    /// "Lunes": el nombre del día con los símbolos del calendario (1 = lunes … 7 = domingo).
    static func dayName(_ weekday: Int, locale: Locale = .autoupdatingCurrent) -> String {
        sentenceCase(symbols(locale)[weekday % 7], locale: locale)
    }

    /// El valor de la fila "Días": "Jueves", "Lunes y jueves", "L, X y V" o "Sin días". En inglés: "Thursday",
    /// "Monday and Thursday", "Mon, Wed, Fri". En español, con tres o más van las iniciales de la semana de Hoy (el
    /// calendario repite la "M" de martes y miércoles).
    static func value(_ weekdays: Set<Int>, bundle: Bundle = .main, locale: Locale = .autoupdatingCurrent) -> String {
        let days = weekdays.filter { (1...7).contains($0) }.sorted()
        guard !days.isEmpty else { return String(localized: "Sin días", bundle: bundle, locale: locale) }
        // En inglés las iniciales se repiten (Tuesday y Thursday son "T"): con tres o más va el nombre corto.
        if days.count >= 3, locale.language.languageCode?.identifier == "en" {
            var calendar = WeekPlan.calendar
            calendar.locale = locale
            let short = calendar.shortStandaloneWeekdaySymbols
            return days.map { short[$0 % 7] }.joined(separator: ", ")
        }
        let parts = days.count < 3
            ? days.map { symbols(locale)[$0 % 7] }
            : days.map { WeekPlan.initial($0, bundle: bundle) }
        return sentenceCase(parts.formatted(.list(type: .and).locale(locale)), locale: locale)
    }

    /// Los días para VoiceOver, siempre con su nombre: "lunes, miércoles y viernes" ("Monday, Wednesday, and Friday"). Las
    /// iniciales de `value` se oían como letras sueltas.
    static func spoken(_ weekdays: Set<Int>, bundle: Bundle = .main, locale: Locale = .autoupdatingCurrent) -> String {
        let days = weekdays.filter { (1...7).contains($0) }.sorted()
        guard !days.isEmpty else { return String(localized: "Sin días", bundle: bundle, locale: locale) }
        return days.map { symbols(locale)[$0 % 7] }.formatted(.list(type: .and).locale(locale))
    }

    /// Los nombres de los días en el calendario de la app (el índice 0 es el domingo).
    private static func symbols(_ locale: Locale) -> [String] {
        var calendar = WeekPlan.calendar
        calendar.locale = locale
        return calendar.standaloneWeekdaySymbols
    }

    /// La primera letra en mayúscula ("lunes y jueves" → "Lunes y jueves"); lo demás queda igual.
    private static func sentenceCase(_ text: String, locale: Locale) -> String {
        guard let first = text.first else { return text }
        return String(first).uppercased(with: locale) + text.dropFirst()
    }
}
