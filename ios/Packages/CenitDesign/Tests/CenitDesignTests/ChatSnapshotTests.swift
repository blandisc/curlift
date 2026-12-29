#if canImport(UIKit)
import Testing
import SwiftUI
@testable import CenitDesign

/// Las piezas del Chat con tu asistente v1: el globo de lo tuyo, la línea de lo que consultó el modelo y el campo "Escribe o
/// dicta" con el botón de enviar, en claro y oscuro y con letra AX3.
@MainActor
@Suite(.serialized)
struct ChatSnapshotTests {
    @Test(arguments: Appearance.allCases)
    func chatPieces(_ a: Appearance) {
        snapshot(ChatPiecesPreview(), a)
    }

    @Test func chatPiecesAX3() {
        snapshot(ChatPiecesPreview(), .claro, size: .accessibility3, name: "claro-AX3")
    }

    @Test func measuresFromTheCanvas() {
        #expect(ChatBubble.maxWidthFraction == 0.78)
        #expect(ChatToolLine.dotDiameter == 6)
        #expect(RoundIconButtonSize.regular.diameter == 40)
        #expect(CenitRadius.row == CenitRadius.tight)
    }
}
#endif
