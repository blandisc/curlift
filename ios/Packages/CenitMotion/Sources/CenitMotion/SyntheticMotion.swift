import Foundation

/// Generador pseudoaleatorio con semilla (SplitMix64): la misma semilla da la misma sesión en cualquier equipo.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func uniform(_ range: ClosedRange<Double>) -> Double { Double.random(in: range, using: &self) }
    mutating func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &self) < p }

    /// Normal estándar (Box-Muller).
    mutating func gaussian() -> Double {
        let u1 = max(Double.random(in: 0..<1, using: &self), 1e-12), u2 = Double.random(in: 0..<1, using: &self)
        return (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
    }

    mutating func unitVector() -> Vector3 { Vector3(gaussian(), gaussian(), gaussian()).normalized }
}

/// Una serie de verdad en una sesión sintética: lo que el motor debería encontrar.
public struct SyntheticSet: Codable, Hashable, Sendable {
    /// Desde que se toma la pesa hasta que se suelta (el descanso empieza en `end`).
    public var start: TimeInterval
    public var end: TimeInterval
    public var reps: Int
    public var mobility: WristMobility
}

/// Movimiento entre series que no es una serie (para medir falsos positivos).
public struct SyntheticEvent: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case walk, drink, plates, phone
    }

    public var kind: Kind
    public var start: TimeInterval
    public var end: TimeInterval
}

/// Una sesión sintética con su verdad conocida.
public struct SyntheticSession: Sendable {
    public var sampleRate: Double
    public var samples: [MotionSample]
    public var sets: [SyntheticSet]
    public var events: [SyntheticEvent]
    public var duration: TimeInterval { Double(samples.count) / sampleRate }
}

/// Señales sintéticas realistas de un entrenamiento de fuerza visto desde la muñeca: series de 8 a 12 reps con
/// subida y bajada de distinta duración, pausas cortas arriba y abajo, fatiga al final, temblor del esfuerzo, tomar y
/// soltar la pesa (con el golpe), y entre series quietud con movimientos chicos, caminar, tomar agua, ver el teléfono y
/// cargar discos. Sirven para probar el motor sin reloj y para la vista de depuración en el simulador.
public enum SyntheticMotion {
    public struct Options: Sendable {
        public var sets: Int
        public var mobility: WristMobility
        public var reps: ClosedRange<Int>
        public var rest: ClosedRange<Double>
        public var walkChance: Double
        public var drinkChance: Double
        public var platesChance: Double
        public var phoneChance: Double

        public init(sets: Int = 5, mobility: WristMobility = .moving, reps: ClosedRange<Int> = 8...12,
                    rest: ClosedRange<Double> = 60...150, walkChance: Double = 0.6, drinkChance: Double = 0.5,
                    platesChance: Double = 0.3, phoneChance: Double = 0.25) {
            self.sets = sets
            self.mobility = mobility
            self.reps = reps
            self.rest = rest
            self.walkChance = walkChance
            self.drinkChance = drinkChance
            self.platesChance = platesChance
            self.phoneChance = phoneChance
        }
    }

    public static func session(seed: UInt64, options: Options = Options(), sampleRate: Double = 50) -> SyntheticSession {
        var builder = Builder(rate: sampleRate, seed: seed)
        builder.walk(seconds: builder.rng.uniform(20...45))
        builder.still(seconds: builder.rng.uniform(5...15))
        for i in 0..<options.sets {
            builder.set(reps: Int.random(in: options.reps, using: &builder.rng), mobility: options.mobility)
            guard i < options.sets - 1 else { break }
            builder.rest(seconds: builder.rng.uniform(options.rest), options: options)
        }
        builder.still(seconds: builder.rng.uniform(5...15))
        builder.walk(seconds: builder.rng.uniform(15...30))
        return builder.build()
    }

    /// Una sola serie entre quietud y una caminata: para casos puntuales (una pausa a media serie, un número de reps).
    public static func singleSet(seed: UInt64, reps: Int, mobility: WristMobility = .moving, pauseAfterRep: Int? = nil,
                                 pauseSeconds: Double = 0, sampleRate: Double = 50) -> SyntheticSession {
        var builder = Builder(rate: sampleRate, seed: seed)
        builder.still(seconds: 10)
        builder.set(reps: reps, mobility: mobility, pause: pauseAfterRep.map { ($0, pauseSeconds) })
        builder.still(seconds: 8)
        builder.walk(seconds: 15)
        builder.still(seconds: 5)
        return builder.build()
    }

