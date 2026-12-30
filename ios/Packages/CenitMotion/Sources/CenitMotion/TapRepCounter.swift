import Foundation

/// El contador por ciclos (`RepCounter.Kind.tap`): sigue las reps una por una con un molde sacado de la propia serie,
/// revisa con una regresión pequeña cuáles de esos ciclos son reps y dice qué tan probable es que el número sea exacto.
///
/// Es la traducción fiel de `mide_reloj.cuenta_toque`, y
/// `TapRepCounterParityTests` lo compara serie por serie. Por eso repite también sus redondeos: cambiar un orden de suma
/// o un `round` puede cambiar un conteo. Los números vienen de `Resources/rep-counter.json`.
struct TapRepCounter: Sendable {
    /// Lo congelado (`rep-counter.json`).
    struct Model: Codable, Sendable {
        struct Weights: Codable, Sendable {
            var w: [Double]
            var b: Double
        }

        struct Scaled: Codable, Sendable {
            var mean: [Double]
            var scale: [Double]
            var w: [Double]
            var b: Double
            /// Por debajo de esto, el contador calla.
            var threshold: Double

            func probability(_ x: [Double]) -> Double {
                var z = b
                for i in x.indices { z += (x[i] - mean[i]) / scale[i] * w[i] }
                return 1 / (1 + exp(-z))
            }
        }

        var tracks: Int
        var alpha: Double
        var cycle: Weights
        var confidence: Scaled
        var tapConfidence: Scaled

        static let bundled: Model? = {
            guard let url = Bundle.module.url(forResource: "rep-counter", withExtension: "json"),
                  let data = try? Data(contentsOf: url), let model = try? WatchJSON.decoder().decode(Model.self, from: data),
                  model.cycle.w.count == 22, model.confidence.w.count == 18, model.tapConfidence.w.count == 18 else { return nil }
            return model
        }()
    }

    /// La serie como la halló el detector.
    struct Found: Sendable {
        var start: TimeInterval
        var end: TimeInterval
        /// La última lectura recibida al cerrarla: hasta ahí hay movimiento.
        var closedAt: TimeInterval
        /// Lo que dio el contador de siempre (0 si no contó).
        var legacyReps: Int
        /// La confianza del detector, ya redondeada.
        var confidence: Double
    }

    /// Cuánto se mira antes de la serie: el detector suele empezar tarde.
    static let lookback: TimeInterval = 30

    let model: Model

    /// Cuenta una serie. `samples` son las lecturas que se tengan, de `lookback` antes de la serie a `found.closedAt`;
    /// `previousEnd`, el final de la última serie reportada. Nil si no hay gravedad, si no llegan a 50 Hz o si no hay ciclos.
    func count(_ samples: [MotionSample], found: Found, previousEnd: TimeInterval?, closedByTap: Bool) -> TapRepCount? {
        guard let details = details(samples, found: found, previousEnd: previousEnd) else { return nil }
        let scale = closedByTap ? model.tapConfidence : model.confidence
        let confidence = scale.probability(details.features)
        return TapRepCount(reps: details.count.reps, confidence: confidence,
                           proposes: confidence >= scale.threshold && details.count.reps > 0, closedByTap: closedByTap)
    }

    /// Todas las etapas de una serie, para poder compararlas por separado.
    struct Details {
        var analysis: Analysis
        var count: Count
        var rule: Int?
        var phase: Int?
        var peaksA: Int?
        var peaksB: Int?
        var features: [Double]
    }

    func details(_ samples: [MotionSample], found: Found, previousEnd: TimeInterval?) -> Details? {
        guard let window = Window(samples, found: found, limit: previousEnd.map { $0 + 0.5 }) else { return nil }
        let analysis = Analysis(window)
        guard let count = count(analysis, tracks: model.tracks, alpha: model.alpha) else { return nil }
        let rule = self.count(analysis, tracks: 1, alpha: nil)?.rule
        let phase = analysis.phase.count > 1 ? Int(analysis.phase[1].rounded(.toNearestOrEven)) : nil
        var peaksA: Int?, peaksB: Int?
        if let row = Row(analysis, name: .whole, rank: 0) {
            let a = row.cycles[row.first].start, b = row.cycles[row.last].start + row.cycles[row.last].length
            let period = row.candidate.period
            func peaks(margin: Double) -> Int {
                let from = max(analysis.origin, a - margin * period), to = min(found.closedAt, b + margin * period)
                return RepCounter.count(samples.filter { $0.time >= from && $0.time <= to }, sampleRate: 50,
                                        minPeriod: 0.6 * period, trimsEdges: false).reps
            }
            peaksA = peaks(margin: 0.25)
            peaksB = peaks(margin: 0.5)
        }
        let n = count.reps, period = count.candidate.period
        func same(_ other: Int?) -> Double { other == n ? 1 : 0 }
        let firstStart = count.marks.first?.start ?? found.start
        let lastEnd = count.marks.last.map { $0.start + $0.length } ?? found.end
        let features: [Double] = [
            count.sure, count.margin, same(rule), same(found.legacyReps), abs(n - found.legacyReps) == 1 ? 1 : 0, same(phase),
            same(peaksA), same(peaksB), Double(count.votes.filter { $0 == n }.count) / Double(count.votes.count),
            count.candidate.correlation, count.likeness, count.doubtful > 0 ? 1 : 0, count.weak > 0 ? 1 : 0, min(period, 8),
            min(max((found.closedAt - lastEnd) / period, 0), 6), min(max((firstStart - analysis.origin) / period, 0), 12),
            found.confidence, count.candidate.name == .whole ? 0 : 1,
        ]
        return Details(analysis: analysis, count: count, rule: rule, phase: phase, peaksA: peaksA, peaksB: peaksB, features: features)
    }
}

