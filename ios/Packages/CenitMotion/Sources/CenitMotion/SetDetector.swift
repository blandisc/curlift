import Foundation

/// Lo que va pasando en el detector.
public enum MotionEvent: Hashable, Sendable {
    /// Empezó una serie (todavía puede descartarse al cerrarla).
    case setStarted(at: TimeInterval)
    /// Terminó una serie: el descanso puede empezar solo.
    case setEnded(DetectedSet)
    /// Hubo movimiento parecido a una serie, pero no pasó las reglas (muy corto, sin ciclos). Para depurar.
    case rejected(start: TimeInterval, end: TimeInterval, reason: RejectReason)
}

public enum RejectReason: String, Hashable, Sendable {
    case tooShort
    case tooFewCycles
    case lowConfidence
    case tooMuchMotion
}

/// El estado del detector en este momento (para la vista de depuración y las pruebas).
public struct DetectorSnapshot: Hashable, Sendable {
    public var time: TimeInterval
    /// Energía lenta normalizada (1 = una rep típica muy suave).
    public var score: Double
    /// Fracción de la energía que es lenta (0 a 1).
    public var slowFraction: Double
    public var isInSet: Bool
}

/// Fin de serie primero: energía lenta en ventanas, fracción lenta (para no confundir caminar), umbrales con
/// histéresis, un tiempo mínimo para empezar y otro para terminar. Corre en vivo, muestra por muestra; al cerrar una
/// serie afina el inicio y el fin sin desfase y cuenta las reps (`RepCounter`) si el ejercicio es de muñeca móvil.
public struct SetDetector: Sendable {
    public private(set) var profile: MotionProfile

    private var slowAcceleration: LowPassFilter3
    private var slowRotation: LowPassFilter3
    private var bandAcceleration: LowPassFilter3
    private var bandRotation: LowPassFilter3
    private var slowEnergy: RunningMean
    private var fastEnergy: RunningMean
    private let hopSamples: Int
    private var sinceHop = 0

    private var buffer: [MotionSample] = []
    private var inSet = false
    private var riseTime: TimeInterval?
    private var strongSince: TimeInterval?
    private var quietSince: TimeInterval?
    private var setStart: TimeInterval = 0
    private var activeScores: [Double] = []
    private var activeFractions: [Double] = []
    public private(set) var snapshot = DetectorSnapshot(time: 0, score: 0, slowFraction: 0, isInSet: false)

    public init(profile: MotionProfile) {
        self.profile = profile
        slowAcceleration = LowPassFilter3(cutoff: profile.slowCutoff, sampleRate: profile.sampleRate)
        slowRotation = LowPassFilter3(cutoff: profile.slowCutoff, sampleRate: profile.sampleRate)
        bandAcceleration = LowPassFilter3(cutoff: profile.fastCutoff, sampleRate: profile.sampleRate)
        bandRotation = LowPassFilter3(cutoff: profile.fastCutoff, sampleRate: profile.sampleRate)
        let windowSamples = Int(profile.window * profile.sampleRate)
        slowEnergy = RunningMean(count: windowSamples)
        fastEnergy = RunningMean(count: windowSamples)
        hopSamples = max(1, Int(profile.hop * profile.sampleRate))
    }

    public var isInSet: Bool { inSet }

    /// Cambia el perfil (otro ejercicio). Solo entre series: a media serie se guarda para la siguiente.
    public mutating func setProfile(_ new: MotionProfile) {
        guard new != profile, !inSet else { return }
        self = SetDetector(profile: new)
    }

    /// Procesa una muestra. Devuelve lo que pasó (casi siempre nada).
    public mutating func process(_ sample: MotionSample) -> [MotionEvent] {
        let aRef = profile.accelerationReference, gRef = profile.rotationReference
        let slowA = slowAcceleration(sample.acceleration)
        let slowG = slowRotation(sample.rotation)
        // "Rápido" es la banda de caminar (de `slowCutoff` a `fastCutoff`): el ruido del sensor, más arriba, no cuenta.
        let fastA = bandAcceleration(sample.acceleration) - slowA
        let fastG = bandRotation(sample.rotation) - slowG
        slowEnergy.add(slowA.squaredMagnitude / (aRef * aRef) + slowG.squaredMagnitude / (gRef * gRef))
        fastEnergy.add(fastA.squaredMagnitude / (aRef * aRef) + fastG.squaredMagnitude / (gRef * gRef))
        buffer.append(sample)
        sinceHop += 1
        guard sinceHop >= hopSamples, slowEnergy.isFull else { return [] }
        sinceHop = 0
        return evaluate(at: sample.time)
    }

    public mutating func process(_ samples: [MotionSample]) -> [MotionEvent] {
        samples.flatMap { process($0) }
    }

    /// Cierra lo que esté abierto (al terminar la sesión o la grabación).
    public mutating func finish() -> [MotionEvent] {
        guard inSet, let last = buffer.last else { return [] }
        return close(at: quietSince ?? last.time)
    }

    // MARK: Privado

