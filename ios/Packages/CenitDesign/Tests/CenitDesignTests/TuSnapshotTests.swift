#if canImport(UIKit)
import Testing
import SwiftUI
@testable import CenitDesign

/// Las piezas de Tú v2, Metas, Gimnasios y discos y Ajustes, en claro y oscuro y con letra AX3.
@MainActor
@Suite(.serialized)
struct TuSnapshotTests {
    @Test(arguments: Appearance.allCases)
    func tuPieces(_ a: Appearance) {
        snapshot(TuPiecesPreview(), a, padded: false)
    }

    @Test func tuPiecesAX3() {
        snapshot(TuPiecesPreview(), .claro, size: .accessibility3, padded: false, name: "claro-AX3")
    }

    @Test func goalSegmentsFill() {
        #expect(GoalSegments.filledCount(5.0 / 7, of: 7) == 5, "cinco entrenamientos son cinco tramos")
        #expect(GoalSegments.filledCount(250.0 / 400) == 6)
        #expect(GoalSegments.filledCount(2000.0 / 3000) == 7)
        #expect(GoalSegments.filledCount(2) == 10)
        #expect(GoalSegments.filledCount(-1) == 0)
    }

    @Test func plateDiameters() {
        // Como el diseño: 25 kg mide 56 y 1.25 kg mide 24.
        #expect(PlateRack.diameter(25, heaviest: 25) == 56)
        #expect(PlateRack.diameter(1.25, heaviest: 25) == 24)
    }

    @Test func initials() {
        #expect(InitialsAvatar.initials(of: "Tu nombre") == "TN")
        #expect(InitialsAvatar.initials(of: "  ana  ") == "A")
        #expect(InitialsAvatar.initials(of: "") == "")
    }
}
#endif
