import Foundation

/// Lo que mira el modelo de series cada segundo: medidas del movimiento de los últimos 4 y 10 segundos que no dependen de
/// cómo va puesto el reloj (muñeca izquierda o derecha, corona de un lado u otro, o un brazalete en el antebrazo, como en
/// los datos de Microsoft con que se entrena).
///
/// Las calcula este mismo código en el reloj y al preparar el entrenamiento (`RealDatasetTests`): no hay dos versiones
/// que puedan no coincidir.
public enum SetFeatures {
    /// La ventana corta y la larga, en segundos, y cada cuánto se calcula.
    public static let window: TimeInterval = 4
    public static let longWindow: TimeInterval = 10
    public static let hop: TimeInterval = 1
    /// A qué frecuencia se busca la periodicidad (la señal se promedia a esto: barato en el reloj).
    static let periodicityRate = 10.0

    public static let names = [
        "acc_var4", "acc_share4", "rot_var4", "rot_share4", "grav_var4", "grav_share4",
        "acc_var10", "rot_var10", "grav_var10",
        "rot_period10", "rot_lag10", "grav_period10", "grav_lag10", "acc_period10", "acc_lag10",
        "slow_fraction4", "rot_peak4",
    ]

    /// Las medidas de lo último (`samples`, a `sampleRate`, al menos `longWindow` segundos; lo de antes se ignora).
    public static func compute(_ samples: ArraySlice<MotionSample>, sampleRate: Double) -> [Double] {
        let long = Array(samples.suffix(Int(longWindow * sampleRate)))
        let short = Array(long.suffix(Int(window * sampleRate)))
        let acc4 = short.map(\.acceleration), rot4 = short.map(\.rotation), grav4 = short.map { $0.gravity ?? .zero }
        let acc10 = long.map(\.acceleration), rot10 = long.map(\.rotation), grav10 = long.map { $0.gravity ?? .zero }
        let (rp, rl) = periodicity(rot10, sampleRate: sampleRate)
        let (gp, gl) = periodicity(grav10, sampleRate: sampleRate)
        let (ap, al) = periodicity(acc10, sampleRate: sampleRate)
        return [
            totalVariance(acc4), RepCounter.axisShare(acc4, axis: RepCounter.principalAxis(acc4)),
            totalVariance(rot4), RepCounter.axisShare(rot4, axis: RepCounter.principalAxis(rot4)),
            totalVariance(grav4), RepCounter.axisShare(grav4, axis: RepCounter.principalAxis(grav4)),
            totalVariance(acc10), totalVariance(rot10), totalVariance(grav10),
            rp, rl, gp, gl, ap, al,
            slowFraction(short, sampleRate: sampleRate),
            rot4.map(\.magnitude).max() ?? 0,
        ]
    }

    /// La suma de las varianzas de los tres ejes (no cambia si el reloj se gira).
    static func totalVariance(_ v: [Vector3]) -> Double {
        guard !v.isEmpty else { return 0 }
        let n = Double(v.count)
        let mean = v.reduce(Vector3.zero, +) * (1 / n)
        return v.reduce(0) { $0 + ($1 - mean).squaredMagnitude } / n
    }

    /// Qué tan periódico es el movimiento en su eje principal: la autocorrelación más alta entre 1 y 6 s, y en qué
    /// retraso (s). Una serie sube y baja igual cada rep; acomodarse, no.
    static func periodicity(_ v: [Vector3], sampleRate: Double) -> (Double, Double) {
        let step = max(1, Int((sampleRate / periodicityRate).rounded()))
        guard v.count >= step * 30 else { return (0, 0) }
        let axis = RepCounter.principalAxis(v)
        var x: [Double] = []
        var i = 0
        while i + step <= v.count {
            x.append(v[i..<(i + step)].reduce(0) { $0 + $1.dot(axis) } / Double(step))
            i += step
        }
        let mean = x.reduce(0, +) / Double(x.count)
        x = x.map { $0 - mean }
        let energy = x.reduce(0) { $0 + $1 * $1 }
        guard energy > 1e-9 else { return (0, 0) }
        let rate = sampleRate / Double(step)
        var best = 0.0, bestLag = 0.0
        guard x.count - 10 > Int(rate) else { return (0, 0) }
        for lag in Int(rate)...min(Int(6 * rate), x.count - 10) {
            var s = 0.0
            for j in 0..<(x.count - lag) { s += x[j] * x[j + lag] }
            // Normalizada por lo que se traslapa, para no castigar retrasos largos.
            let r = s / energy * Double(x.count) / Double(x.count - lag)
            if r > best { best = r; bestLag = Double(lag) / rate }
        }
        return (min(best, 1.5), bestLag)
    }

    /// Qué parte de la energía es lenta (bajo 0.7 Hz), como en `SetDetector`, en aceleración y rotación juntas.
    static func slowFraction(_ samples: [MotionSample], sampleRate: Double) -> Double {
        guard samples.count > 10 else { return 0 }
        var slow = 0.0, all = 0.0
        for path in [\MotionSample.acceleration, \MotionSample.rotation] {
            let scale = path == \MotionSample.acceleration ? 1 / 0.05 : 1 / 0.5
            for axis in [\Vector3.x, \Vector3.y, \Vector3.z] {
                let raw = samples.map { $0[keyPath: path][keyPath: axis] * scale }
                let mean = raw.reduce(0, +) / Double(raw.count)
                let centered = raw.map { $0 - mean }
                let low = LowPassFilter.zeroPhase(centered, cutoff: 0.7, sampleRate: sampleRate)
                slow += low.reduce(0) { $0 + $1 * $1 }
                all += centered.reduce(0) { $0 + $1 * $1 }
            }
        }
        return all > 0 ? min(1, slow / all) : 0
    }
}
