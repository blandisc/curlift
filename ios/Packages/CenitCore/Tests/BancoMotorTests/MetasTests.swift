import CenitCore
import Foundation
import Testing

/// Lo ganado, para no perderlo: personas de calificar (las que no se usaron para ajustar), con el motor como lo llama la
/// app. Los límites dejan un poco de aire sobre lo medido (docs/motor/banco.md); si uno falla, el motor retrocedió.
@Suite("Metas del motor")
struct MetasTests {
    static let people = 16
    static let seed: UInt64 = 9_000_011

    @Test("El peso sugerido atina más y se falla menos", arguments: [
        (BenchRule.linear, 32.0, 18.0), (.double, 36.0, 17.0), (.reserve, 31.5, 14.5),
    ])
    func weight(rule: BenchRule, onTarget: Double, failed: Double) {
        var all = WeightScore()
        for profile in Profile.allCases { all.add(WeightBench.score(rule, profile, lifts: Lift.grading, people: Self.people, seed: Self.seed)) }
        #expect(all.onTargetShare >= onTarget, "en el blanco: \(all.onTargetShare)")
        #expect(all.failedShare <= failed, "falladas: \(all.failedShare)")
        #expect(all.meanGain >= 5, "fuerza: \(all.meanGain)")
    }

    @Test("A quien sí progresa casi nunca se le dice que está estancado", arguments: BenchRule.allCases)
    func stall(rule: BenchRule) {
        let s = StallBench.score(lifts: Lift.grading, people: Self.people, seed: Self.seed, rule: rule)
        #expect(s.falseShare < 10, "falsas alarmas: \(s.falseShare)")
        #expect(s.detectedShare >= 65, "lo encuentra: \(s.detectedShare)")
    }

    @Test("El descanso por pulso no hace esperar de más")
    func rest() {
        let s = RestBench.score(lifts: Lift.grading, mode: .pulse, people: Self.people, seed: Self.seed)
        #expect(s.keptShare >= 77, "conserva: \(s.keptShare)")
        #expect(s.spareMinutes <= 1.55, "de sobra: \(s.spareMinutes)")
    }
}
