import Foundation

/// Mide el motor contra una verdad conocida (sesiones sintéticas o grabaciones etiquetadas).
public enum MotionEvaluation {
    /// Una serie de verdad con lo que encontró el motor (si encontró).
    public struct Match: Hashable, Sendable {
        public var truth: SyntheticSet
        public var detected: DetectedSet?
        /// Cuándo avisó el motor (el tiempo de la muestra que cerró la serie).
        public var reportedAt: TimeInterval?
    }

    public struct Report: Hashable, Sendable {
        public var matches: [Match]
        /// Series detectadas que no corresponden a ninguna de verdad.
        public var falsePositives: [DetectedSet]
        /// Minutos de sesión evaluados.
        public var minutes: Double

        public var truthCount: Int { matches.count }
        public var found: [Match] { matches.filter { $0.detected != nil } }
        public var recall: Double { truthCount == 0 ? 0 : Double(found.count) / Double(truthCount) }
        public var precision: Double {
            let detected = found.count + falsePositives.count
            return detected == 0 ? 0 : Double(found.count) / Double(detected)
        }
        public var falsePositivesPerHour: Double { minutes == 0 ? 0 : Double(falsePositives.count) / (minutes / 60) }

        /// Error del fin (detectado − verdad), en segundos: mediana y percentil 90 del valor absoluto.
        public var endErrors: [Double] { found.compactMap { m in m.detected.map { $0.end - m.truth.end } } }
        public var startErrors: [Double] { found.compactMap { m in m.detected.map { $0.start - m.truth.start } } }
        /// Cuánto después de soltar la pesa avisó el motor (el descanso empieza con esa demora).
        public var latencies: [Double] { found.compactMap { m in m.reportedAt.map { $0 - m.truth.end } } }

        /// Reps: exactas, a ±1 y error absoluto medio, de las series con reps estimadas.
        public var repErrors: [Int] { found.compactMap { m in m.detected?.estimatedReps.map { $0 - m.truth.reps } } }
        public var repsExact: Double { fraction(repErrors) { $0 == 0 } }
        public var repsWithinOne: Double { fraction(repErrors) { abs($0) <= 1 } }
        public var repsMeanAbsoluteError: Double {
            repErrors.isEmpty ? 0 : Double(repErrors.map { abs($0) }.reduce(0, +)) / Double(repErrors.count)
        }

        /// Precisión de las reps cuando el motor dice estar seguro (≥ `threshold`) y cuando no.
        public func repsExact(confident: Bool, threshold: Double = DetectedSet.trustedRepConfidence) -> (share: Double, exact: Double) {
            let all = found.compactMap(\.detected).filter { $0.estimatedReps != nil }
            let group = found.filter { m in
                guard let d = m.detected, d.estimatedReps != nil, let c = d.repConfidence else { return false }
                return (c >= threshold) == confident
            }
            let exact = group.filter { $0.detected?.estimatedReps == $0.truth.reps }.count
            return (all.isEmpty ? 0 : Double(group.count) / Double(all.count), group.isEmpty ? 0 : Double(exact) / Double(group.count))
        }

        public var meanConfidenceTruePositive: Double { mean(found.compactMap(\.detected?.confidence)) }
        public var meanConfidenceFalsePositive: Double { mean(falsePositives.map(\.confidence)) }

        private func fraction(_ values: [Int], _ ok: (Int) -> Bool) -> Double {
            values.isEmpty ? 0 : Double(values.filter(ok).count) / Double(values.count)
        }

        private func mean(_ values: [Double]) -> Double { values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count) }

        /// Un resumen de texto (para la prueba que imprime las métricas).
        public var summary: String {
            func pct(_ x: Double) -> String { String(format: "%.1f %%", x * 100) }
            func s(_ x: Double) -> String { String(format: "%.2f s", x) }
            let high = repsExact(confident: true), low = repsExact(confident: false)
            return """
            series de verdad: \(truthCount) · encontradas: \(found.count) · falsos positivos: \(falsePositives.count) (\(String(format: "%.2f", falsePositivesPerHour))/h en \(String(format: "%.0f", minutes)) min)
            recall \(pct(recall)) · precisión \(pct(precision))
            fin: |error| mediana \(s(Self.percentile(endErrors.map(abs), 0.5))), p90 \(s(Self.percentile(endErrors.map(abs), 0.9))) · inicio: mediana \(s(Self.percentile(startErrors.map(abs), 0.5))), p90 \(s(Self.percentile(startErrors.map(abs), 0.9)))
            aviso después de soltar la pesa: mediana \(s(Self.percentile(latencies, 0.5))), p90 \(s(Self.percentile(latencies, 0.9)))
            reps: exactas \(pct(repsExact)) · ±1 \(pct(repsWithinOne)) · error medio \(String(format: "%.2f", repsMeanAbsoluteError))
            reps con confianza ≥ \(DetectedSet.trustedRepConfidence): \(pct(high.share)) de las series, exactas \(pct(high.exact)) · con menos: exactas \(pct(low.exact))
            confianza media: series reales \(String(format: "%.2f", meanConfidenceTruePositive)) · falsos positivos \(String(format: "%.2f", meanConfidenceFalsePositive))
            """
        }

        public static func percentile(_ values: [Double], _ p: Double) -> Double {
            guard !values.isEmpty else { return 0 }
            let sorted = values.sorted()
            return sorted[min(sorted.count - 1, Int((Double(sorted.count - 1) * p).rounded()))]
        }

        public static func + (a: Report, b: Report) -> Report {
            Report(matches: a.matches + b.matches, falsePositives: a.falsePositives + b.falsePositives, minutes: a.minutes + b.minutes)
        }
    }

    /// Pasa la sesión por el detector y empareja: una detectada es de una serie de verdad si se traslapan.
    public static func evaluate(_ session: SyntheticSession, profile: MotionProfile) -> Report {
        var detector = SetDetector(profile: profile)
        var detected: [(set: DetectedSet, at: TimeInterval)] = []
        for sample in session.samples {
            for case .setEnded(let set) in detector.process(sample) { detected.append((set, sample.time)) }
        }
        for case .setEnded(let set) in detector.finish() { detected.append((set, session.samples.last?.time ?? 0)) }
        return match(truth: session.sets, detected: detected, minutes: session.duration / 60)
    }

    public static func match(truth: [SyntheticSet], detected: [(set: DetectedSet, at: TimeInterval)], minutes: Double) -> Report {
        var used = Set<UUID>()
        var matches: [Match] = []
        for set in truth {
            let candidate = detected.filter { !used.contains($0.set.id) }
                .max { overlap(set, $0.set) < overlap(set, $1.set) }
            if let candidate, overlap(set, candidate.set) > 0.3 * (set.end - set.start) {
                used.insert(candidate.set.id)
                matches.append(Match(truth: set, detected: candidate.set, reportedAt: candidate.at))
            } else {
                matches.append(Match(truth: set, detected: nil, reportedAt: nil))
            }
        }
        let extra = detected.map(\.set).filter { !used.contains($0.id) }
        return Report(matches: matches, falsePositives: extra, minutes: minutes)
    }

    static func overlap(_ truth: SyntheticSet, _ set: DetectedSet) -> Double {
        max(0, min(truth.end, set.end) - max(truth.start, set.start))
    }
}
