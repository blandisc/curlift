#if canImport(UIKit)
import Testing
import SwiftUI
@testable import CenitDesign

/// Las piezas de los Agregados v1: el relojito bajo el punto, el aviso con "Corregir" y la fila de la escalera del Training
/// Max, en claro y oscuro y con letra AX3.
@MainActor
@Suite(.serialized)
struct AgregadosSnapshotTests {
    @Test(arguments: Appearance.allCases)
    func agregadosPieces(_ a: Appearance) {
        snapshot(AgregadosPiecesPreview(), a)
    }

    @Test func agregadosPiecesAX3() {
        snapshot(AgregadosPiecesPreview(), .claro, size: .accessibility3, name: "claro-AX3")
    }

    @Test(arguments: Appearance.allCases)
    func stairGlyph(_ a: Appearance) {
        snapshot(HStack(spacing: CenitSpacing.m) {
            ForEach(TrainingType.allCases) { type in StairGlyph().trainingType(type) }
        }, a)
    }

    @Test func toastActionToken() {
        #expect(CenitColor.Hex.toastAction.light == HexColor(0xFFFFFF, opacity: 0.16))
        #expect(CenitColor.Hex.toastAction.dark == HexColor(0xFFFFFF, opacity: 0.12)) // Aviso oscuro
    }
}
#endif