// MARK: - La ventana y el periodo

extension TapRepCounter {
    /// Canales: giro, aceleración y gravedad (tres ejes cada uno).
    static let channels = 9
    /// Se analiza a 25 lecturas por segundo.
    static let rate = 25.0
    /// El ruido de cada canal, ya en sus unidades.
    static let floorNoise: [Double] = [0.12, 0.12, 0.12, 0.24, 0.24, 0.24, 0.12, 0.12, 0.12]

    /// Las nueve señales alrededor de la serie: suavizadas a 4 Hz, a 25 lecturas por segundo y en unidades comparables.
    struct Window {
        /// Fila por lectura, `channels` por fila.
        var x: [Double]
        var n: Int
        var t0: Double
        /// La serie como la halló el detector.
        var i0: Int
        var i1: Int

        init?(_ samples: [MotionSample], found: Found, limit: TimeInterval?) {
            guard let first = samples.first else { return nil }
            let from = max(first.time, found.start - TapRepCounter.lookback, limit ?? -.infinity)
            let used = samples.filter { $0.time >= from && $0.time <= found.closedAt }
            guard used.count >= 8, used.allSatisfy({ $0.gravity != nil }) else { return nil }
            let channels = TapRepCounter.channels
            let kept = (used.count + 1) / 2
            var x = [Double](repeating: 0, count: kept * channels)
            for c in 0..<channels {
                let raw = used.map { sample -> Double in
                    let g = sample.gravity ?? .zero
                    return switch c {
                    case 0: sample.rotation.x / 0.5
                    case 1: sample.rotation.y / 0.5
                    case 2: sample.rotation.z / 0.5
                    case 3: sample.acceleration.x / 0.05
                    case 4: sample.acceleration.y / 0.05
                    case 5: sample.acceleration.z / 0.05
                    case 6: g.x / 0.1
                    case 7: g.y / 0.1
                    default: g.z / 0.1
                    }
                }
                let smooth = LowPassFilter.zeroPhase(raw, cutoff: 4, sampleRate: 50)
                for i in 0..<kept { x[i * channels + c] = smooth[2 * i] }
            }
            self.x = x
            n = kept
            t0 = used[0].time
            let times = stride(from: 0, to: used.count, by: 2).map { used[$0].time }
            i0 = times.firstIndex { $0 >= found.start } ?? kept
            i1 = max(i0 + 1, times.firstIndex { $0 >= found.end } ?? kept)
        }

        func time(_ position: Double) -> Double { t0 + position / TapRepCounter.rate }

        /// Un canal, filtrado.
        func lowPassed(_ cutoff: Double) -> [Double] {
            var out = [Double](repeating: 0, count: x.count)
            for c in 0..<channels {
                let smooth = LowPassFilter.zeroPhase((0..<n).map { x[$0 * channels + c] }, cutoff: cutoff, sampleRate: rate)
                for i in 0..<n { out[i * channels + c] = smooth[i] }
            }
            return out
        }
    }

    /// El periodo de la autocorrelación y sus parientes, por si se equivocó de armónico.
    enum PeriodName: String { case whole = "T", half = "T/2", third = "T/3", double = "2T" }

    struct Period {
        var name: PeriodName
        /// En segundos, sin redondear.
        var value: Double
        var correlation: Double
    }

