import SwiftUI
import CenitCore
import CenitDesign

// La ficha Series de Inicio. Diez lugares por músculo, uno por serie del mínimo: lleno es una serie hecha, contorno la que
// traen tus rutinas de aquí al domingo y punto la que falta y nadie trae. Con diez hechas, los diez se cierran en una barra.

// MARK: - Lo que dice

extension HoySeries.Row {
    enum Place: Equatable { case done, ahead, missing }

    /// Las hechas que se dicen: enteras y hacia abajo («9½» dice 9).
    var whole: Int { Int(done) }

    /// El número de un músculo, el mismo en la ficha y en su hoja.
    var count: String { whole.formatted() }

    /// Diez hechas de verdad; las que faltan por hacer no cierran.
    func isClosed(_ goal: Int) -> Bool { whole >= goal }

    /// Un lugar por serie del mínimo.
    func places(_ goal: Int) -> [Place] {
        let full = min(goal, whole), planned = min(goal, Int(total))
        return (0..<goal).map { $0 < full ? .done : $0 < planned ? .ahead : .missing }
    }
}

extension HoySeries {
    /// La semana ligera se dice arriba, en ámbar.
    var isLight: Bool { rows.contains(where: \.rests) }

    /// Lo primero que se lee: el dato, sin juzgar cómo vas. Lo que falta se ve en cada renglón.
    var headline: String {
        guard ahead > 0 else { return done == 1 ? String(localized: "1 serie") : String(localized: "\(done) series") }
        return String(localized: "\(done) de \(done + ahead) series")
    }

    /// Nada hecho y nada en el plan.
    var isEmpty: Bool { done + ahead == 0 }

    /// La ficha en una frase, para VoiceOver.
    var spoken: String {
        let title = isLight ? String(localized: "Series, semana ligera") : String(localized: "Series esta semana")
        let text = isEmpty ? String(localized: "Lo que entrenes esta semana aparece aquí.") : headline + "."
        return "\(title). \(text) \(rows.map { "\($0.region.localizedName) \($0.whole)" }.joined(separator: ", "))."
    }

    /// Un lugar antes de la entrada: lo hecho espera en contorno; lo que falta ya dice que falta.
    static func waiting(_ place: Row.Place, filled: Bool) -> Row.Place { !filled && place == .done ? .ahead : place }

    /// Lo que se ve en la ficha: si no cambió desde la última vez, la entrada no se repite.
    func signature(week: String) -> String {
        ([week] + rows.map { "\($0.region.rawValue)\($0.whole)-\(Int($0.total))" }).joined(separator: " ")
    }
}
