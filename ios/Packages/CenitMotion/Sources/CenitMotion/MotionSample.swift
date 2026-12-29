import Foundation

/// Un vector de tres ejes.
public struct Vector3: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    public static let zero = Vector3(0, 0, 0)

    public var magnitude: Double { (x * x + y * y + z * z).squareRoot() }
    public var squaredMagnitude: Double { x * x + y * y + z * z }
    public func dot(_ other: Vector3) -> Double { x * other.x + y * other.y + z * other.z }

    public static func + (a: Vector3, b: Vector3) -> Vector3 { Vector3(a.x + b.x, a.y + b.y, a.z + b.z) }
    public static func - (a: Vector3, b: Vector3) -> Vector3 { Vector3(a.x - b.x, a.y - b.y, a.z - b.z) }
    public static func * (a: Vector3, k: Double) -> Vector3 { Vector3(a.x * k, a.y * k, a.z * k) }

    public var normalized: Vector3 {
        let m = magnitude
        return m > 0 ? self * (1 / m) : Vector3(1, 0, 0)
    }
}

/// Una lectura del reloj: la aceleración del usuario (sin la gravedad, en g), la rotación (rad/s) y hacia dónde apunta la
/// muñeca (la gravedad, vector unitario en g), como las da `CMDeviceMotion.userAcceleration`, `rotationRate` y `gravity`.
/// `time` va en segundos en el reloj de las muestras (el de `CMLogItem.timestamp` en el reloj; desde 0 en una grabación).
///
/// La gravedad: con grabaciones reales es la señal más limpia de cada rep en curl y elevaciones. Nil en lo grabado antes y
/// en las señales sintéticas.
public struct MotionSample: Codable, Hashable, Sendable {
    public var time: TimeInterval
    public var acceleration: Vector3
    public var rotation: Vector3
    public var gravity: Vector3?

    public init(time: TimeInterval, acceleration: Vector3, rotation: Vector3, gravity: Vector3? = nil) {
        self.time = time
        self.acceleration = acceleration
        self.rotation = rotation
        self.gravity = gravity
    }
}

/// Cómo se mueve la muñeca en un ejercicio. Decide qué tan fino es el detector y si se cuentan reps.
public enum WristMobility: String, Codable, CaseIterable, Sendable {
    /// La muñeca hace el recorrido (curl, press, remo, jalón, elevaciones, peso muerto). Fin de serie y reps.
    case moving
    /// La muñeca casi no se mueve (prensa, extensión y curl de pierna, sentadilla con barra en la espalda, pantorrilla).
    /// Solo fin de serie, con umbrales más finos; las reps no se cuentan.
    case fixed

    /// Una primera clasificación por la clave del ejercicio del catálogo. Lo que no se reconoce se toma como muñeca
    /// móvil (lo más común en el gimnasio). Cuando haya datos confirmados se aprende por ejercicio (v2).
    public static func guess(exerciseKey: String) -> WristMobility {
        let key = exerciseKey.lowercased()
        let fixed = ["leg-press", "leg-curl", "leg-extension", "calf", "hack-squat", "squat", "lunge", "hip-thrust",
                     "plank", "abductor", "adductor", "glute", "crunch",
                     "abduction", "adduction", "tibialis", "sit-up", "dead-bug", "step-up", "nordic"]
        // Sentadilla goblet: la pesa va en las manos y la muñeca sube y baja con ella.
        if key.contains("goblet") { return .moving }
        return fixed.contains { key.contains($0) } ? .fixed : .moving
    }
}
