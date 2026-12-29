import CenitCore
import Foundation
import Testing
@testable import Cenit

/// Lo que se corrigió (tablero «Pendientes de Cénit»).
@MainActor struct PendientesDic22Tests {
    /// Regla: con dos mancuernas, todo peso escrito en una frase lleva "2×", como en la placa.
    @Test func laVezPasadaDiceQueSonDosMancuernas() {
        let before = SetPerformance(weight: 32, reps: 10)
        let hint = String(SessionText.hint(nil, previous: before, pair: true).characters)
        #expect(hint.contains("2× "), "\(hint)")
        #expect(!String(SessionText.hint(nil, previous: before, pair: false).characters).contains("2× "))
        #expect(SessionText.recordBefore(before, bodyweight: false, pair: true).contains("2×"))
        #expect(!SessionText.recordBefore(before, bodyweight: false).contains("2×"))
    }
}