    /// Solo caminar (o lo que se pida), para medir falsos positivos.
    public static func distractors(seed: UInt64, seconds: Double, kind: SyntheticEvent.Kind, sampleRate: Double = 50) -> SyntheticSession {
        var builder = Builder(rate: sampleRate, seed: seed)
        builder.still(seconds: 5)
        while builder.time < seconds {
            switch kind {
            case .walk: builder.walk(seconds: builder.rng.uniform(20...60))
            case .drink: builder.drink()
            case .plates: builder.plates()
            case .phone: builder.phone()
            }
            builder.still(seconds: builder.rng.uniform(3...12))
        }
        return builder.build()
    }

    // MARK: Constructor

    struct Builder {
        let rate: Double
        var rng: SeededGenerator
        var ax: [Double] = [], ay: [Double] = [], az: [Double] = []
        var gx: [Double] = [], gy: [Double] = [], gz: [Double] = []
        /// Temblor del esfuerzo (amplitud en g) por muestra.
        var effort: [Double] = []
        var sets: [SyntheticSet] = []
        var events: [SyntheticEvent] = []
        let accelNoise: Double
        let rotationNoise: Double

        init(rate: Double, seed: UInt64) {
            self.rate = rate
            rng = SeededGenerator(seed: seed)
            accelNoise = rng.uniform(0.006...0.018)
            rotationNoise = rng.uniform(0.01...0.035)
        }

        var time: TimeInterval { Double(ax.count) / rate }

        /// Agrega un movimiento: `path` es el desplazamiento (m) a lo largo de `axis` y `angle` el giro (rad) alrededor de
        /// `spin`. La aceleración y la rotación salen de derivar (los caminos empiezan y terminan quietos).
        mutating func move(path: [Double], axis: Vector3, angle: [Double], spin: Vector3, effort level: Double = 0) {
            let n = path.count
            guard n > 0 else { return }
            // El giro dura lo mismo que el recorrido: si es más corto se queda donde terminó.
            let angle = (0..<n).map { angle.isEmpty ? 0 : angle[min($0, angle.count - 1)] }
            let dt = 1 / rate
            for i in 0..<n {
                let prev = path[max(0, i - 1)], next = path[min(n - 1, i + 1)]
                let accel = (next - 2 * path[i] + prev) / (dt * dt) / 9.81
                let rot = (angle[min(n - 1, i + 1)] - angle[max(0, i - 1)]) / (2 * dt)
                ax.append(axis.x * accel); ay.append(axis.y * accel); az.append(axis.z * accel)
                gx.append(spin.x * rot); gy.append(spin.y * rot); gz.append(spin.z * rot)
                self.effort.append(level)
            }
        }

        /// Transición suave de `a` a `b` (medio coseno) en `seconds`.
        func ease(_ a: Double, _ b: Double, _ seconds: Double) -> [Double] {
            let n = max(2, Int(seconds * rate))
            return (0..<n).map { i in a + (b - a) * (1 - cos(.pi * Double(i) / Double(n - 1))) / 2 }
        }

        func hold(_ value: Double, _ seconds: Double) -> [Double] { Array(repeating: value, count: max(0, Int(seconds * rate))) }

        mutating func still(seconds: Double) {
            let end = time + seconds
            while end - time >= 1 / rate {
                let gap = max(1 / rate, min(end - time, rng.uniform(4...18)))
                move(path: hold(0, gap), axis: Vector3(1, 0, 0), angle: hold(0, gap), spin: Vector3(1, 0, 0))
                if time < end - 1 { fidget() }
            }
        }

        /// Un movimiento chico: rascarse, acomodar la toalla, ver la hora.
        mutating func fidget() {
            let d = rng.uniform(0.02...0.07), seconds = rng.uniform(0.4...0.9), theta = rng.uniform(0.05...0.35)
            let path = ease(0, d, seconds / 2) + ease(d, 0, seconds / 2)
            let angle = ease(0, theta, seconds / 2) + ease(theta, 0, seconds / 2)
            move(path: path, axis: rng.unitVector(), angle: angle, spin: rng.unitVector())
        }