    /// Cada cuánto se repite el movimiento en el corazón de la serie: el retraso más corto que queda cerca del mejor.
    static func periods(_ v: Window) -> [Period] {
        guard v.i1 <= v.n, v.i0 < v.i1 else { return [] }
        let n = v.i1 - v.i0
        let k0 = Int((0.7 * rate).rounded(.up)), k1 = min(Int(8 * rate), n / 2)
        guard k1 - k0 >= 3 else { return [] }
        let slow = v.lowPassed(0.1)
        var weights = [Double](repeating: 0, count: channels), deviations = weights
        var correlations = [[Double]](repeating: [], count: channels)
        for c in 0..<channels {
            let y = (v.i0..<v.i1).map { v.x[$0 * channels + c] - slow[$0 * channels + c] }
            let mean = y.reduce(0, +) / Double(n)
            deviations[c] = (y.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(n)).squareRoot()
            weights[c] = min(max((deviations[c] - floorNoise[c]) / (2 * floorNoise[c]), 0), 1)
            var energy = [0.0]
            for value in y { energy.append(energy[energy.count - 1] + value * value) }
            correlations[c] = (k0 - 1...k1 + 1).map { k in
                var sum = 0.0
                for i in 0..<(n - k) { sum += y[i] * y[i + k] }
                return sum / max((energy[n - k] * (energy[n] - energy[k])).squareRoot(), 1e-12)
            }
        }
        if !(weights.reduce(0, +) > 0) {
            let top = deviations.max() ?? 0
            weights = deviations.map { $0 >= top ? 1 : 0 }
        }
        let total = weights.reduce(0, +)
        let curve = (0..<(k1 - k0 + 3)).map { q in
            (0..<channels).reduce(0.0) { $0 + correlations[$1][q] * weights[$1] } / total
        }
        var maxima: [(position: Double, height: Double)] = []
        for q in 1..<(curve.count - 1) where curve[q] > curve[q - 1] && curve[q] >= curve[q + 1] {
            let a = curve[q - 1], b = curve[q], c = curve[q + 1]
            let bend = a - 2 * b + c
            maxima.append((Double(q) + (bend != 0 ? 0.5 * (a - c) / bend : 0), b))
        }
        guard let best = maxima.map(\.height).max(), let chosen = maxima.first(where: { $0.height >= best - 0.12 }) else { return [] }
        let base = Double(k0 - 1)
        let period = (base + chosen.position) / rate
        var out = [Period(name: .whole, value: period, correlation: chosen.height)]
        for (name, times) in [(PeriodName.half, 0.5), (.third, 1.0 / 3), (.double, 2.0)] {
            var near: (position: Double, height: Double)?
            for m in maxima where abs((base + m.position) / rate - period * times) <= 0.18 * period * times {
                if near.map({ m.height > $0.height }) ?? true { near = m }
            }
            if let near { out.append(Period(name: name, value: (base + near.position) / rate, correlation: near.height)) }
        }
        return out
    }
}

// MARK: - El seguimiento de ciclos

extension TapRepCounter {
    /// Puntos por canal de un ciclo remuestreado.
    static let points = 32
    static let size = points * channels
    /// Dónde se toma el primer ciclo (parte de la serie, corrimiento dentro del ciclo).
    static let seeds: [(at: Double, shift: Double)] = [(0.5, 0), (0.5, 0.5), (0.3, 0), (0.3, 0.5), (0.7, 0), (0.7, 0.5)]

    /// Los movimientos que prueba cada ciclo contra el anterior: (hueco, estirón, castigo). Entre dos casi iguales, gana el
    /// que menos mueve.
    static let moves: [(gap: Double, stretch: Double, cost: Double)] = {
        let gaps: [Double] = [-0.15, -0.08, 0, 0.08, 0.15, 0.25]
        let stretches: [Double] = [0.8, 0.9, 1, 1.1, 1.25]
        var all: [(gap: Double, stretch: Double, cost: Double)] = []
        for gap in gaps {
            let gapCost: Double = 0.01 * abs(gap) / 0.08
            for stretch in stretches {
                let stretchCost: Double = 0.01 * abs(stretch - 1) / 0.1
                all.append((gap, stretch, gapCost + stretchCost))
            }
        }
        return all
    }()

    struct RawCycle {
        var start: Double
        var length: Double
        var likeness: Double
        var size: Double
    }

    struct Track {
        var cycles: [RawCycle]
        var seed: Int
        var mold: [Double]
        /// Si el inicio de la semilla quedó recortado a 0 (Python lo redondea entonces de otra forma).
        var seedClipped: Bool
    }

    /// El trozo [start, start + length) de la ventana llevado a `count` puntos por canal y sin su media.
    static func piece(_ x: UnsafePointer<Double>, _ n: Int, start: Double, length: Double, count: Int, into out: UnsafeMutablePointer<Double>) {
        let top = Double(n) - 1.001
        var means = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
        withUnsafeMutableBytes(of: &means) { raw in
            let mean = raw.bindMemory(to: Double.self)
            for m in 0..<count {
                let position = min(max(start + length * ((Double(m) + 0.5) / Double(count)), 0), top)
                let k = position.rounded(.down)
                let fraction = position - k, rest = 1 - fraction
                let a = x + Int(k) * channels, b = a + channels, row = out + m * channels
                for c in 0..<channels {
                    let value = a[c] * rest + b[c] * fraction
                    row[c] = value
                    mean[c] += value
                }
            }
            for c in 0..<channels { mean[c] /= Double(count) }
            for m in 0..<count { for c in 0..<channels { out[m * channels + c] -= mean[c] } }
        }
    }

    static func energy(_ u: UnsafePointer<Double>, _ count: Int) -> Double {
        var sum = 0.0
        for i in 0..<count { sum += u[i] * u[i] }
        return sum
    }

