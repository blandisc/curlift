import Testing
import Foundation
import SwiftData
@testable import Cenit

/// "Cómo se hace" y "Errores comunes" para todo el catálogo, en español y en inglés.
@MainActor
@Suite("Biblioteca: Cómo se hace")
struct LibraryGuideTests {
    /// La tabla en inglés de la app (sale de `Localizable.xcstrings`).
    private var english: Bundle? {
        Bundle(for: AppModel.self).path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:))
    }

    @Test("Todo ejercicio del catálogo tiene detalle, 3 o 4 pasos y errores comunes, en los dos idiomas")
    func everyExerciseHasAGuide() throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        let exercises = try context.fetch(FetchDescriptor<Exercise>()).filter { !$0.isCustom }
        // 33 de `Seed.Catalog` y los extras: el diseño, la biblioteca ampliada y los importantes.
        #expect(exercises.count == 33 + LibraryCatalog.extras.count)
        let english = try #require(english, "Falta la tabla en inglés")
        let missing = "\u{0}"
        #expect(english.localizedString(forKey: "clave que no existe", value: missing, table: nil) == missing)
        for exercise in exercises {
            let guide = try #require(LibraryCatalog.guide(exercise.key), "Sin guía: \(exercise.key)")
            #expect((3...4).contains(guide.steps.count), "\(exercise.key): \(guide.steps.count) pasos")
            let mistakes = try #require(guide.mistakes, "Sin errores comunes: \(exercise.key)")
            let sentences = String(localized: mistakes).split(separator: ".").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            #expect((2...3).contains(sentences.count), "\(exercise.key): \(sentences.count) errores")
            for text in [guide.detail, mistakes] + guide.steps + (guide.focus.map { [$0] } ?? []) {
                let key = text.key
                #expect(!key.isEmpty)
                #expect(english.localizedString(forKey: key, value: missing, table: nil) != missing, "Sin inglés: \(key)")
            }
        }
    }
}
