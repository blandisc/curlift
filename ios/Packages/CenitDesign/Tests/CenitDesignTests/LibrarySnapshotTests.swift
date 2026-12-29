#if canImport(UIKit)
import Testing
import SwiftUI
@testable import CenitDesign

/// Las piezas de la Biblioteca v4 y de la Ficha v6, en claro y oscuro.
@MainActor
@Suite(.serialized)
struct LibrarySnapshotTests {
    @Test(arguments: Appearance.allCases)
    func libraryPieces(_ a: Appearance) {
        snapshot(LibraryPiecesPreview(), a, padded: false)
    }

    @Test func evolutionHeights() {
        // Como el diseño: con 28 a 34, la menor a la mitad.
        let heights = EvolutionBars.heights([28, 30, 34])
        #expect(abs(heights[0] - 0.5) < 0.001 && heights[2] == 1)
        #expect(EvolutionBars.heights([30, 30]).allSatisfy { $0 == 0.7 })
        let values: [Double] = [28, 28, 30, 30, 34]
        #expect((0..<values.count).map { EvolutionBars.showsLabel(values, at: $0) } == [true, false, true, false, true])
        // Una sesión en 0 kg es la barra más baja (un punto), nunca una a media altura.
        let zero = EvolutionBars.heights([12.5, 0, 12.5])
        #expect(zero[1] < 0.1 && zero[0] == 1)
        #expect(EvolutionBars.heights([0, 0]).allSatisfy { $0 < 0.1 })
    }
}
#endif