    /// Sigue el molde ciclo por ciclo desde `from`, hacia adelante o hacia atrás. Para tras tres ciclos seguidos que no se
    /// parecen o al llegar a la orilla.
    private static func follow(_ x: UnsafePointer<Double>, _ n: Int, mold: [Double], from: Double, forward: Bool,
                               base: Double) -> [RawCycle] {
        let moldEnergy = energy(mold, size)
        let norm = moldEnergy > 0 ? moldEnergy.squareRoot() : 1
        var out: [RawCycle] = [], bad = 0, position = from, length = base
        return mold.withUnsafeBufferPointer { mold in withUnsafeTemporaryAllocation(of: Double.self, capacity: size) { buffer in
            let u = buffer.baseAddress!, mold = mold.baseAddress!
            while out.count < 400 {
                var best: RawCycle?, bestScore = -Double.infinity
                for move in moves {
                    let e = min(max(move.stretch * length, 0.55 * base), 1.8 * base), d = move.gap * length
                    let start = forward ? position + d : position - d - e
                    guard start >= 0, start + e <= Double(n - 1) else { continue }
                    piece(x, n, start: start, length: e, count: points, into: u)
                    var cross = 0.0, own = 0.0
                    for i in 0..<size {
                        cross += u[i] * mold[i]
                        own += u[i] * u[i]
                    }
                    let likeness = 2 * cross / max(own + moldEnergy, 1e-12)
                    if likeness - move.cost > bestScore {
                        bestScore = likeness - move.cost
                        best = RawCycle(start: start, length: e, likeness: likeness, size: own.squareRoot() / norm)
                    }
                }
                guard let best else { break }
                out.append(best)
                bad = best.likeness < 0.3 ? bad + 1 : 0
                if bad >= 3 { break }
                position = forward ? best.start + best.length : best.start
                if best.likeness >= 0.5 { length = min(max(0.5 * length + 0.5 * best.length, 0.6 * base), 1.7 * base) }
            }
            return out
        } }
    }

    /// Los ciclos de la ventana, seguidos desde un ciclo semilla dentro de la serie. La primera vuelta saca el molde
    /// definitivo (el promedio de los que se parecen a la semilla); la segunda sigue con él.
    static func track(_ v: Window, period: Double, seed: (at: Double, shift: Double)) -> Track? {
        let base = period * rate
        var s0 = Double(v.i0) + seed.at * Double(v.i1 - v.i0) + (seed.shift - 0.5) * base
        var clipped = s0 < 0
        if clipped { s0 = 0 }
        let top = Double(v.n) - 1.001 - base
        if top < s0 {
            s0 = top
            clipped = false
        }
        guard s0 >= 0 else { return nil }
        return v.x.withUnsafeBufferPointer { buffer in
            let x = buffer.baseAddress!
            var own = [Double](repeating: 0, count: size)
            piece(x, v.n, start: s0, length: base, count: points, into: &own)
            let ownEnergy = energy(own, size)
            var mold = own
            var cycles: [RawCycle] = [], seedIndex = 0
            for round in 0..<2 {
                let ahead = follow(x, v.n, mold: mold, from: s0 + base, forward: true, base: base)
                let behind = follow(x, v.n, mold: mold, from: s0, forward: false, base: base)
                let moldEnergy = energy(mold, size)
                var cross = 0.0
                for i in 0..<size { cross += own[i] * mold[i] }
                let middle = RawCycle(start: s0, length: base, likeness: 2 * cross / max(ownEnergy + moldEnergy, 1e-12),
                                      size: ownEnergy.squareRoot() / (moldEnergy > 0 ? moldEnergy.squareRoot() : 1))
                cycles = behind.reversed() + [middle] + ahead
                seedIndex = behind.count
                guard round == 0 else { break }
                let good = cycles.filter {
                    $0.likeness >= 0.6 && $0.start >= Double(v.i0) - 0.5 * base && $0.start + $0.length <= Double(v.i1) + 0.5 * base
                }
                guard good.count >= 3 else { break }
                var sum = [Double](repeating: 0, count: size), one = sum
                for g in good {
                    piece(x, v.n, start: g.start, length: g.length, count: points, into: &one)
                    for i in 0..<size { sum[i] += one[i] }
                }
                mold = sum.map { $0 / Double(good.count) }
            }
            return Track(cycles: cycles, seed: seedIndex, mold: mold, seedClipped: clipped)
        }
    }

    /// Cuántos ciclos seguidos alrededor de la semilla cuentan: hacia cada lado, hasta donde la suma de lo que se parecen
    /// por encima de 0.6 es mayor. Un ciclo flojo entre dos buenos se queda.
    static func block(_ likeness: [Double], seed: Int) -> (first: Int, last: Int, points: Double) {
        let g = likeness.map { $0 - 0.6 }
        func reach(_ values: [Double]) -> Int {
            var sum = 0.0, best = 0.0, count = 0
            for (i, value) in values.enumerated() {
                sum += value
                if sum > best { (best, count) = (sum, i + 1) }
            }
            return count
        }
        let last = seed + reach(Array(g[(seed + 1)...])), first = seed - reach(g[..<seed].reversed())
        return (first, last, pairwiseSum(g[first...last]))
    }
}

// MARK: - Lo que se sabe de cada ciclo

extension TapRepCounter {
    /// Un ciclo con sus datos ya redondeados, como los guarda el estudio.
    struct Cycle {
        var start: Double
        var length: Double
        var likeness: Double
        var size: Double
        /// El parecido de 8 medias ventanas: la k empieza en k/8 del ciclo y dura medio ciclo. −1 si se sale de lo grabado.
        var halves: [Double]
        /// El parecido del giro, de la aceleración y de la gravedad.
        var groups: [Double]
        /// Cuánto cambió la postura contra los ciclos buenos.
        var posture: Double
    }