    private mutating func evaluate(at t: TimeInterval) -> [MotionEvent] {
        let slow = slowEnergy.mean, fast = fastEnergy.mean
        let score = slow.squareRoot()
        let fraction = slow + fast > 0 ? slow / (slow + fast) : 0
        snapshot = DetectorSnapshot(time: t, score: score, slowFraction: fraction, isInSet: inSet)
        var events: [MotionEvent] = []
        if !inSet {
            if score > profile.endThreshold { riseTime = riseTime ?? t } else { riseTime = nil }
            if score > profile.startThreshold, fraction >= profile.minSlowFraction {
                strongSince = strongSince ?? t
                if let since = strongSince, t - since >= profile.startHold {
                    inSet = true
                    setStart = (riseTime ?? since) - profile.window
                    quietSince = nil
                    activeScores = []
                    activeFractions = []
                    events.append(.setStarted(at: setStart))
                }
            } else {
                strongSince = nil
            }
            // Fuera de serie solo se guardan los últimos segundos (para afinar el inicio).
            let keep = min(t - (profile.startHold + profile.window * 2 + 4), (riseTime ?? t) - profile.window - 2)
            if let first = buffer.first, first.time < keep - 2 { buffer.removeAll { $0.time < keep } }
        } else {
            activeScores.append(score)
            activeFractions.append(fraction)
            let quiet = score < profile.endThreshold || fraction < profile.minSlowFraction * 0.7
            if quiet {
                quietSince = quietSince ?? t
                if let since = quietSince, t - since >= profile.endHold { events += close(at: since) }
            } else {
                quietSince = nil
            }
            if inSet, t - setStart > profile.maxSetDuration { events += close(at: t) }
        }
        snapshot.isInSet = inSet
        return events
    }

    private mutating func close(at coarseEnd: TimeInterval) -> [MotionEvent] {
        inSet = false
        strongSince = nil
        riseTime = nil
        quietSince = nil
        let segment = buffer.filter { $0.time >= setStart - 1 && $0.time <= coarseEnd + 0.5 }
        let (start, end) = refine(segment) ?? (setStart, coarseEnd)
        let samples = segment.filter { $0.time >= start && $0.time <= end }
        let scores = activeScores, fractions = activeFractions
        activeScores = []
        activeFractions = []
        // Lo de antes del cierre ya no sirve: queda lo de después (puede ser el inicio de otra cosa).
        buffer.removeAll { $0.time < coarseEnd }

        guard end - start >= profile.minSetDuration else { return [.rejected(start: start, end: end, reason: .tooShort)] }
        let counted = RepCounter.count(samples, sampleRate: profile.sampleRate, minPeriod: profile.minRepPeriod)
        guard counted.reps >= profile.minCycles else { return [.rejected(start: start, end: end, reason: .tooFewCycles)] }

        let typical = median(scores)
        // Muñeca fija: si la muñeca se movió mucho, no era este ejercicio (tomar agua, cargar discos, caminar).
        if let ceiling = profile.maxTypicalScore, percentile(scores, 0.75) > ceiling {
            return [.rejected(start: start, end: end, reason: .tooMuchMotion)]
        }
        let margin = clamp((typical / profile.startThreshold - 1) / 2)
        let slowness = clamp((mean(fractions) - profile.minSlowFraction) / max(0.01, 1 - profile.minSlowFraction) * 2)
        // Las reps repiten el mismo recorrido; cargar discos o acomodarse, no.
        let consistency = clamp((counted.axisConsistency - 0.5) / 0.4)
        let confidence = 0.3 * margin + 0.2 * slowness + 0.3 * counted.confidence + 0.2 * consistency
        guard confidence >= profile.minConfidence else { return [.rejected(start: start, end: end, reason: .lowConfidence)] }
        let set = DetectedSet(start: start, end: end,
                              estimatedReps: profile.countsReps ? counted.reps : nil,
                              confidence: (confidence * 100).rounded() / 100,
                              repConfidence: profile.countsReps ? counted.confidence : nil,
                              mobility: profile.mobility)
        return [.setEnded(set)]
    }

    /// Inicio y fin finos: donde la energía lenta (sin desfase, en ventana centrada) pasa el umbral de salida.
    private func refine(_ segment: [MotionSample]) -> (TimeInterval, TimeInterval)? {
        guard segment.count > Int(profile.sampleRate) else { return nil }
        let rate = profile.sampleRate, cutoff = profile.slowCutoff
        let aRef = profile.accelerationReference, gRef = profile.rotationReference
        func slow(_ values: [Double]) -> [Double] { LowPassFilter.zeroPhase(values, cutoff: cutoff, sampleRate: rate) }
        let ax = slow(segment.map(\.acceleration.x)), ay = slow(segment.map(\.acceleration.y)), az = slow(segment.map(\.acceleration.z))
        let gx = slow(segment.map(\.rotation.x)), gy = slow(segment.map(\.rotation.y)), gz = slow(segment.map(\.rotation.z))
        let energy = segment.indices.map { i in
            (ax[i] * ax[i] + ay[i] * ay[i] + az[i] * az[i]) / (aRef * aRef) + (gx[i] * gx[i] + gy[i] * gy[i] + gz[i] * gz[i]) / (gRef * gRef)
        }
        // RMS centrado en media ventana.
        let half = max(1, Int(profile.window * rate / 4))
        var prefix = [0.0]
        for e in energy { prefix.append(prefix.last! + e) }
        let rms = energy.indices.map { i -> Double in
            let lo = max(0, i - half), hi = min(energy.count, i + half + 1)
            return ((prefix[hi] - prefix[lo]) / Double(hi - lo)).squareRoot()
        }
        let threshold = profile.endThreshold
        guard let first = rms.firstIndex(where: { $0 > threshold }), let last = rms.lastIndex(where: { $0 > threshold }),
              last > first else { return nil }
        return (segment[first].time, segment[last].time)
    }

    private func median(_ values: [Double]) -> Double { percentile(values, 0.5) }

    private func percentile(_ values: [Double], _ p: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        return sorted[min(sorted.count - 1, Int(Double(sorted.count) * p))]
    }

    private func mean(_ values: [Double]) -> Double { values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count) }
    private func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
}
