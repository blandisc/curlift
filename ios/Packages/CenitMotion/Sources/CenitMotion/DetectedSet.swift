import Foundation
import CenitCore

/// Una serie que detectó el motor. Los tiempos van en el reloj de las muestras (`MotionSample.time`).
public struct DetectedSet: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var start: TimeInterval
    public var end: TimeInterval
    /// Reps estimadas. Nil si el ejercicio es de muñeca fija (no se cuentan) o si no se pudieron contar.
    public var estimatedReps: Int?
    /// Qué tan seguro está el motor de que fue una serie y de dónde terminó (0 a 1).
    public var confidence: Double
    /// Qué tan seguro está del número de reps (0 a 1). Nil sin reps.
    public var repConfidence: Double?
    public var mobility: WristMobility
    /// Lo que da en esta serie el contador por picos de siempre (`RepCounter.count`), se use o no. Nil si no contó, en
    /// muñeca fija y en lo grabado antes de que existiera.
    public var legacyReps: Int?
    /// Lo que da el contador por ciclos (`TapRepCounter`), proponga o no. Nil si no pudo contar, con el detector de
    /// reglas y en lo grabado antes de que existiera.
    public var tapCount: TapRepCount?

    public init(id: UUID = UUID(), start: TimeInterval, end: TimeInterval, estimatedReps: Int?, confidence: Double,
                repConfidence: Double?, mobility: WristMobility, legacyReps: Int? = nil, tapCount: TapRepCount? = nil) {
        self.id = id
        self.start = start
        self.end = end
        self.estimatedReps = estimatedReps
        self.confidence = confidence
        self.repConfidence = repConfidence
        self.mobility = mobility
        self.legacyReps = legacyReps
        self.tapCount = tapCount
    }

    public var duration: TimeInterval { end - start }

    /// Toda serie del reloj entra sin revisar: la persona la confirma o la corrige.
    public var repSource: RepSource { .watchAutomatic }

    /// Las reps que conviene registrar: las estimadas si el motor está seguro; si no, las planeadas (y la persona corrige).
    public func repsToLog(planned: Int, minimumConfidence: Double = DetectedSet.trustedRepConfidence) -> Int {
        guard let estimatedReps, let repConfidence, repConfidence >= minimumConfidence, estimatedReps > 0 else { return planned }
        return estimatedReps
    }

    /// Desde qué confianza se usan las reps estimadas en vez de las planeadas.
    public static let trustedRepConfidence = 0.6

    /// Qué tan bien contó: contó y está seguro, contó pero duda, o no contó (muñeca fija o sin ciclos claros).
    public func countQuality(minimumConfidence: Double = DetectedSet.trustedRepConfidence) -> RepCountQuality {
        guard let estimatedReps, estimatedReps > 0, let repConfidence else { return .notCounted }
        return repConfidence >= minimumConfidence ? .sure : .unsure
    }
}

/// Lo que dice de una serie el contador por ciclos (`TapRepCounter`, `RepCounter.Kind.tap`).
public struct TapRepCount: Codable, Hashable, Sendable {
    /// Las reps que contó.
    public var reps: Int
    /// Qué tan probable es que ese número sea el exacto (0 a 1).
    public var confidence: Double
    /// Si se anima a decirlo. Cuando duda conviene callar: de las series en las que duda acierta pocas.
    public var proposes: Bool
    /// La serie seguía abierta y la cerró el toque de «Hecha» (`LearnedSetDetector.finish`), no el detector.
    public var closedByTap: Bool

    public init(reps: Int, confidence: Double, proposes: Bool, closedByTap: Bool) {
        self.reps = reps
        self.confidence = confidence
        self.proposes = proposes
        self.closedByTap = closedByTap
    }
}

/// Qué tan bien contó el reloj las reps de una serie.
public enum RepCountQuality: String, Codable, Hashable, Sendable {
    /// Contó y está seguro: "¿Fueron 10 reps?", se confirma sola a los 8 s.
    case sure
    /// Contó pero duda: "¿9 o 10 reps?" en ámbar; no se confirma sola.
    case unsure
    /// No contó: muestra las planeadas y lo dice.
    case notCounted
}

/// Lo que hace la persona con una serie del reloj: "confirmar o corregir".
public enum SetReview: Codable, Hashable, Sendable {
    case confirmed
    case corrected(reps: Int)
    /// "Cambiar" en el reloj: se corrigió el peso (en kilos), y quizá las reps.
    case correctedLoad(weight: Double, reps: Int)
    /// "No fue una serie": el reloj se equivocó; la serie se deshace y el descanso se cancela.
    case notASet

    /// Las reps corregidas, si se corrigieron.
    public var reps: Int? {
        switch self {
        case .confirmed, .notASet: nil
        case .corrected(let reps), .correctedLoad(_, let reps): reps
        }
    }

    /// El peso corregido (kilos), si se corrigió.
    public var weight: Double? {
        if case .correctedLoad(let weight, _) = self { return weight }
        return nil
    }
}

extension RepSource {
    /// El origen después de revisar una serie. Una serie a mano sigue a mano; una del reloj pasa a confirmada o corregida.
    /// `changed` dice si la persona cambió algún número (corregir con la misma cifra cuenta como confirmar).
    public func reviewed(changed: Bool) -> RepSource {
        guard isFromWatch else { return self }
        if changed { return .watchCorrected }
        return self == .watchCorrected ? .watchCorrected : .watchConfirmed
    }
}