    struct DescribedTrack {
        var cycles: [Cycle]
        var first: Int
        var last: Int
        var points: Double
        var seed: Int
    }

    struct Candidate {
        var name: PeriodName
        var period: Double
        var correlation: Double
        var tracks: [DescribedTrack]
    }

    struct Analysis {
        /// El comienzo de lo que se miró, redondeado.
        var origin: Double
        var candidates: [Candidate] = []
        /// Vueltas de la fase, una por umbral de amplitud (0.4 y 0.5).
        var phase: [Double] = []

        init(_ v: Window) {
            origin = pythonRound(v.t0, 2)
            for period in TapRepCounter.periods(v) {
                let tracks = TapRepCounter.seeds.compactMap { seed in
                    TapRepCounter.track(v, period: period.value, seed: seed).map { TapRepCounter.describe(v, $0) }
                }
                candidates.append(Candidate(name: period.name, period: numpyRound(period.value, 3),
                                            correlation: pythonRound(period.correlation, 3), tracks: tracks))
            }
            if let first = candidates.first { phase = TapRepCounter.phaseTurns(v, period: first.period).map { pythonRound($0, 2) } }
        }
    }

    static func describe(_ v: Window, _ track: Track) -> DescribedTrack {
        let postures = track.cycles.map { g -> (Double, Double, Double) in
            let a = Int(max(0, g.start.rounded(.toNearestOrEven)))
            let b = min(v.n, Int((g.start + g.length).rounded(.toNearestOrEven)))
            guard b > a else {
                let i = min(a, v.n - 1) * channels
                return (v.x[i + 6], v.x[i + 7], v.x[i + 8])
            }
            var sum = (0.0, 0.0, 0.0)
            for i in a..<b {
                sum.0 += v.x[i * channels + 6]
                sum.1 += v.x[i * channels + 7]
                sum.2 += v.x[i * channels + 8]
            }
            let n = Double(b - a)
            return (sum.0 / n, sum.1 / n, sum.2 / n)
        }
        var good = zip(postures, track.cycles).filter { $0.1.likeness >= 0.6 }.map(\.0)
        if good.isEmpty { good = postures }
        let center = (median(good.map(\.0)), median(good.map(\.1)), median(good.map(\.2)))
        var u = [Double](repeating: 0, count: size)
        let cycles = track.cycles.indices.map { i -> Cycle in
            let g = track.cycles[i], isSeed = i == track.seed
            v.x.withUnsafeBufferPointer { piece($0.baseAddress!, v.n, start: g.start, length: g.length, count: points, into: &u) }
            let groups = [0, 3, 6].map { a -> Double in
                var cross = 0.0, own = 0.0, other = 0.0
                for m in 0..<points {
                    for c in a..<(a + 3) {
                        let p = u[m * channels + c], q = track.mold[m * channels + c]
                        cross += p * q
                        own += p * p
                        other += q * q
                    }
                }
                return pythonRound(2 * cross / max(own + other, 1e-12), 2)
            }
            let d = (postures[i].0 - center.0, postures[i].1 - center.1, postures[i].2 - center.2)
            // En Python el ciclo semilla trae números de numpy, que redondean distinto en los casi empates.
            let start = v.time(g.start), length = g.length / rate
            return Cycle(start: isSeed && !track.seedClipped ? numpyRound(start, 2) : pythonRound(start, 2),
                         length: isSeed ? numpyRound(length, 2) : pythonRound(length, 2),
                         likeness: pythonRound(g.likeness, 3), size: pythonRound(g.size, 2),
                         halves: halves(v, mold: track.mold, g), groups: groups,
                         posture: pythonRound((d.0 * d.0 + d.1 * d.1 + d.2 * d.2).squareRoot(), 2))
        }
        let block = block(cycles.map(\.likeness), seed: track.seed)
        return DescribedTrack(cycles: cycles, first: block.first, last: block.last, points: block.points, seed: track.seed)
    }

    private static func halves(_ v: Window, mold: [Double], _ g: RawCycle) -> [Double] {
        let half = points / 2
        var u = [Double](repeating: 0, count: half * channels), m = u
        return (0..<8).map { k in
            let start = g.start + g.length * Double(k) / 8, length = g.length / 2
            let first = start + length * (0.5 / Double(half)), last = start + length * ((Double(half - 1) + 0.5) / Double(half))
            if first < 0 || last > Double(v.n - 1) { return -1 }
            v.x.withUnsafeBufferPointer { piece($0.baseAddress!, v.n, start: start, length: length, count: half, into: &u) }
            for c in 0..<channels {
                var mean = 0.0
                for i in 0..<half {
                    m[i * channels + c] = mold[(k * (points / 8) + i) % points * channels + c]
                    mean += m[i * channels + c]
                }
                mean /= Double(half)
                for i in 0..<half { m[i * channels + c] -= mean }
            }
            var cross = 0.0
            for i in u.indices { cross += u[i] * m[i] }
            return pythonRound(2 * cross / max(energy(u, u.count) + energy(m, m.count), 1e-12), 2)
        }
    }
}

// MARK: - La fase

