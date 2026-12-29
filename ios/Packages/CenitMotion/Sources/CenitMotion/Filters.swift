import Foundation

/// Filtro paso bajo de segundo orden (Butterworth, biquad de la receta de R. Bristow-Johnson). Deja pasar lo lento
/// (las reps, de 0.25 a 0.6 Hz) y baja lo rápido (los pasos al caminar, de 1.6 a 2.2 Hz, y el temblor).
public struct LowPassFilter: Sendable {
    private let b0, b1, b2, a1, a2: Double
    private var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
    private var primed = false

    public init(cutoff: Double, sampleRate: Double) {
        let w0 = 2 * Double.pi * min(cutoff, sampleRate * 0.45) / sampleRate
        let alpha = sin(w0) / 2.0.squareRoot() // sin(w0) / (2Q), con Q = 1/√2
        let cosw = cos(w0)
        let a0 = 1 + alpha
        b0 = (1 - cosw) / 2 / a0
        b1 = (1 - cosw) / a0
        b2 = (1 - cosw) / 2 / a0
        a1 = -2 * cosw / a0
        a2 = (1 - alpha) / a0
    }

    /// Filtra una muestra (causal: para el detector en vivo).
    public mutating func callAsFunction(_ x: Double) -> Double {
        if !primed {
            // Arranca en estado estable con el primer valor: sin el salto inicial.
            x1 = x; x2 = x; y1 = x; y2 = x
            primed = true
        }
        let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = x
        y2 = y1; y1 = y
        return y
    }

    /// Filtra una señal completa hacia adelante y hacia atrás: sin desfase (para contar reps de una serie ya cerrada).
    public static func zeroPhase(_ signal: [Double], cutoff: Double, sampleRate: Double) -> [Double] {
        guard !signal.isEmpty else { return [] }
        var forward = LowPassFilter(cutoff: cutoff, sampleRate: sampleRate)
        var once = signal.map { forward($0) }
        var backward = LowPassFilter(cutoff: cutoff, sampleRate: sampleRate)
        once.reverse()
        var twice = once.map { backward($0) }
        twice.reverse()
        return twice
    }
}

/// Lo mismo para un vector de tres ejes.
public struct LowPassFilter3: Sendable {
    private var x, y, z: LowPassFilter

    public init(cutoff: Double, sampleRate: Double) {
        x = LowPassFilter(cutoff: cutoff, sampleRate: sampleRate)
        y = x
        z = x
    }

    public mutating func callAsFunction(_ v: Vector3) -> Vector3 { Vector3(x(v.x), y(v.y), z(v.z)) }
}

/// Promedio que corre sobre las últimas `count` muestras, en O(1) por muestra.
struct RunningMean: Sendable {
    private var buffer: [Double]
    private var index = 0
    private var filled = 0
    private var sum = 0.0

    init(count: Int) { buffer = Array(repeating: 0, count: max(1, count)) }

    mutating func add(_ value: Double) {
        sum += value - buffer[index]
        buffer[index] = value
        index = (index + 1) % buffer.count
        filled = min(filled + 1, buffer.count)
        // Cada vuelta se recalcula para que el error de punto flotante no se acumule.
        if index == 0 { sum = buffer.reduce(0, +) }
    }

    var mean: Double { filled == 0 ? 0 : sum / Double(filled) }
    var isFull: Bool { filled == buffer.count }
}

/// Baja la frecuencia promediando grupos de muestras (de 200 Hz del `CMBatchedSensorManager` a los 50 Hz del motor).
public struct Decimator: Sendable {
    public let factor: Int
    private var pending: [MotionSample] = []

    public init(factor: Int) { self.factor = max(1, factor) }

    public init(from inputRate: Double, to outputRate: Double) {
        self.init(factor: Int((inputRate / outputRate).rounded()))
    }

    public mutating func push(_ sample: MotionSample) -> MotionSample? {
        guard factor > 1 else { return sample }
        pending.append(sample)
        guard pending.count == factor else { return nil }
        let k = 1 / Double(factor)
        let acceleration = pending.reduce(Vector3.zero) { $0 + $1.acceleration } * k
        let rotation = pending.reduce(Vector3.zero) { $0 + $1.rotation } * k
        let gravities = pending.compactMap(\.gravity)
        let gravity = gravities.count == pending.count ? gravities.reduce(Vector3.zero, +) * k : nil
        let time = pending[pending.count / 2].time
        pending.removeAll(keepingCapacity: true)
        return MotionSample(time: time, acceleration: acceleration, rotation: rotation, gravity: gravity)
    }
}
