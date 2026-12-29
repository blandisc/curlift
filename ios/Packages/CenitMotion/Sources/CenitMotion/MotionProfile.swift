import Foundation

/// Los parámetros del detector para un tipo de ejercicio. Los valores de `standard(for)` salen de las señales sintéticas
/// (`SyntheticMotion`) y se van a ajustar con el primer dataset real.
public struct MotionProfile: Codable, Hashable, Sendable {
    public var mobility: WristMobility
    /// Frecuencia de las muestras que recibe el motor (Hz).
    public var sampleRate: Double
    /// Corte del paso bajo que separa "lento" (reps) de "rápido" (pasos, golpes, temblor).
    public var slowCutoff: Double
    /// Hasta dónde llega lo "rápido" que se compara (caminar, golpes); arriba queda el ruido del sensor y no cuenta.
    public var fastCutoff: Double
    /// Ventana de energía, en segundos.
    public var window: TimeInterval
    /// Cada cuánto se evalúa la máquina de estados, en segundos.
    public var hop: TimeInterval
    /// Normalización: una aceleración lenta de este tamaño (g, RMS) vale 1 en la puntuación.
    public var accelerationReference: Double
    /// Normalización: una rotación lenta de este tamaño (rad/s, RMS) vale 1.
    public var rotationReference: Double
    /// Histéresis: para empezar hay que pasar `startThreshold`; para terminar, bajar de `endThreshold`.
    public var startThreshold: Double
    public var endThreshold: Double
    /// Fracción mínima de la energía que debe ser lenta. Caminar mueve mucho la muñeca, pero rápido: queda abajo.
    public var minSlowFraction: Double
    /// Tiempo seguido sobre el umbral para dar la serie por empezada.
    public var startHold: TimeInterval
    /// Tiempo seguido bajo el umbral para darla por terminada (aguanta una pausa corta arriba o abajo sin cortarla).
    public var endHold: TimeInterval
    /// Una serie más corta que esto no cuenta (tomar agua, acomodar la pesa).
    public var minSetDuration: TimeInterval
    /// Una serie más larga se cierra sola.
    public var maxSetDuration: TimeInterval
    /// Ciclos mínimos (subir y bajar) para que cuente como serie.
    public var minCycles: Int
    /// Si se cuentan las reps (solo muñeca móvil).
    public var countsReps: Bool
    /// Periodo mínimo de una rep, en segundos.
    public var minRepPeriod: TimeInterval
    /// Una serie con menos confianza que esto no se avisa (queda como rechazada, para depurar).
    public var minConfidence: Double
    /// Muñeca fija: la energía típica de la serie no puede pasar de aquí (si la muñeca se mueve mucho, no es la serie).
    public var maxTypicalScore: Double?

    public init(mobility: WristMobility, sampleRate: Double = 50, slowCutoff: Double = 0.7, fastCutoff: Double = 4, window: TimeInterval = 1.5,
                hop: TimeInterval = 0.25, accelerationReference: Double = 0.05, rotationReference: Double = 0.5,
                startThreshold: Double, endThreshold: Double, minSlowFraction: Double = 0.35, startHold: TimeInterval = 1.5,
                endHold: TimeInterval = 2.5, minSetDuration: TimeInterval = 7, maxSetDuration: TimeInterval = 240,
                minCycles: Int = 3, countsReps: Bool, minRepPeriod: TimeInterval = 1.0,
                minConfidence: Double = 0, maxTypicalScore: Double? = nil) {
        self.mobility = mobility
        self.sampleRate = sampleRate
        self.slowCutoff = slowCutoff
        self.fastCutoff = fastCutoff
        self.window = window
        self.hop = hop
        self.accelerationReference = accelerationReference
        self.rotationReference = rotationReference
        self.startThreshold = startThreshold
        self.endThreshold = endThreshold
        self.minSlowFraction = minSlowFraction
        self.startHold = startHold
        self.endHold = endHold
        self.minSetDuration = minSetDuration
        self.maxSetDuration = maxSetDuration
        self.minCycles = minCycles
        self.countsReps = countsReps
        self.minRepPeriod = minRepPeriod
        self.minConfidence = minConfidence
        self.maxTypicalScore = maxTypicalScore
    }

    public static func standard(for mobility: WristMobility, sampleRate: Double = 50) -> MotionProfile {
        switch mobility {
        case .moving:
            MotionProfile(mobility: .moving, sampleRate: sampleRate, startThreshold: 1.0, endThreshold: 0.45, countsReps: true,
                          minConfidence: 0.5)
        case .fixed:
            // La muñeca apenas se mueve: umbrales más finos y la pausa para terminar un poco más larga.
            MotionProfile(mobility: .fixed, sampleRate: sampleRate, startThreshold: 0.15, endThreshold: 0.08,
                          endHold: 3.0, minSetDuration: 8, minCycles: 3, countsReps: false, maxTypicalScore: 0.8)
        }
    }
}