extension TapRepCounter {
    /// Las vueltas que da la fase del movimiento que se repite una vez por periodo, mientras su amplitud está entre una
    /// fracción (0.4 y 0.5) y el triple de la que tiene dentro de la serie.
    static func phaseTurns(_ v: Window, period: Double) -> [Double] {
        let thresholds = [0.4, 0.5]
        guard v.i1 - v.i0 >= 8 else { return thresholds.map { _ in 0 } }
        let n = v.n
        let fast = v.lowPassed(1.5 / period), slow = v.lowPassed(0.6 / period)
        let band = zip(fast, slow).map { $0 - $1 }
        guard let w = fundamental(band, v.i0, v.i1, period: period) else { return thresholds.map { _ in 0 } }
        let signal = (0..<n).map { i in (0..<channels).reduce(0.0) { $0 + band[i * channels + $1] * w[$1] } }
        let shifted = hilbert(signal)
        let amplitude = zip(signal, shifted).map { ($0 * $0 + $1 * $1).squareRoot() }
        var phase = zip(signal, shifted).map { atan2($1, $0) }
        var correction = 0.0
        let wrapped = phase
        for i in 1..<n {
            let step = wrapped[i] - wrapped[i - 1]
            if abs(step) >= .pi {
                var turned = (step + .pi).truncatingRemainder(dividingBy: 2 * .pi)
                if turned < 0 { turned += 2 * .pi }
                turned -= .pi
                if turned == -.pi, step > 0 { turned = .pi }
                correction += turned - step
            }
            phase[i] = wrapped[i] + correction
        }
        let base = median(Array(amplitude[v.i0..<min(v.i1, n)]))
        let gap = Int(0.5 * period * rate)
        var center = (v.i0 + v.i1) / 2
        return thresholds.map { threshold in
            var inside = amplitude.map { $0 >= threshold * base && $0 <= 3 * base }
            let changes = (0..<(n - 1)).filter { inside[$0] != inside[$0 + 1] }
            // Un bajón de menos de medio ciclo no corta la serie.
            for (a, b) in zip(changes, changes.dropFirst()) where !inside[a + 1] && b - a <= gap {
                for i in (a + 1)...b { inside[i] = true }
            }
            if !inside[center] {
                guard let near = (v.i0..<min(v.i1, n)).filter({ inside[$0] }).min(by: { abs($0 - center) < abs($1 - center) }) else { return 0 }
                center = near
            }
            var a = center, b = center
            while a > 0, inside[a - 1] { a -= 1 }
            while b < n - 1, inside[b + 1] { b += 1 }
            return abs(phase[b] - phase[a]) / (2 * .pi)
        }
    }

    /// La combinación de canales que más se repite cada periodo y menos cada medio periodo (el vector propio mayor de un
    /// problema generalizado: Cholesky y después Jacobi).
    private static func fundamental(_ band: [Double], _ i0: Int, _ i1: Int, period: Double) -> [Double]? {
        let c = channels, n = i1 - i0
        func crossed(_ k: Int) -> [[Double]] {
            var m = [[Double]](repeating: [Double](repeating: 0, count: c), count: c)
            for t in i0..<(i1 - k) {
                for i in 0..<c { for j in 0..<c { m[i][j] += band[t * c + i] * band[(t + k) * c + j] } }
            }
            let over = Double(max(1, n - k))
            return (0..<c).map { i in (0..<c).map { j in 0.5 * (m[i][j] / over + m[j][i] / over) } }
        }
        let k = min(max(2, Int((period * rate).rounded(.toNearestOrEven))), n - 2)
        let whole = crossed(k), half = crossed(max(1, k / 2))
        var own = crossed(0)
        for i in 0..<c { own[i][i] += floorNoise[i] * floorNoise[i] }
        var l = [[Double]](repeating: [Double](repeating: 0, count: c), count: c)
        for i in 0..<c {
            for j in 0...i {
                let sum = own[i][j] - (0..<j).reduce(0.0) { $0 + l[i][$1] * l[j][$1] }
                if i == j {
                    guard sum > 0 else { return nil }
                    l[i][i] = sum.squareRoot()
                } else {
                    l[i][j] = sum / l[j][j]
                }
            }
        }
        // A = L⁻¹ (C_T − C_T/2) L⁻ᵀ
        var a = (0..<c).map { i in (0..<c).map { whole[i][$0] - half[i][$0] } }
        for _ in 0..<2 {
            for column in 0..<c {
                for i in 0..<c {
                    a[i][column] = (a[i][column] - (0..<i).reduce(0.0) { $0 + l[i][$1] * a[$1][column] }) / l[i][i]
                }
            }
            a = (0..<c).map { i in (0..<c).map { a[$0][i] } }
        }
        var vectors = (0..<c).map { i in (0..<c).map { $0 == i ? 1.0 : 0.0 } }
        for _ in 0..<60 {
            var off = 0.0, on = 0.0
            for i in 0..<c {
                on += a[i][i] * a[i][i]
                for j in 0..<i { off += a[i][j] * a[i][j] }
            }
            if off <= 1e-30 * on || off == 0 { break }
            for p in 0..<(c - 1) {
                for q in (p + 1)..<c where a[p][q] != 0 {
                    let theta = (a[q][q] - a[p][p]) / (2 * a[p][q])
                    let t = (theta >= 0 ? 1.0 : -1.0) / (abs(theta) + (theta * theta + 1).squareRoot())
                    let cosine = 1 / (t * t + 1).squareRoot(), sine = t * cosine
                    for i in 0..<c {
                        let x = a[i][p], y = a[i][q]
                        a[i][p] = cosine * x - sine * y
                        a[i][q] = sine * x + cosine * y
                    }
                    for i in 0..<c {
                        let x = a[p][i], y = a[q][i]
                        a[p][i] = cosine * x - sine * y
                        a[q][i] = sine * x + cosine * y
                    }
                    for i in 0..<c {
                        let x = vectors[i][p], y = vectors[i][q]
                        vectors[i][p] = cosine * x - sine * y
                        vectors[i][q] = sine * x + cosine * y
                    }
                }
            }
        }
        let top = (0..<c).max { a[$0][$0] < a[$1][$1] } ?? 0
        var w = (0..<c).map { vectors[$0][top] }
        for i in stride(from: c - 1, through: 0, by: -1) {
            w[i] = (w[i] - ((i + 1)..<c).reduce(0.0) { $0 + l[$1][i] * w[$1] }) / l[i][i]
        }
        return w
    }

