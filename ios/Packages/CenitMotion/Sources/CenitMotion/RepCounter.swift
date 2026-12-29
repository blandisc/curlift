import Foundation

/// El conteo de reps v1 (DSP): sobre una serie ya cerrada, filtra sin desfase, proyecta en el eje dominante
/// (el de más varianza) de la aceleración y de la rotación, y cuenta picos con prominencia adaptativa y un periodo mínimo.
/// La confianza sale de qué tan regulares son los intervalos y de si la aceleración y la rotación dicen lo mismo.
public enum RepCounter {
    /// Con cuál contador se llenan `estimatedReps` y `repConfidence` de una serie que halla el detector aprendido
    /// (`LearnedSetDetector.counter`): es el interruptor interno para regresar al contador de siempre.
    public enum Kind: String, Codable, Hashable, Sendable, CaseIterable {
        /// El contador por ciclos (`TapRepCounter`): su número si se anima a proponerlo, y nada si duda.
        case tap
        /// El contador por picos de abajo, tal cual.
        case legacy

        /// La versión de lo que cuenta. Sube cada vez que cambia el número que daría en una misma serie: lo que la
        /// persona le confirmó o le corrigió a una versión (`RepTrust`) no vale para otra, y la grabación anota con
        /// cuál se hizo. La 1 es el conteo por picos; la 2, el contador por ciclos.
        public var version: Int {
            switch self {
            case .legacy: 1
            case .tap: 2
            }
        }
    }

    /// La versión del contador que se usa si nadie mueve el interruptor (`Kind.tap`).
    public static let version = Kind.tap.version

    public struct Result: Hashable, Sendable {
        public var reps: Int
        public var confidence: Double
        /// Periodo medio de una rep, en segundos.
        public var period: TimeInterval?
        /// Qué parte del movimiento va en una sola línea (las reps repiten el mismo recorrido; cargar discos, no).
        public var axisConsistency: Double = 0
    }

    /// Lo que dice una señal de un eje.
    struct AxisCount {
        var reps: Int
        /// Coeficiente de variación de los intervalos entre picos (0 = metrónomo).
        var variation: Double
        var period: Double?
        /// Las dos polaridades (crestas y valles) dan casi lo mismo.
        var polaritiesAgree: Bool
        var strength: Double
        /// Qué parte del movimiento va en el eje dominante.
        var axisShare: Double
    }

    /// Cuenta las reps de `samples` (una serie, de su inicio a su fin).
    public static func count(_ samples: [MotionSample], sampleRate: Double, minPeriod: TimeInterval = 1.0,
                             cutoff: Double = 1.2, trimsEdges: Bool = true) -> Result {
        guard samples.count >= Int(sampleRate * 2) else { return Result(reps: 0, confidence: 0, period: nil) }
        let acceleration = samples.map(\.acceleration)
        let rotation = samples.map(\.rotation)
        let a = axisCount(acceleration, sampleRate: sampleRate, minPeriod: minPeriod, cutoff: cutoff, trimsEdges: trimsEdges)
        let g = axisCount(rotation, sampleRate: sampleRate, minPeriod: minPeriod, cutoff: cutoff, trimsEdges: trimsEdges)
        // Se queda con la señal más regular; si las dos son parecidas, con la más fuerte.
        // La fuerza se compara normalizada (0.05 g contra 0.5 rad/s, las referencias de `MotionProfile`).
        let accelerationWins = abs(a.variation - g.variation) < 0.05 ? a.strength / 0.05 >= g.strength / 0.5 : a.variation < g.variation
        var best = accelerationWins ? a : g
        var other = accelerationWins ? g : a
        // Hacia dónde apunta la muñeca: en curl y elevaciones cada rep es una ola limpia. Manda si es claramente más regular
        // que las otras dos y se movió de verdad (más de 0.1 g en su eje).
        let gravities = samples.compactMap(\.gravity)
        if gravities.count == samples.count {
            let r = axisCount(gravities, sampleRate: sampleRate, minPeriod: minPeriod, cutoff: cutoff, trimsEdges: trimsEdges)
            if r.reps > 0, r.strength > 0.1, r.variation + 0.05 < best.variation {
                other = best
                best = r
            }
        }
        guard best.reps > 0 else { return Result(reps: 0, confidence: 0, period: nil) }

        let regularity = max(0, min(1, 1 - best.variation / 0.45))
        let agreement: Double = switch abs(best.reps - other.reps) {
        case 0: 1
        case 1: 0.6
        default: 0.2
        }
        let polarity: Double = best.polaritiesAgree ? 1 : 0.4
        // Las reps repiten el mismo recorrido: el movimiento cae casi todo en un eje (el ruido o cargar discos, no).
        let consistency = (a.axisShare + g.axisShare) / 2
        let line = max(0, min(1, (consistency - 0.5) / 0.4))
        let confidence = 0.4 * regularity + 0.25 * agreement + 0.15 * polarity + 0.2 * line
        return Result(reps: best.reps, confidence: (confidence * 100).rounded() / 100, period: best.period,
                      axisConsistency: consistency)
    }

