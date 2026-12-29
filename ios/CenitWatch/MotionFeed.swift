import Foundation
import CoreMotion
import CenitMotion

/// De dónde salen las muestras de movimiento en el reloj.
///
/// **Decisión: `CMBatchedSensorManager` primero, `CMMotionManager` de respaldo.**
/// - `CMBatchedSensorManager` (watchOS 10+) da `CMDeviceMotion` a 200 Hz en lotes de ~1 s, ya con la gravedad separada
///   (`userAcceleration`) y la rotación (`rotationRate`), y sigue en segundo plano mientras haya una `HKWorkoutSession`
///   activa, que es justo nuestro caso. Es la vía de Apple para alta frecuencia en entrenamientos (WWDC23 10179) y la que
///   necesita el dataset: el motor y la grabación reciben 50 Hz promediados (`Decimator`). El lote de 1 s
///   no estorba: el fin de serie se decide con 2.5 s de quietud.
/// - Solo existe en Series 8, Ultra y posteriores (`isDeviceMotionSupported`). En los demás (Series 6 y 7, SE 2, que
///   watchOS 26 todavía soporta) y en el simulador se usa `CMMotionManager.startDeviceMotionUpdates` a 50 Hz, que da lo
///   mismo muestra por muestra (a menor frecuencia y con más gasto de batería por despertar seguido).
/// - En el simulador no hay sensores: en Debug se usa `SimulatedMotionFeed` (señales sintéticas o una grabación).
protocol MotionFeed: AnyObject {
    var sensor: MotionRecording.Sensor { get }
    /// Frecuencia de lo que entrega (Hz).
    var sampleRate: Double { get }
    /// Lo que se suma al tiempo de las muestras para tener `timeIntervalSinceReferenceDate`.
    var clockOffset: TimeInterval { get }
    func start(_ handler: @escaping @Sendable ([MotionSample]) -> Void)
    func stop()
}

extension MotionSample {
    init(_ motion: CMDeviceMotion) {
        self.init(time: motion.timestamp,
                  acceleration: Vector3(motion.userAcceleration.x, motion.userAcceleration.y, motion.userAcceleration.z),
                  rotation: Vector3(motion.rotationRate.x, motion.rotationRate.y, motion.rotationRate.z),
                  gravity: Vector3(motion.gravity.x, motion.gravity.y, motion.gravity.z))
    }
}

/// El reloj de `CMLogItem.timestamp` cuenta desde que arrancó el equipo.
private var uptimeOffset: TimeInterval { Date.now.timeIntervalSinceReferenceDate - ProcessInfo.processInfo.systemUptime }

final class BatchedMotionFeed: MotionFeed {
    static var isSupported: Bool { CMBatchedSensorManager.isDeviceMotionSupported }

    private let manager = CMBatchedSensorManager()
    let sensor = MotionRecording.Sensor.batchedDeviceMotion
    var sampleRate: Double { Double(manager.deviceMotionDataFrequency > 0 ? manager.deviceMotionDataFrequency : 200) }
    let clockOffset = uptimeOffset

    func start(_ handler: @escaping @Sendable ([MotionSample]) -> Void) {
        manager.startDeviceMotionUpdates { batch, error in
            guard let batch, error == nil else { return }
            handler(batch.map(MotionSample.init))
        }
    }

    func stop() { manager.stopDeviceMotionUpdates() }
}

final class MotionManagerFeed: MotionFeed {
    static var isSupported: Bool { CMMotionManager().isDeviceMotionAvailable }

    private let manager = CMMotionManager()
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "com.cenit.watch.movimiento"
        queue.maxConcurrentOperationCount = 1
        return queue
    }()
    let sensor = MotionRecording.Sensor.motionManager
    let sampleRate = 50.0
    let clockOffset = uptimeOffset

    func start(_ handler: @escaping @Sendable ([MotionSample]) -> Void) {
        manager.deviceMotionUpdateInterval = 1 / sampleRate
        manager.startDeviceMotionUpdates(to: queue) { motion, error in
            guard let motion, error == nil else { return }
            handler([MotionSample(motion)])
        }
    }

    func stop() { manager.stopDeviceMotionUpdates() }
}

#if DEBUG
/// Solo Debug: reproduce una sesión sintética (o una grabación) en tiempo real, para probar el motor en el simulador.
final class SimulatedMotionFeed: MotionFeed {
    let sensor = MotionRecording.Sensor.synthetic
    let sampleRate: Double
    private(set) var clockOffset: TimeInterval
    private let samples: [MotionSample]
    private let speed: Double
    private var task: Task<Void, Never>?

    init(samples: [MotionSample], sampleRate: Double, speed: Double = 1) {
        self.samples = samples
        self.sampleRate = sampleRate
        self.speed = speed
        clockOffset = Date.now.timeIntervalSinceReferenceDate
    }

    /// Cinco series de curl con descansos, caminar y tomar agua (`SyntheticMotion`).
    static func synthetic(seed: UInt64, speed: Double) -> SimulatedMotionFeed {
        let session = SyntheticMotion.session(seed: seed, options: .init(sets: 5, rest: 40...70))
        return SimulatedMotionFeed(samples: session.samples, sampleRate: session.sampleRate, speed: speed)
    }

    func start(_ handler: @escaping @Sendable ([MotionSample]) -> Void) {
        let samples = samples, speed = speed
        let started = Date.now
        clockOffset = started.timeIntervalSinceReferenceDate - (samples.first?.time ?? 0)
        task = Task.detached {
            var index = 0
            while index < samples.count, !Task.isCancelled {
                let elapsed = Date.now.timeIntervalSince(started) * speed
                var batch: [MotionSample] = []
                while index < samples.count, samples[index].time <= elapsed {
                    // El tiempo de la muestra se queda como en la señal (el motor cuenta con su frecuencia); a más velocidad,
                    // las fechas que salen de `clockOffset` se adelantan: es solo para depurar.
                    batch.append(samples[index])
                    index += 1
                }
                if !batch.isEmpty { handler(batch) }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
#endif
