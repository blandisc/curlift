import CenitCore
import Foundation
import Testing

/// El reporte completo, a pedido: `BANCO_MOTOR=1 swift test --filter Reporte`. Con `BANCO_AJUSTE=1` usa las personas de
/// ajustar en vez de las de calificar; `BANCO_PERSONAS` cambia cuántas (120). Las partes corren a la vez.
@Suite("Reporte del banco", .enabled(if: ProcessInfo.processInfo.environment["BANCO_MOTOR"] != nil))
struct ReporteTests {
    static let environment = ProcessInfo.processInfo.environment
    let n = Int(environment["BANCO_PERSONAS"] ?? "") ?? 120
    let detail = environment["BANCO_DETALLE"] != nil
    let lifts = environment["BANCO_AJUSTE"] != nil ? Lift.tuning : Lift.grading
    let seed: UInt64 = UInt64(environment["BANCO_SEMILLA"] ?? "") ?? (environment["BANCO_AJUSTE"] != nil ? 11 : 9_000_011)
    let day = Double(environment["BANCO_DIA"] ?? "") ?? Published.dayVariation

    private func pad(_ s: String) -> String { s.padding(toLength: 44, withPad: " ", startingAt: 0) }

    @Test("Peso", arguments: BenchRule.allCases)
    func weight(rule: BenchRule) {
        var out = ""
        func line(_ name: String, _ s: WeightScore) {
            out += pad(name) + String(format: "blanco %5.1f  pesado %5.1f  ligero %5.1f  falladas %5.1f  error %4.1f%%  fuerza %+5.1f%%  usado %5.1f%%  sentido %5.1f\n",
                                      s.onTargetShare, s.heavyShare, s.lightShare, s.failedShare, s.error, s.meanGain, s.meanUsed, s.feltShare)
        }
        var all = WeightScore(), best = WeightScore(), wired = WeightScore(), live = WeightScore()
        for profile in Profile.allCases {
            let s = WeightBench.score(rule, profile, lifts: lifts, people: n, seed: seed, dayVariation: day)
            line("\(rule.rawValue) · \(profile.rawValue)", s)
            all.add(s)
            wired.add(WeightBench.score(rule, profile, lifts: lifts, people: n, seed: seed, dayVariation: day, wired: true))
            live.add(WeightBench.score(rule, profile, lifts: lifts, people: n, seed: seed, dayVariation: day, wired: true, live: true))
            best.add(WeightBench.score(rule, profile, lifts: lifts, people: n / 2, seed: seed, coach: .oracle, dayVariation: day))
        }
        line("\(rule.rawValue) · TODOS", all)
        line("\(rule.rawValue) · TODOS con reps y fecha", wired)
        line("\(rule.rawValue) · TODOS ajustando en la sesión", live)
        line("\(rule.rawValue) · techo", best)
        for on in [false, true] {
            line("\(rule.rawValue) · al volver\(on ? " con fecha" : "")",
                 WeightBench.score(rule, .irregular, lifts: lifts, people: n * 2, seed: seed, dayVariation: day, wired: on, comeback: true))
        }
        if detail {
            for lift in lifts {
                var s = WeightScore()
                for profile in Profile.allCases { s.add(WeightBench.score(rule, profile, lifts: [lift], people: n / 2, seed: seed, dayVariation: day)) }
                line("   \(lift.name)", s)
            }
        }
        print(out)
    }

    @Test("Estancamiento", arguments: BenchRule.allCases)
    func stall(rule: BenchRule) {
        let s = StallBench.score(lifts: lifts, people: n / 2, seed: seed, rule: rule)
        print("Estancamiento · " + rule.rawValue, String(format: "avisa en %.1f semanas (mediana), lo encuentra %.0f %%, falsas alarmas %.1f %% de las sesiones",
                                                         s.medianWeeks, s.detectedShare, s.falseShare))
    }

    @Test("Descanso", arguments: RestBench.Mode.allCases)
    func rest(mode: RestBench.Mode) {
        var out = ""
        func line(_ name: String, _ s: RestScore) {
            out += pad(name) + String(format: "conserva %5.1f (techo %5.1f)  de sobra %4.2f min  descansa %3.0f s\n", s.keptShare, s.ceiling, s.spareMinutes, s.meanSeconds)
        }
        line("\(mode.rawValue) · TODOS", RestBench.score(lifts: lifts, mode: mode, people: n / 2, seed: seed))
        for reserve in [0.0, 1, 2, 4] {
            line("   con \(Int(reserve)) en reserva", RestBench.score(lifts: lifts, reserves: [reserve], mode: mode, people: n / 2, seed: seed))
        }
        for reps in [5, 8, 12] { line("   \(reps) reps", RestBench.score(lifts: lifts, reps: [reps], mode: mode, people: n / 2, seed: seed)) }
        for lift in lifts { line("   \(lift.name)", RestBench.score(lifts: [lift], mode: mode, people: n / 2, seed: seed)) }
        print(out)
    }
}