        mutating func set(reps: Int, mobility: WristMobility, pause: (afterRep: Int, seconds: Double)? = nil) {
            let start = time
            let fixed = mobility == .fixed
            let axis = rng.unitVector(), spin = rng.unitVector()
            let range = fixed ? rng.uniform(0.03...0.07) : rng.uniform(0.28...0.55)
            let swing = fixed ? rng.uniform(0.03...0.10) : rng.uniform(0.3...1.6)
            let concentric = rng.uniform(0.8...1.3), eccentric = rng.uniform(1.1...1.9)
            let level = rng.uniform(0.006...0.02)
            // Tomar la pesa (o las manijas) y acomodarse.
            let lift = fixed ? rng.uniform(0.04...0.1) : rng.uniform(0.25...0.5)
            let liftAxis = rng.unitVector(), liftSpin = rng.unitVector()
            let liftSeconds = rng.uniform(1.0...1.8)
            move(path: ease(0, lift, liftSeconds), axis: liftAxis, angle: ease(0, 0.4, liftSeconds), spin: liftSpin)
            move(path: hold(0, rng.uniform(0.6...1.5)), axis: axis, angle: hold(0, 0.6), spin: spin, effort: level / 2)
            // Las reps.
            var path: [Double] = []
            for rep in 0..<reps {
                // Fatiga: las últimas reps son más lentas y un poco más cortas.
                let fatigue = 1 + 0.35 * pow(Double(rep) / Double(max(1, reps - 1)), 2)
                let jitter = rng.uniform(0.9...1.1)
                let d = range * rng.uniform(0.9...1.05) * (1 - 0.08 * (fatigue - 1))
                let up = concentric * fatigue * jitter, down = eccentric * jitter
                path += ease(0, d, up) + hold(d, rng.uniform(0...0.3)) + ease(d, 0, down) + hold(0, rng.uniform(0.05...0.5))
                // Una pausa a media serie (tomar aire con la pesa abajo).
                if let pause, pause.afterRep == rep + 1 { path += hold(0, pause.seconds) }
            }
            // El giro de la muñeca sigue al recorrido (en un curl, mucho; en un press, poco).
            move(path: path, axis: axis, angle: path.map { $0 / range * swing }, spin: spin, effort: level)
            // Soltarla, con el golpe.
            let dropSeconds = rng.uniform(0.9...1.5)
            move(path: ease(0, -lift, dropSeconds), axis: liftAxis, angle: ease(0, -0.4, dropSeconds), spin: liftSpin)
            impact()
            sets.append(SyntheticSet(start: start, end: time, reps: reps, mobility: mobility))
        }

        /// El golpe de la pesa contra el piso o el soporte: un pico corto y una vibración que se apaga.
        mutating func impact() {
            let axis = rng.unitVector(), amplitude = rng.uniform(0.3...1.0)
            let n = Int(0.25 * rate)
            for i in 0..<n {
                let t = Double(i) / rate
                let a = amplitude * exp(-t / 0.04) * cos(2 * .pi * 14 * t)
                ax.append(axis.x * a); ay.append(axis.y * a); az.append(axis.z * a)
                gx.append(0); gy.append(0); gz.append(0)
                effort.append(0)
            }
        }

        mutating func rest(seconds: Double, options: Options) {
            let end = time + seconds
            still(seconds: rng.uniform(4...10))
            var plan: [SyntheticEvent.Kind] = []
            if rng.chance(options.walkChance) { plan.append(.walk) }
            if rng.chance(options.drinkChance) { plan.append(.drink) }
            if rng.chance(options.platesChance) { plan.append(.plates) }
            if rng.chance(options.phoneChance) { plan.append(.phone) }
            plan.shuffle(using: &rng)
            for kind in plan where time < end - 15 {
                switch kind {
                case .walk: walk(seconds: min(rng.uniform(8...40), max(5, end - time - 10)))
                case .drink: drink()
                case .plates: plates()
                case .phone: phone()
                }
                still(seconds: rng.uniform(2...8))
            }
            if time < end { still(seconds: end - time) }
        }

