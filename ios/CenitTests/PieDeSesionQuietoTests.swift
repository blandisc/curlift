import SwiftUI
import Testing
import UIKit
@testable import Cenit
import CenitDesign

/// Al marcar una serie el pie pasa de «Hecha» a «−30 · Saltar descanso · +30» sin cambiar de alto: nada brinca.
@MainActor
struct PieDeSesionQuietoTests {
    private func height(resting: Bool, size: DynamicTypeSize, width: CGFloat) -> CGFloat {
        let row = RestStepRow(canAdd: resting, canRemove: true, onAdd: {}, onRemove: {}) {
            Button {} label: { Text(verbatim: "Saltar descanso").lineLimit(1).minimumScaleFactor(0.5) }
                .buttonStyle(.cenitCapsule(.secondary, size: .session, fullWidth: true))
        }
        .dynamicTypeSize(size)
        return UIHostingController(rootView: row).sizeThatFits(in: CGSize(width: width, height: 1_000)).height
    }

    @Test(arguments: [DynamicTypeSize.large, .xxxLarge], [CGFloat(343), 370])
    func elPieMideLoMismoEnSerieYEnDescanso(size: DynamicTypeSize, width: CGFloat) {
        let working = height(resting: false, size: size, width: width)
        #expect(working == 60)
        #expect(height(resting: true, size: size, width: width) == working)
    }

    @Test func conLetraDeAccesibilidadLosAjustesVanDebajo() {
        #expect(height(resting: true, size: .accessibility1, width: 343) >= 2 * CenitButtonHeight.session)
    }
}
