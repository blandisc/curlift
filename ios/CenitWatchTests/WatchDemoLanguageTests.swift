import Testing
import Foundation
@testable import CenitWatch

/// Las capturas en inglés decían «Possible Record» junto a «Press inclinado». Los nombres de la demo del reloj siguen el
/// idioma de la interfaz; ninguno se escribe en un solo idioma.
@MainActor
@Suite("Reloj: la demo habla el idioma de la interfaz")
struct WatchDemoLanguageTests {
    @Test("Cada nombre de la demo tiene su inglés, distinto del español")
    func everyNameHasEnglish() {
        for (key, pair) in WatchDemo.demoNames {
            #expect(!pair.en.isEmpty && pair.en != pair.es, "«\(key)» sin inglés propio")
            #expect(WatchDemo.localized(key, english: true) == pair.en)
            #expect(WatchDemo.localized(key, english: false) == pair.es)
        }
    }

    @Test("En inglés, la rutina de la demo no trae nombres en español")
    func englishRoutineHasNoSpanish() {
        let spanish = Set(WatchDemo.demoNames.values.map(\.es))
        let english = WatchDemo.demoNames.keys.map { WatchDemo.localized($0, english: true) }
        #expect(english.allSatisfy { !spanish.contains($0) })
    }

    @Test("WatchDemo.swift no escribe nombres de ejercicio o rutina a mano: todos pasan por `localized`")
    func noHardcodedNames() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("CenitWatch/WatchDemo.swift")
        let source = try String(contentsOf: file, encoding: .utf8)
        let pattern = #"(name|routineName|nextName|exercise)\s*[:=]\s*""#
        let regex = try NSRegularExpression(pattern: pattern)
        let hits = regex.matches(in: source, range: NSRange(source.startIndex..., in: source))
            .map { (source as NSString).substring(with: $0.range) }
        #expect(hits.isEmpty, "Nombres a mano en la demo: \(hits)")
    }
}