        mutating func walk(seconds: Double) {
            let start = time
            let n = Int(seconds * rate)
            let step = rng.uniform(1.6...2.1), arm = step / 2
            let amplitude = rng.uniform(0.07...0.18), swing = rng.uniform(0.2...0.45)
            let axis = rng.unitVector(), spin = rng.unitVector(), vertical = rng.unitVector()
            let impact = rng.uniform(0.12...0.35)
            let phase = rng.uniform(0...(2 * .pi))
            var nextStep = 0.0
            let w = 2 * Double.pi * arm
            for i in 0..<n {
                let t = Double(i) / rate
                // Entra y sale en un segundo (no hay arranques de golpe).
                let envelope = min(1, t, max(0, seconds - t))
                let a = -amplitude * w * w * sin(w * t + phase) * envelope / 9.81
                let r = swing * w * cos(w * t + phase + 0.3) * envelope
                var stepPulse = 0.0
                if t >= nextStep {
                    nextStep = t + 1 / step * rng.uniform(0.95...1.05)
                }
                let sinceStep = t - (nextStep - 1 / step)
                if sinceStep >= 0, sinceStep < 0.12 { stepPulse = impact * envelope * exp(-sinceStep / 0.03) * cos(2 * .pi * 9 * sinceStep) }
                ax.append(axis.x * a + vertical.x * stepPulse)
                ay.append(axis.y * a + vertical.y * stepPulse)
                az.append(axis.z * a + vertical.z * stepPulse)
                gx.append(spin.x * r); gy.append(spin.y * r); gz.append(spin.z * r)
                effort.append(0)
            }
            events.append(SyntheticEvent(kind: .walk, start: start, end: time))
        }

        mutating func drink() {
            let start = time
            raiseHoldLower(height: rng.uniform(0.3...0.5), angle: rng.uniform(0.9...1.6), up: rng.uniform(1.2...2.5),
                           hold: rng.uniform(2...6), down: rng.uniform(1.2...2.5))
            events.append(SyntheticEvent(kind: .drink, start: start, end: time))
        }

        mutating func phone() {
            let start = time
            raiseHoldLower(height: rng.uniform(0.2...0.4), angle: rng.uniform(0.6...1.2), up: rng.uniform(1.0...1.8),
                           hold: rng.uniform(8...20), down: rng.uniform(1.0...1.8))
            events.append(SyntheticEvent(kind: .phone, start: start, end: time))
        }

        /// Cargar o quitar discos: 2 a 4 movimientos lentos de ida y vuelta, con pausas.
        mutating func plates() {
            let start = time
            for _ in 0..<Int.random(in: 2...4, using: &rng) {
                let d = rng.uniform(0.3...0.6), up = rng.uniform(1.0...1.8), down = rng.uniform(1.0...1.8)
                let theta = rng.uniform(0.3...1.0)
                move(path: ease(0, d, up) + ease(d, 0, down), axis: rng.unitVector(),
                     angle: ease(0, theta, up) + ease(theta, 0, down), spin: rng.unitVector())
                if rng.chance(0.6) { impact() }
                move(path: hold(0, rng.uniform(1...3)), axis: Vector3(1, 0, 0), angle: hold(0, 1), spin: Vector3(1, 0, 0))
            }
            events.append(SyntheticEvent(kind: .plates, start: start, end: time))
        }

        mutating func raiseHoldLower(height: Double, angle theta: Double, up: Double, hold seconds: Double, down: Double) {
            let axis = rng.unitVector(), spin = rng.unitVector()
            let sway = (0..<Int(seconds * rate)).map { i in height + 0.01 * sin(2 * .pi * 0.3 * Double(i) / rate) }
            let path = ease(0, height, up) + sway + ease(height, 0, down)
            let angle = ease(0, theta, up) + hold(theta, Double(sway.count) / rate) + ease(theta, 0, down)
            move(path: path, axis: axis, angle: Array((angle + hold(0, 1)).prefix(path.count)), spin: spin)
        }

        /// Suma el ruido del sensor y el temblor, y arma las muestras.
        mutating func build() -> SyntheticSession {
            var samples: [MotionSample] = []
            samples.reserveCapacity(ax.count)
            let tremor = rng.uniform(8...11)
            for i in ax.indices {
                let t = Double(i) / rate
                let shake = 0.003 * sin(2 * .pi * tremor * t) + effort[i] * sin(2 * .pi * (tremor + 0.7) * t + 1.1)
                let a = Vector3(ax[i] + accelNoise * rng.gaussian() + shake,
                                ay[i] + accelNoise * rng.gaussian() + shake * 0.6,
                                az[i] + accelNoise * rng.gaussian() - shake * 0.4)
                let g = Vector3(gx[i] + rotationNoise * rng.gaussian() + shake * 2,
                                gy[i] + rotationNoise * rng.gaussian(),
                                gz[i] + rotationNoise * rng.gaussian() - shake)
                samples.append(MotionSample(time: t, acceleration: a, rotation: g))
            }
            return SyntheticSession(sampleRate: rate, samples: samples, sets: sets, events: events)
        }
    }
}
