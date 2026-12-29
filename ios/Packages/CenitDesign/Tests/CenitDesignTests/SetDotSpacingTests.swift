import Testing
@testable import CenitDesign

/// El aro dorado del récord nunca toca el punto de al lado, aunque los dos sean récord.
@Suite struct SetDotSpacingTests {
    @Test func laColumnaReservaTodoElAro() {
        #expect(SetDotColumn.dotRow >= SetDot.slot(.large))
    }

    @Test func elAroDelRecordCabeEntrePuntos() {
        #expect(SetDot.rowSpacing - 2 * SetDot.ringOverflow >= 1,
                "entre puntos hay \(SetDot.rowSpacing) y el aro sale \(SetDot.ringOverflow) por lado")
    }
}