    // MARK: Privado

    static func axisCount(_ vectors: [Vector3], sampleRate: Double, minPeriod: Double, cutoff: Double,
                          trimsEdges: Bool = true) -> AxisCount {
        let axis = principalAxis(vectors)
        let projected = vectors.map { $0.dot(axis) }
        let smooth = LowPassFilter.zeroPhase(projected, cutoff: cutoff, sampleRate: sampleRate)
        let distance = max(1, Int(minPeriod * sampleRate))
        var crests = peaks(smooth, minDistance: distance)
        var valleys = peaks(smooth.map { -$0 }, minDistance: distance)
        if trimsEdges {
            crests = trimEdges(crests)
            valleys = trimEdges(valleys)
        }
        // Una rep es un ciclo: una cresta y un valle. La polaridad que empieza y termina en reposo da una de menos en los
        // bordes (sus picos de orilla tienen la mitad de la prominencia y no pasan), así que manda la que da más.
        let chosen = (crests.count >= valleys.count ? crests : valleys).map(\.index)
        let intervals = zip(chosen.dropFirst(), chosen).map { Double($0 - $1) / sampleRate }
        var variation = 1.0
        var period: Double?
        if intervals.count >= 2 {
            let mean = intervals.reduce(0, +) / Double(intervals.count)
            let sd = (intervals.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(intervals.count)).squareRoot()
            variation = mean > 0 ? sd / mean : 1
            period = mean
        }
        let mean = smooth.reduce(0, +) / Double(max(1, smooth.count))
        let strength = (smooth.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(max(1, smooth.count))).squareRoot()
        return AxisCount(reps: chosen.count, variation: variation, period: period,
                         polaritiesAgree: abs(crests.count - valleys.count) <= 1, strength: strength,
                         axisShare: axisShare(vectors, axis: axis))
    }

    /// Quita picos de las orillas que no se parecen a los de en medio: tomar o soltar la pesa también es un movimiento
    /// lento, pero su intervalo o su tamaño no son los de una rep.
    static func trimEdges(_ found: [Peak]) -> [Peak] {
        var peaks = found
        while peaks.count >= 4 {
            let intervals = zip(peaks.dropFirst(), peaks).map { Double($0.index - $1.index) }
            let typicalInterval = intervals.sorted()[intervals.count / 2]
            let typicalProminence = peaks.map(\.prominence).sorted()[peaks.count / 2]
            func odd(_ peak: Peak, interval: Double) -> Bool {
                peak.prominence < 0.55 * typicalProminence || abs(interval - typicalInterval) > 0.4 * typicalInterval
            }
            if odd(peaks[0], interval: intervals[0]) {
                peaks.removeFirst()
            } else if odd(peaks[peaks.count - 1], interval: intervals[intervals.count - 1]) {
                peaks.removeLast()
            } else {
                break
            }
        }
        return peaks
    }