    /// La parte imaginaria de la señal analítica (`scipy.signal.hilbert`), con el núcleo de su FFT del mismo largo.
    static func hilbert(_ x: [Double]) -> [Double] {
        let n = x.count
        guard n > 2 else { return x.map { _ in 0 } }
        var out = [Double](repeating: 0, count: n)
        // El núcleo es impar: h[n − m] = −h[m]. Con n par solo cuentan los retrasos impares.
        for m in 1...((n - 1) / 2) {
            let angle = Double.pi * Double(m) / Double(n)
            let h: Double
            if n % 2 == 0 {
                if m % 2 == 0 { continue }
                h = 2 / Double(n) / tan(angle)
            } else {
                h = (cos(angle) - (m % 2 == 0 ? 1 : -1)) / sin(angle) / Double(n)
            }
            x.withUnsafeBufferPointer { x in
                out.withUnsafeMutableBufferPointer { out in
                    for i in 0..<m { out[i] += h * (x[i - m + n] - x[i + m]) }
                    for i in m..<(n - m) { out[i] += h * (x[i - m] - x[i + m]) }
                    for i in (n - m)..<n { out[i] += h * (x[i - m] - x[i + m - n]) }
                }
            }
        }
        return out
    }
}

// MARK: - El conteo

extension TapRepCounter {
    /// Una pista lista para contar: sus ciclos, el bloque de la regla y los datos de cada ciclo cercano.
    struct Row {
        var cycles: [Cycle]
        var candidate: Candidate
        var first: Int
        var last: Int
        var points: Double
        var weak: Int
        /// Cuántos cuenta la regla del molde.
        var rule: Int
        /// Los ciclos con datos: tres de cada lado del bloque.
        var near: Range<Int>
        var seed: Int

        init?(_ analysis: Analysis, name: PeriodName, rank: Int) {
            guard let candidate = analysis.candidates.first(where: { $0.name == name }), candidate.tracks.count > rank else { return nil }
            // De más a menos puntos; entre iguales, el orden de las semillas.
            let order = candidate.tracks.indices.sorted {
                let a = candidate.tracks[$0].points, b = candidate.tracks[$1].points
                return a != b ? a > b : $0 < $1
            }
            let track = candidate.tracks[order[rank]]
            self.candidate = candidate
            cycles = track.cycles
            first = track.first
            last = track.last
            points = track.points
            seed = track.seed
            weak = track.last - track.first > 1 ? ((track.first + 1)..<track.last).filter { track.cycles[$0].likeness < 0.5 }.count : 0
            rule = track.last - track.first + 1 - weak
            near = max(0, track.first - 3)..<min(track.cycles.count, track.last + 4)
        }

        /// Los 22 datos de un ciclo.
        func features(_ q: Int) -> [Double] {
            let g = cycles[q], side = q < seed ? -1.0 : q > seed ? 1.0 : 0.0
            let inner = side < 0 ? q + 1 : side > 0 ? q - 1 : q, outer = side < 0 ? q - 1 : side > 0 ? q + 1 : q
            func likeness(_ k: Int) -> Double { cycles.indices.contains(k) ? cycles[k].likeness : -1 }
            var gap = 0.0
            if side < 0, q + 1 < cycles.count { gap = (cycles[q + 1].start - (g.start + g.length)) / candidate.period }
            if side > 0, q >= 1 { gap = (g.start - (cycles[q - 1].start + cycles[q - 1].length)) / candidate.period }
            let nearest = Array(g.halves[0..<5])
            return [g.likeness, min(g.size, 5), g.length / candidate.period, g.groups[0], g.groups[1], g.groups[2],
                    min(g.posture, 25), side, likeness(inner), likeness(outer), gap, first <= q && q <= last ? 1 : 0,
                    candidate.period, candidate.correlation] + (side < 0 ? nearest.reversed() : nearest) + g.halves[5...]
        }
    }

