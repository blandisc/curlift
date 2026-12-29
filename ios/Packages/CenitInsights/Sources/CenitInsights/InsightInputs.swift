import Foundation
import CenitCore

// Lo que se le da a quien redacta: datos ya decididos por CenitCore. Todo es `Hashable` (es la llave de la caché) y
// `Sendable` (viaja al modelo).

/// El idioma del texto. La app habla español e inglés; cualquier otro idioma cae a español (el de desarrollo).
public enum InsightLanguage: String, CaseIterable, Hashable, Sendable {
    case es, en

    public init(locale: Locale) {
        self = locale.language.languageCode?.identifier == "en" ? .en : .es
    }
}

/// Idioma, formato y unidad del texto.
public struct InsightContext: Hashable, Sendable {
    public var locale: Locale
    public var unit: WeightUnit

    public init(locale: Locale, unit: WeightUnit = .kilograms) {
        self.locale = locale
        self.unit = unit
    }

    public var language: InsightLanguage { InsightLanguage(locale: locale) }

    public static let spanish = InsightContext(locale: Locale(identifier: "es_MX"))
    public static let english = InsightContext(locale: Locale(identifier: "en_US"))
}

/// Qué se redacta (para pre-calentar y para la caché).
public enum InsightKind: String, CaseIterable, Hashable, Sendable {
    case progression, workoutSummary, stagnation, alternatives, quickNotes
}

// MARK: - Subida o mantener

/// "La vez pasada 32 × 10 · sube 2 kg": por qué, a partir de `ProgressionProposal.reason`.
public struct ProgressionInsightInput: Hashable, Sendable {
    public var exercise: String
    /// La mejor serie de la vez pasada (la que dice la pista).
    public var lastTime: SetPerformance?
    public var proposal: ProgressionProposal
    /// Peso corporal con lastre ("+10").
    public var isBodyweight: Bool

    public init(exercise: String, lastTime: SetPerformance?, proposal: ProgressionProposal, isBodyweight: Bool = false) {
        self.exercise = exercise
        self.lastTime = lastTime
        self.proposal = proposal
        self.isBodyweight = isBodyweight
    }
}

// MARK: - Resumen del Fin

/// La vez pasada de la misma rutina, para comparar.
public struct PreviousWorkout: Hashable, Sendable {
    public var date: Date
    public var duration: TimeInterval
    public var workingSetsDone: Int
    /// Kilos levantados en series de trabajo.
    public var volume: Double

    public init(date: Date, duration: TimeInterval, workingSetsDone: Int, volume: Double) {
        self.date = date
        self.duration = duration
        self.workingSetsDone = workingSetsDone
        self.volume = volume
    }
}

public struct WorkoutInsightInput: Hashable, Sendable {
    public var summary: WorkoutSummary
    public var previous: PreviousWorkout?

    public init(summary: WorkoutSummary, previous: PreviousWorkout? = nil) {
        self.summary = summary
        self.previous = previous
    }
}

// MARK: - Estancamiento

public struct StagnationInsightInput: Hashable, Sendable {
    public var exercise: String
    public var stagnation: Stagnation
    public var isBodyweight: Bool

    public init(exercise: String, stagnation: Stagnation, isBodyweight: Bool = false) {
        self.exercise = exercise
        self.stagnation = stagnation
        self.isBodyweight = isBodyweight
    }
}

// MARK: - Reemplazar

/// El equipo de un ejercicio, como lo entiende quien redacta.
public enum InsightEquipment: String, Hashable, Sendable {
    case barbell, dumbbells, cable, machine, bodyweight
}

/// Un ejercicio de la biblioteca que se puede proponer. Solo estos: el modelo nunca inventa.
public struct AlternativeCandidate: Hashable, Sendable {
    public var key: String
    public var name: String
    public var equipment: String
    public var kind: InsightEquipment?
    /// Veces que se ha hecho.
    public var sessions: Int

    public init(key: String, name: String, equipment: String = "", kind: InsightEquipment? = nil, sessions: Int = 0) {
        self.key = key
        self.name = name
        self.equipment = equipment
        self.kind = kind
        self.sessions = sessions
    }
}

public struct AlternativesInsightInput: Hashable, Sendable {
    public var original: String
    public var originalKind: InsightEquipment?
    public var reason: ReplaceReason
    /// Los candidatos de la biblioteca, ya en el orden determinista (lo que se muestra sin modelo).
    public var candidates: [AlternativeCandidate]
    public var limit: Int

    public init(original: String, originalKind: InsightEquipment? = nil, reason: ReplaceReason,
                candidates: [AlternativeCandidate], limit: Int = 3) {
        self.original = original
        self.originalKind = originalKind
        self.reason = reason
        self.candidates = candidates
        self.limit = limit
    }
}

// MARK: - Notas rápidas

/// La articulación que suele molestar en un ejercicio (para "Me molestó el hombro").
public enum InsightJoint: String, Hashable, Sendable {
    case shoulder, elbow, wrist, lowerBack, knee, hip
}

/// La última serie hecha del ejercicio.
public struct NoteSetFacts: Hashable, Sendable {
    public var weight: Double
    public var reps: Int
    /// Las reps que tocaban. Nil: por tiempo o sin meta.
    public var targetReps: Int?
    public var rpe: Double?

    public init(weight: Double, reps: Int, targetReps: Int? = nil, rpe: Double? = nil) {
        self.weight = weight
        self.reps = reps
        self.targetReps = targetReps
        self.rpe = rpe
    }
}

public struct NotesInsightInput: Hashable, Sendable {
    public var exercise: String
    public var kind: InsightEquipment?
    public var joint: InsightJoint?
    /// Nil: todavía no se hace ninguna serie hoy.
    public var lastSet: NoteSetFacts?
    public var limit: Int

    public init(exercise: String, kind: InsightEquipment? = nil, joint: InsightJoint? = nil, lastSet: NoteSetFacts? = nil,
                limit: Int = 3) {
        self.exercise = exercise
        self.kind = kind
        self.joint = joint
        self.lastSet = lastSet
        self.limit = limit
    }
}

// MARK: - Cómo sube (la regla)

/// "Cómo sube" del editor de rutina: la regla elegida y con qué equipo, para la frase que la explica.
public struct RuleInsightInput: Hashable, Sendable {
    /// Nil: "Tú decides" (sin regla).
    public var rule: ProgressionRule?
    public var equipment: InsightEquipment?
    /// El paso más chico del equipo (2 en mancuernas, 2.5 en barra), en kilos.
    public var step: Double?
    /// El Training Max del 5/3/1, si ya se conoce.
    public var trainingMax: Double?

    public init(rule: ProgressionRule?, equipment: InsightEquipment? = nil, step: Double? = nil, trainingMax: Double? = nil) {
        self.rule = rule
        self.equipment = equipment
        self.step = step
        self.trainingMax = trainingMax
    }
}
