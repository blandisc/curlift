import Testing
import Foundation
import SwiftData
import CenitDesign
@testable import Cenit

/// La fila "Días" y la hoja "Días de <rutina>".
@MainActor
@Suite("Días de la rutina")
struct RoutineDaysTests {
    private let es = Locale(identifier: "es_MX")
    private let en = Locale(identifier: "en_US")
    /// El catálogo en inglés de la app (las pruebas corren en español).
    private var english: Bundle? { Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)) }

    private func stored(_ key: String, _ context: ModelContext) throws -> Routine {
        try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
    }

    @Test("El valor de la fila: Jueves, Lunes y jueves, L, X y V, Sin días")
    func valueInSpanish() {
        #expect(RoutineDays.value([4], locale: es) == "Jueves")
        #expect(RoutineDays.value([4, 1], locale: es) == "Lunes y jueves")
        #expect(RoutineDays.value([5, 1, 3], locale: es) == "L, X y V")
        #expect(RoutineDays.value([1, 2, 3, 7], locale: es) == "L, M, X y D")
        #expect(RoutineDays.value([], locale: es) == "Sin días")
        #expect(RoutineDays.dayName(3, locale: es) == "Miércoles")
        #expect(RoutineDays.dayName(7, locale: es) == "Domingo")
    }

    @Test("El valor en inglés: Thursday, Monday and Thursday, Mon, Wed, Fri, No days")
    func valueInEnglish() throws {
        let bundle = try #require(english)
        #expect(RoutineDays.value([4], bundle: bundle, locale: en) == "Thursday")
        #expect(RoutineDays.value([1, 4], bundle: bundle, locale: en) == "Monday and Thursday")
        #expect(RoutineDays.value([1, 3, 5], bundle: bundle, locale: en) == "Mon, Wed, Fri")
        #expect(RoutineDays.value([], bundle: bundle, locale: en) == "No days")
        #expect(RoutineDays.dayName(1, locale: en) == "Monday")
    }

    @Test("En inglés, tres o más días no se confunden: Tue, Thu, Sat")
    func shortNamesInEnglish() throws {
        let bundle = try #require(english)
        #expect(RoutineDays.value([2, 4, 6], bundle: bundle, locale: en) == "Tue, Thu, Sat")
        #expect(RoutineDays.value([7, 2, 4, 6], bundle: bundle, locale: en) == "Tue, Thu, Sat, Sun")
        #expect(RoutineDays.value([2, 4, 6], locale: es) == "M, J y S")
    }

    @Test("VoiceOver dice los días por su nombre, nunca sus iniciales sueltas")
    func spokenDays() throws {
        #expect(RoutineDays.spoken([5, 1, 3], locale: es) == "lunes, miércoles y viernes")
        #expect(RoutineDays.spoken([4], locale: es) == "jueves")
        #expect(RoutineDays.spoken([], locale: es) == inRunLanguage("Sin días", en: "No days"))
        #expect(RoutineDays.spoken([1, 3, 5], bundle: try #require(english), locale: en) == "Monday, Wednesday, and Friday")
    }

    @Test("Un día o un mes a media frase: minúscula en español, mayúscula en inglés")
    func datesInSentence() {
        #expect("Jueves".dateInSentence(english: false) == "jueves")
        #expect("Hoy".dateInSentence(english: false) == "hoy")
        #expect("Thursday".dateInSentence(english: true) == "Thursday")
        #expect("July".dateInSentence(english: true) == "July")
        #expect("Oct 15".dateInSentence(english: true) == "Oct 15")
        #expect("Yesterday".dateInSentence(english: true) == "yesterday")
    }

    @Test("Quién tiene cada día, como el canvas: Pierna, Tirón A, Full body, esta, libre, Tirón A, libre")
    func owners() throws {
        let context = try makeContext()
        let days = RoutineDays(routineKey: Seed.pushKey, selected: [4], context: context)
        #expect(RoutineDays.week.map { RoutineDays.ownerText(days.owner(of: $0)) }
                == ["Pierna", "Tirón A", "Full body", "Esta rutina", "Libre", "Tirón A", "Libre"])
        #expect(days.note() == nil)
    }

    @Test("Tomar el lunes de Pierna: pasa a esta y la nota avisa; al guardar, Pierna se queda sin días")
    func takingAnotherDayMovesIt() throws {
        let context = try makeContext()
        let push = try stored(Seed.pushKey, context)
        var days = RoutineDays(routineKey: Seed.pushKey, selected: push.weekdays, context: context)
        days.toggle(1)
        #expect(days.selected == [1, 4])
        #expect(RoutineDays.ownerText(days.owner(of: 1)) == "Era de Pierna · pasa a esta")
        #expect(RoutineDays.ownerAccessibility(days.owner(of: 1)) == "era de Pierna, pasa a esta")
        #expect(RoutineDays.ownerAccessibility(days.owner(of: 2)) == "de Tirón A")
        #expect(days.emptied.map(\.key) == [Seed.legsKey])
        #expect(days.note(locale: es) == "Pierna se queda sin días. Sigue en Tus rutinas y la puedes hacer cuando quieras.")
        // Soltarlo de nuevo: vuelve a ser de Pierna y la nota se va.
        days.toggle(1)
        #expect(RoutineDays.ownerText(days.owner(of: 1)) == "Pierna")
        #expect(days.note() == nil)
        days.toggle(1)

        // Nada cambia hasta "Listo" del editor.
        var draft = RoutineDraft(routine: push)
        draft.weekdays = days.selected
        #expect(try stored(Seed.legsKey, context).weekdays == [1])
        draft.save(into: push, context: context, now: canvasToday)
        #expect(try stored(Seed.pushKey, context).weekdays == [1, 4])
        #expect(try stored(Seed.legsKey, context).weekdays.isEmpty)
        #expect(RoutineDays.value(try stored(Seed.pushKey, context).weekdays, locale: es) == "Lunes y jueves")
    }

    @Test("Con varias rutinas sin días, la nota las junta en plural")
    func noteForSeveral() throws {
        let context = try makeContext()
        var days = RoutineDays(routineKey: Seed.pushKey, selected: [4], context: context)
        days.toggle(1)
        days.toggle(3)
        #expect(days.note(locale: es)
                == "Pierna y Full body se quedan sin días. Siguen en Tus rutinas y las puedes hacer cuando quieras.")
        // Tirón A conserva el sábado: no se queda sin días.
        days.toggle(2)
        #expect(days.emptied.map(\.key) == [Seed.legsKey, Seed.fullKey])
        let bundle = try #require(english)
        #expect(days.note(bundle: bundle, locale: en)
                == "Pierna and Full body have no days left. They stay in Your routines and you can do them whenever you like.")
    }

    @Test("Cancelar no cambia nada: ni esta rutina ni las otras")
    func cancelChangesNothing() throws {
        let context = try makeContext()
        let push = try stored(Seed.pushKey, context)
        let before = try context.fetch(FetchDescriptor<Routine>()).reduce(into: [String: Set<Int>]()) { $0[$1.key] = $1.weekdays }
        let original = RoutineDraft(routine: push)
        var draft = original
        var days = RoutineDays(routineKey: Seed.pushKey, selected: draft.weekdays, context: context)
        days.toggle(1)
        days.toggle(4)
        draft.weekdays = days.selected
        // El editor pregunta antes de descartar, y al descartar no guarda.
        #expect(draft != original)
        let after = try context.fetch(FetchDescriptor<Routine>()).reduce(into: [String: Set<Int>]()) { $0[$1.key] = $1.weekdays }
        #expect(after == before)
    }

    @Test("Ninguna clave de la hoja se queda sin inglés")
    func englishKeys() throws {
        let bundle = try #require(english)
        let other = RoutineDays.Other(key: "pierna", name: "Legs", type: .pierna, weekdays: [1])
        let texts = [
            RoutineDays.ownerText(.this(movedFrom: nil), bundle: bundle, locale: en),
            RoutineDays.ownerText(.this(movedFrom: other), bundle: bundle, locale: en),
            RoutineDays.ownerText(.free, bundle: bundle, locale: en),
            RoutineDays.ownerAccessibility(.this(movedFrom: nil), bundle: bundle, locale: en),
            RoutineDays.ownerAccessibility(.this(movedFrom: other), bundle: bundle, locale: en),
            RoutineDays.ownerAccessibility(.other(other), bundle: bundle, locale: en),
            RoutineDays.ownerAccessibility(.free, bundle: bundle, locale: en),
            RoutineDays(others: [other], selected: [1]).note(bundle: bundle, locale: en) ?? "",
        ]
        #expect(texts == ["This routine", "Was Legs · moves here", "Free", "on this routine", "was on Legs, moves here", "on Legs",
                          "free", "Legs has no days left. It stays in Your routines and you can do it whenever you like."])
        for key in ["Días", "Días de la rutina", "Cada día lleva una rutina", "elegido", "no elegido", "Elegir qué días toca"] {
            #expect(bundle.localizedString(forKey: key, value: "∅", table: nil) != "∅", "Sin inglés: \(key)")
        }
        #expect(String(localized: "Días de \("Push B")", bundle: bundle, locale: en) == "Days for Push B")
        #expect(RoutineDays.ownerAccessibility(.other(other), locale: es) == "de Legs")
    }
}