    struct Count {
        var reps: Int
        /// Qué tan seguras quedaron las orillas (el producto de los cuatro ciclos que las deciden).
        var sure: Double
        /// Lo mismo para la menos segura.
        var margin: Double
        var doubtful: Int
        var weak: Int
        var marks: [(start: Double, length: Double)]
        var likeness: Double
        var candidate: Candidate
        var rule: Int
        var votes: [Int] = []
    }

    /// Con `alpha`, la mitad o el tercio del periodo si con ese el bloque junta más de `alpha` veces los puntos.
    func chosenPeriod(_ analysis: Analysis, alpha: Double?) -> PeriodName {
        guard let alpha else { return .whole }
        var best: (points: Double, name: PeriodName)?
        for name in [PeriodName.whole, .half, .third] {
            guard let row = Row(analysis, name: name, rank: 0) else { continue }
            let points = row.points / (name == .whole ? 1 : alpha)
            if best.map({ points > $0.points }) ?? true { best = (points, name) }
        }
        return best?.name ?? .whole
    }

    func count(_ analysis: Analysis, tracks: Int, alpha: Double?) -> Count? {
        let name = chosenPeriod(analysis, alpha: alpha)
        var best: Count?, votes: [Int] = []
        for rank in 0..<tracks {
            guard let row = Row(analysis, name: name, rank: rank), rank == 0 || row.points > 0 else { continue }
            let counted = count(row)
            votes.append(counted.reps)
            if best.map({ counted.sure > $0.sure }) ?? true { best = counted }
        }
        best?.votes = votes
        return best
    }

    /// Recorre las orillas del bloque hacia dentro mientras el ciclo no sea rep y hacia fuera mientras lo sea.
    func count(_ row: Row) -> Count {
        let near = row.near
        let p = near.map { q -> Double in
            var z = model.cycle.b
            for (x, w) in zip(row.features(q), model.cycle.w) { z += x * w }
            return 1 / (1 + exp(-z))
        }
        func chance(_ q: Int) -> Double { p[q - near.lowerBound] }
        var low = row.first, high = row.last
        while low < high, chance(low) < 0.5 { low += 1 }
        while high > low, chance(high) < 0.5 { high -= 1 }
        if low == row.first { while near.contains(low - 1), chance(low - 1) >= 0.5 { low -= 1 } }
        if high == row.last { while near.contains(high + 1), chance(high + 1) >= 0.5 { high += 1 } }
        let counted = (low...high).filter { chance($0) >= 0.5 }
        var sure = 1.0, margins: [Double] = []
        for (q, isRep) in [(low - 1, false), (low, true), (high, true), (high + 1, false)] where near.contains(q) {
            sure *= isRep ? chance(q) : 1 - chance(q)
            margins.append(abs(chance(q) - 0.5))
        }
        let doubtful = high - low > 1 ? ((low + 1)..<high).filter { abs(chance($0) - 0.5) < 0.2 }.count : 0
        return Count(reps: counted.count, sure: sure, margin: margins.min() ?? 0, doubtful: doubtful, weak: row.weak,
                     marks: counted.map { (row.cycles[$0].start, row.cycles[$0].length) },
                     likeness: counted.isEmpty ? 0 : counted.reduce(0) { $0 + row.cycles[$1].likeness } / Double(counted.count),
                     candidate: row.candidate, rule: row.rule)
    }
}

// MARK: - Los números, como los hace Python

extension TapRepCounter {
    /// `round(x, d)` de Python: el decimal más cercano al valor exacto del número.
    static func pythonRound(_ x: Double, _ digits: Int) -> Double {
        let scale = digits == 3 ? 1000.0 : 100.0, y = x * scale, whole = y.rounded(.toNearestOrEven)
        // Lejos de un empate da lo mismo que multiplicar; cerca, hay que mirar el valor exacto.
        if abs(abs(y - whole) - 0.5) > 1e-6 { return whole / scale }
        return Double(String(format: "%.\(digits)f", x)) ?? whole / scale
    }

    /// `numpy.round`: multiplica, redondea al par y divide.
    static func numpyRound(_ x: Double, _ digits: Int) -> Double {
        let scale = digits == 3 ? 1000.0 : 100.0
        return (x * scale).rounded(.toNearestOrEven) / scale
    }

    /// La suma de numpy: con 8 números o más, en ocho carriles. Decide entre dos pistas que empatan en puntos.
    static func pairwiseSum(_ values: ArraySlice<Double>) -> Double {
        let n = values.count, a = values.startIndex
        if n < 8 { return values.reduce(0, +) }
        if n > 128 {
            var half = n / 2
            half -= half % 8
            return pairwiseSum(values[a..<(a + half)]) + pairwiseSum(values[(a + half)...])
        }
        var r = Array(values[a..<(a + 8)]), i = 8
        while i < n - n % 8 {
            for k in 0..<8 { r[k] += values[a + i + k] }
            i += 8
        }
        var sum = ((r[0] + r[1]) + (r[2] + r[3])) + ((r[4] + r[5]) + (r[6] + r[7]))
        while i < n {
            sum += values[a + i]
            i += 1
        }
        return sum
    }

    static func median(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted(), half = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[half] : (sorted[half - 1] + sorted[half]) / 2
    }
}