    /// Qué parte de la varianza va en el eje dominante (1 = todo el movimiento en una línea).
    static func axisShare(_ vectors: [Vector3], axis: Vector3) -> Double {
        guard !vectors.isEmpty else { return 0 }
        let n = Double(vectors.count)
        let mean = vectors.reduce(Vector3.zero, +) * (1 / n)
        var along = 0.0, total = 0.0
        for v in vectors {
            let d = v - mean
            along += d.dot(axis) * d.dot(axis)
            total += d.squaredMagnitude
        }
        return total > 0 ? along / total : 0
    }

    /// El eje de más varianza (vector propio principal de la covarianza 3×3, por iteración de potencias).
    static func principalAxis(_ vectors: [Vector3]) -> Vector3 {
        guard !vectors.isEmpty else { return Vector3(1, 0, 0) }
        let n = Double(vectors.count)
        let mean = vectors.reduce(Vector3.zero, +) * (1 / n)
        var c = [[Double]](repeating: [0, 0, 0], count: 3)
        for v in vectors {
            let d = v - mean
            let e = [d.x, d.y, d.z]
            for i in 0..<3 { for j in 0..<3 { c[i][j] += e[i] * e[j] } }
        }
        // Arranca en el eje de más varianza propia: converge rápido y nunca en un vector nulo.
        let diagonal = [c[0][0], c[1][1], c[2][2]]
        let first = diagonal.firstIndex(of: diagonal.max() ?? 0) ?? 0
        var v = [0.0, 0.0, 0.0]
        v[first] = 1
        v = v.map { $0 + 0.01 }
        for _ in 0..<40 {
            var w = [0.0, 0.0, 0.0]
            for i in 0..<3 { for j in 0..<3 { w[i] += c[i][j] * v[j] } }
            let norm = (w[0] * w[0] + w[1] * w[1] + w[2] * w[2]).squareRoot()
            guard norm > 0 else { break }
            v = w.map { $0 / norm }
        }
        return Vector3(v[0], v[1], v[2]).normalized
    }

    struct Peak: Hashable {
        var index: Int
        var prominence: Double
    }

    /// Los picos con prominencia (la altura sobre el más alto de sus dos valles) de al menos 40 % de la prominencia
    /// típica de la serie, separados por `minDistance` muestras (gana el más prominente), en orden.
    static func peaks(_ x: [Double], minDistance: Int) -> [Peak] {
        guard x.count >= 3 else { return [] }
        var candidates: [Int] = []
        for i in 1..<(x.count - 1) where x[i] > x[i - 1] && x[i] >= x[i + 1] { candidates.append(i) }
        guard !candidates.isEmpty else { return [] }
        let all = candidates.map { Peak(index: $0, prominence: prominenceOf($0, in: x)) }
        let sorted = all.map(\.prominence).sorted()
        let reference = sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.9))]
        guard reference > 0 else { return [] }
        let kept = all.filter { $0.prominence >= reference * 0.4 }.sorted { $0.prominence > $1.prominence }
        var chosen: [Peak] = []
        for peak in kept where chosen.allSatisfy({ abs($0.index - peak.index) >= minDistance }) { chosen.append(peak) }
        return chosen.sorted { $0.index < $1.index }
    }

    static func prominenceOf(_ i: Int, in x: [Double]) -> Double {
        let height = x[i]
        var leftMin = height
        var j = i - 1
        while j >= 0, x[j] <= height {
            leftMin = min(leftMin, x[j])
            j -= 1
        }
        var rightMin = height
        j = i + 1
        while j < x.count, x[j] <= height {
            rightMin = min(rightMin, x[j])
            j += 1
        }
        return height - max(leftMin, rightMin)
    }
}
