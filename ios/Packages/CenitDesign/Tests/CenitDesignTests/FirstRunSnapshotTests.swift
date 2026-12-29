#if canImport(UIKit)
import Testing
import SwiftUI
@testable import CenitDesign

/// Las piezas de "Antes de empezar" y del Primer día, en claro, oscuro y AX3.
@MainActor
@Suite(.serialized)
struct FirstRunSnapshotTests {
    @Test(arguments: Appearance.allCases)
    func firstRunPieces(_ a: Appearance) {
        snapshot(FirstRunPiecesPreview(), a, padded: false)
    }

    @Test func firstRunPiecesAX3() {
        snapshot(FirstRunPiecesPreview(), .claro, size: .accessibility3, padded: false, name: "claro-AX3")
    }
}
#endif
