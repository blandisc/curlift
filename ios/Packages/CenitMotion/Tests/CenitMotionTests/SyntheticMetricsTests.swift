import Testing
import Foundation
@testable import CenitMotion

/// La precisión del motor sobre las señales sintéticas.
@Suite("Métricas sobre señales sintéticas")
struct SyntheticMetricsTests {
    static let movingSeeds: [UInt64] = Array(1...30)
    static let fixedSeeds: [UInt64] = Array(101...115)

    static func report(seeds: [UInt64], mobility: WristMobility) -> MotionEvaluation.Report {
        let profile = MotionProfile.standard(for: mobility)
        return seeds.map { seed in
            MotionEvaluation.evaluate(SyntheticMotion.session(seed: seed, options: .init(mobility: mobility)), profile: profile)
        }.reduce(MotionEvaluation.Report(matches: [], falsePositives: [], minutes: 0), +)
    }

    @Test("Muñeca móvil: fin de serie y reps")
    func moving() {
        let report = Self.report(seeds: Self.movingSeeds, mobility: .moving)
        print("── Muñeca móvil (\(Self.movingSeeds.count) sesiones)\n\(report.summary)")
        #expect(report.recall >= 0.95)
        #expect(report.precision >= 0.95)
        #expect(MotionEvaluation.Report.percentile(report.endErrors.map(abs), 0.9) <= 1.5)
        #expect(MotionEvaluation.Report.percentile(report.latencies, 0.9) <= 5)
        #expect(report.repsWithinOne >= 0.9)
        #expect(report.repsExact >= 0.75)
    }

    @Test("Muñeca fija: solo fin de serie")
    func fixed() {
        let report = Self.report(seeds: Self.fixedSeeds, mobility: .fixed)
        print("── Muñeca fija (\(Self.fixedSeeds.count) sesiones)\n\(report.summary)")
        #expect(report.recall >= 0.95)
        #expect(MotionEvaluation.Report.percentile(report.endErrors.map(abs), 0.5) <= 1.5)
        #expect(report.precision >= 0.8)
        #expect(report.repErrors.isEmpty, "Con muñeca fija no se cuentan reps")
    }
}
