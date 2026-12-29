import Foundation
import Testing
@testable import CenitMotion

/// Lo que se puede comprobar del contador por ciclos sin los datos del estudio. Que cuente lo mismo que Python, serie por
/// serie, lo ve `TapRepCounterParityTests`.
struct TapRepCounterTests {
    /// Curls con pausa antes y después: la muñeca gira, acelera y cambia hacia dónde apunta.
    static func curls(reps: Int, period: Double, before: Double, after: Double, gravity: Bool = true) -> [MotionSample] {
        let total = before + Double(reps) * period + after
        return (0..<Int(total * 50)).map { i in
            let t = Double(i) / 50, inside = t >= before && t < before + Double(reps) * period
            let phase = inside ? (t - before) / period * 2 * .pi : 0
            let shake = 0.004 * sin(t * 37) + 0.003 * sin(t * 23.7)
            let angle = 1.1 * (1 - cos(phase)) / 2
            return MotionSample(time: 100 + t, acceleration: Vector3(shake + (inside ? 0.12 * cos(phase) : 0), shake, 0.02 * sin(phase)),
                                rotation: Vector3(shake, inside ? 1.4 * sin(phase) : 0, shake),
                                gravity: gravity ? Vector3(cos(angle), 0, sin(angle)) : nil)
        }
    }

    private func close(_ samples: [MotionSample], counter: RepCounter.Kind = .tap) throws -> DetectedSet {
        var detector = LearnedSetDetector(model: try #require(SetModel.bundled))
        detector.counter = counter
        var found: [DetectedSet] = []
        for event in samples.flatMap({ detector.process($0) }) + detector.finish() {
            if case .setEnded(let set) = event { found.append(set) }
        }
        return try #require(found.first)
    }

    @Test("Cuenta una serie limpia al toque, y el interruptor regresa al contador de siempre")
    func countsACleanSet() throws {
        let samples = Self.curls(reps: 12, period: 2.4, before: 45, after: 2)
        let set = try close(samples)
        let tap = try #require(set.tapCount)
        #expect(tap.reps == 12 && tap.closedByTap)
        #expect(set.estimatedReps == (tap.proposes ? 12 : nil))
        let before = try close(samples, counter: .legacy)
        #expect(before.estimatedReps == before.legacyReps && before.legacyReps == set.legacyReps)
        #expect(before.tapCount == tap, "Los dos se calculan siempre")
    }

    @Test("Contar después da lo mismo que contar al cerrar, aunque el detector ya vaya en la serie siguiente")
    func countsLater() throws {
        let samples = Self.curls(reps: 12, period: 2.4, before: 45, after: 20) + Self.curls(reps: 8, period: 2, before: 30, after: 2)
            .map { MotionSample(time: $0.time + 94, acceleration: $0.acceleration, rotation: $0.rotation, gravity: $0.gravity) }
        func sets(later: Bool) throws -> [DetectedSet] {
            var detector = LearnedSetDetector(model: try #require(SetModel.bundled))
            detector.countsLater = later
            var found: [DetectedSet] = [], counts: [SetCount] = []
            for event in samples.flatMap({ sample in
                let events = detector.process(sample)
                for case .setEnded(let set) in events { if let count = detector.takeCount(of: set.id) { counts.append(count) } }
                return events
            }) + detector.finish() {
                if case .setEnded(let set) = event { found.append(set) }
            }
            if let last = found.last, let count = detector.takeCount(of: last.id) { counts.append(count) }
            guard later else { return found }
            #expect(found.allSatisfy { $0.tapCount == nil && $0.legacyReps == nil && $0.estimatedReps == nil })
            #expect(counts.map(\.set) == found)
            return counts.map { $0.run() }
        }
        let now = try sets(later: false), later = try sets(later: true)
        #expect(now.count == 2 && later.count == 2)
        for (a, var b) in zip(now, later) {
            b.id = a.id
            #expect(a == b && a.tapCount != nil)
        }
    }

    @Test("Sin gravedad no se cuenta por ciclos")
    func needsGravity() throws {
        let set = try close(Self.curls(reps: 12, period: 2.4, before: 45, after: 2, gravity: false))
        #expect(set.tapCount == nil && set.estimatedReps == nil)
    }

    @Test("Los números congelados vienen en el paquete")
    func modelIsBundled() throws {
        let model = try #require(TapRepCounter.Model.bundled)
        #expect(model.tracks == 3 && model.alpha == 2)
        #expect(model.confidence.threshold == 0.48552784377874786 && model.tapConfidence.threshold == 0.4447261269788944)
    }

    @Test("Redondea y suma como Python y numpy")
    func numbers() {
        // 2.675 vale un poco menos y 0.125 es un empate exacto.
        #expect(TapRepCounter.pythonRound(2.675, 2) == 2.67)
        #expect(TapRepCounter.numpyRound(2.675, 2) == 2.68)
        #expect(TapRepCounter.pythonRound(0.125, 2) == 0.12)
        #expect(TapRepCounter.pythonRound(1.0005, 3) == 1.0)
        let tenths = [Double](repeating: 0.1, count: 10)
        #expect(tenths.reduce(0, +) == 0.9999999999999999)
        #expect(TapRepCounter.pairwiseSum(tenths[...]) == 1.0)
    }

    @Test("La señal analítica de un coseno es su seno, con largo par e impar")
    func analyticSignal() {
        for n in [100, 125] {
            let angle = (0..<n).map { 2 * Double.pi * 5 * Double($0) / Double(n) }
            for (a, b) in zip(TapRepCounter.hilbert(angle.map(cos)), angle.map(sin)) { #expect(abs(a - b) < 1e-9) }
        }
    }
}
