import Foundation
import Testing
@testable import CenitActivity
@testable import CenitActivityUI

@Suite struct PruebasDelOchoTests {
    typealias State = CenitActivityAttributes.ContentState
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// El reloj del descanso nunca sale cortado: su plantilla de ancho mide al menos «00:00».
    @Test func restTemplateNeverShort() {
        let state = State.sampleTimeRest(now: now)
        let shown = ActivityPresentation(attributes: .sample(now: now), state: state)
        #expect(shown.bigTemplate == "00:00")
    }

    /// «Se acabó el descanso» solo vale en serie, y la placa lo muestra distinto que la serie normal.
    @Test func restEndedOnlyWhenWorking() {
        let base = State.sampleWorking
        var ended = base
        ended.restEnded = true
        let plain = ActivityPresentation(attributes: .sample(now: now), state: base, frozenAt: now)
        let after = ActivityPresentation(attributes: .sample(now: now), state: ended, frozenAt: now)
        #expect(plain.line != after.line)
        #expect(plain.islandLine != after.islandLine)
    }

    /// Peso corporal: nunca «0 kg» ni «0 × 8».
    @Test func bodyweightIsNotZero() {
        var state = State.sampleWorking
        state.isBodyweight = true
        state.load.weight = 0
        let shown = ActivityPresentation(attributes: .sample(now: now), state: state, frozenAt: now)
        #expect(shown.weightText(0) != "0")
        #expect(shown.bigUnit == nil)
        #expect(shown.weightText(10).hasPrefix("+"))
        #expect(shown.weightText(-25).hasPrefix("−"))
    }
}
