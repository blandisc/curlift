#if canImport(UIKit)
import Testing
import SwiftUI
import UIKit
import SnapshotTesting
@testable import CenitDesign

/// Los componentes con peso en libras: los pesos llegan en kilos (lo guardado) y la unidad sale del entorno
/// (`\.weightUnit`), como la pone la app desde Ajustes. Nada dice "kg" y no hay números raros (61.2 lb).
@MainActor
@Suite(.serialized)
struct PoundsSnapshotTests {
    private static let lb = CenitFormat.kilogramsPerPound

    /// 135 lb, 140 lb… guardadas en kilos.
    private static func pounds(_ value: Double) -> Double { value * lb }

    @Test(arguments: Appearance.allCases)
    func weightPieces(_ a: Appearance) {
        snapshot(VStack(alignment: .leading, spacing: CenitSpacing.l) {
            SetNumber(weight: Self.pounds(135), reps: 5, underlineWeight: true)
            SetNumber(weightText: "+25", repsText: "6", underline: .reps, accessibilityLabel: Text(verbatim: "+25 lb × 6"))
            WeightRuler(values: stride(from: 105.0, through: 165, by: 5).map(Self.pounds), selected: Self.pounds(135), style: .session)
            StrengthRuler(maxWeight: Self.pounds(75), oneRepMax: Self.pounds(92))
            EvolutionBars(values: [65, 70, 70, 75].map(Self.pounds), accessibilityLabel: Text(verbatim: "65 a 75 lb"))
                .trainingType(.empuje)
        }
        .trainingType(.empuje)
        .environment(\.weightUnit, .pounds), a)
    }

    @Test func formats() {
        let es = Locale(identifier: "es_MX")
        #expect(CenitFormat.mass(Self.pounds(135), unit: .pounds, locale: es) == "135 lb")
        #expect(CenitFormat.weight(Self.pounds(137.5), unit: .pounds, locale: es) == "137.5")
        // Guardado y limpiado a centésimas de kilo (61.23 kg) todavía se lee 135, no 134.9.
        #expect(CenitFormat.weight(61.23, unit: .pounds, locale: es) == "135")
        #expect(CenitFormat.mass(Self.pounds(10), unit: .pounds, sign: true, locale: es) == "+10 lb")
        #expect(CenitFormat.mass(34, unit: .kilograms, locale: es) == "34 kg")
        #expect(abs(CenitFormat.kilograms(135, from: .pounds) - 61.23496995) < 1e-9)
        #expect(abs(CenitFormat.massValue(61.23496995, unit: .pounds) - 135) < 1e-9)
    }
}
#endif
