import Foundation
import CenitCore

/// Lo que se leyó de un plan, antes de guardarlo. Es un valor: la pantalla "Revisa tu plan" lo edita y solo al
/// "Guardar" se convierte en rutinas (y ejercicios nuevos) de la biblioteca. Nada entra sin pasar por la revisión.
public struct ImportedPlan: Codable, Hashable, Sendable {
    public var name: String
    public var origin: ImportOrigin
    /// Los días del plan (cenit-1) o las rutinas de la otra app (CSV), en orden.
    public var routines: [ImportedRoutine]
    /// Con `semanas` > 1: el programa (semanas, descargas y el orden de los días).
    public var program: ImportedProgram?
    /// El historial de la otra app (CSV). Vacío en cenit-1 y texto libre.
    public var history: [ImportedWorkout]
    /// Lo que se marcó para revisar (con su línea, si viene de cenit-1).
    public var issues: [ImportIssue]

    public init(name: String, origin: ImportOrigin, routines: [ImportedRoutine], program: ImportedProgram? = nil,
                history: [ImportedWorkout] = [], issues: [ImportIssue] = []) {
        self.name = name
        self.origin = origin
        self.routines = routines
        self.program = program
        self.history = history
        self.issues = issues
    }

    public var exerciseCount: Int { routines.reduce(0) { $0 + $1.exercises.count } }

    /// Nombres distintos de ejercicio en todo el plan y el historial.
    public var distinctExerciseNames: Set<String> {
        var names = Set(routines.flatMap { $0.exercises.map { ExerciseMatcher.normalize($0.name) } })
        for workout in history { names.formUnion(workout.exercises.map { ExerciseMatcher.normalize($0.name) }) }
        return names
    }

    /// Hay errores que impiden guardar (no solo avisos).
    public var hasBlockingIssues: Bool { issues.contains { $0.severity == .error } }
}

/// De dónde vino el plan. Lo usa el resumen de la revisión y el registro de cambios de agentes.
public enum ImportOrigin: Codable, Hashable, Sendable {
    /// El bloque `cenit-1` que entregó la IA del usuario (lectura determinista).
    case cenit1
    /// Texto libre leído por un modelo: el de Apple en el teléfono o uno externo con la clave del usuario.
    case freeText(reader: PlanReaderKind)
    /// El CSV de otra app.
    case csv(CSVApp)
    /// Una rutina que pasó otra persona con Cénit (`SharedRoutine`).
    case shared

    /// Lo generó o lo interpretó un modelo (entra al registro de cambios de agentes).
    public var isModelGenerated: Bool {
        if case .freeText(let reader) = self { return reader == .localModel || reader == .externalModel }
        return false
    }
}

/// Tipo de entrenamiento del plan. Los valores crudos son los de `TrainingType` (CenitDesign) y los de cenit-1.
public enum ImportedTrainingType: String, Codable, CaseIterable, Sendable {
    case empuje, tiron, pierna, full, rapido
}

/// Un día del plan o una rutina de la otra app.
public struct ImportedRoutine: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var type: ImportedTrainingType
    /// El tipo no se conocía (o se adivinó por el nombre) y se deja para confirmar.
    public var typeNeedsConfirmation: Bool
    public var exercises: [ImportedExercise]
    /// Línea del día dentro del texto pegado (cenit-1).
    public var line: Int?

    public init(id: UUID = UUID(), name: String, type: ImportedTrainingType, typeNeedsConfirmation: Bool = false,
                exercises: [ImportedExercise], line: Int? = nil) {
        self.id = id
        self.name = name
        self.type = type
        self.typeNeedsConfirmation = typeNeedsConfirmation
        self.exercises = exercises
        self.line = line
    }
}

/// Un ejercicio del plan: el nombre tal cual lo escribió la IA (o la app) y sus series.
public struct ImportedExercise: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    /// Como venía escrito ("Press inclinado mancuerna", "Bench Press (Barbell)").
    public var name: String
    /// La clave del catálogo, si el archivo la trae (`SharedRoutine`): no hay que adivinar por el nombre.
    public var libraryKey: String?
    public var sets: [ImportedSet]
    /// "8-10": rango de reps de trabajo.
    public var repRange: RepRange?
    public var restSeconds: Int?
    public var progression: DeclaredProgression?
    /// Los ejercicios seguidos con el mismo grupo van en superserie.
    public var supersetGroup: Int?
    public var note: String?
    public var line: Int?

    public init(id: UUID = UUID(), name: String, libraryKey: String? = nil, sets: [ImportedSet], repRange: RepRange? = nil, restSeconds: Int? = nil,
                progression: DeclaredProgression? = nil, supersetGroup: Int? = nil, note: String? = nil, line: Int? = nil) {
        self.id = id
        self.name = name
        self.libraryKey = libraryKey
        self.sets = sets
        self.repRange = repRange
        self.restSeconds = restSeconds
        self.progression = progression
        self.supersetGroup = supersetGroup
        self.note = note
        self.line = line
    }

    public var workingSets: [ImportedSet] { sets.filter { $0.kind.isWorking } }

    /// La regla de progresión para el motor. Sin regla declarada: doble si hay rango, lineal si no.
    /// 5/3/1 y RIR todavía no existen en `ProgressionRule`: se guardan como doble o lineal y quedan para confirmar.
    public func progressionRule(defaultIncrement: Double) -> ProgressionRule {
        let increment = progression?.incrementKg ?? defaultIncrement
        let kind = progression?.kind ?? (repRange != nil ? .double : .linear)
        switch kind {
        case .linear:
            return .linear(increment: increment)
        case .double, .percentage, .reserve, .unknown:
            if let repRange { return .doubleProgression(minReps: repRange.min, maxReps: repRange.max, increment: increment) }
            if kind == .double, let reps = workingSets.first?.reps { return .doubleProgression(minReps: reps, maxReps: reps, increment: increment) }
            return .linear(increment: increment)
        }
    }
}

/// Rango de reps ("8-10").
public struct RepRange: Codable, Hashable, Sendable {
    public var min: Int
    public var max: Int

    public init(min: Int, max: Int) {
        self.min = Swift.min(min, max)
        self.max = Swift.max(min, max)
    }

    public var isSingle: Bool { min == max }
}

/// Una serie importada. Lleva su origen (`RepSource.imported`) siempre.
public struct ImportedSet: Codable, Hashable, Sendable {
    public var kind: SetKind
    public var side: SetSide
    /// Reps (el mínimo del rango, o el mínimo a superar en AMRAP). Nil en series por tiempo o si no venían.
    public var reps: Int?
    /// Kilos. Nil si no venía: "No inventes pesos".
    public var weight: Double?
    public var seconds: Int?
    public var rpe: Double?
    public var dropWeights: [Double]
    public var source: RepSource

    public init(kind: SetKind = .normal, side: SetSide = .both, reps: Int?, weight: Double? = nil, seconds: Int? = nil,
                rpe: Double? = nil, dropWeights: [Double] = [], source: RepSource = .imported) {
        self.kind = kind
        self.side = side
        self.reps = reps
        self.weight = weight
        self.seconds = seconds
        self.rpe = rpe
        self.dropWeights = kind == .drop ? dropWeights : []
        self.source = source
    }

    /// Lo planeado, para la rutina. Sin peso: 0 (se elige en la primera serie).
    public var spec: SetSpec {
        SetSpec(kind: kind, weight: weight ?? 0, reps: kind.isTimed ? nil : (reps ?? 0), side: side,
                seconds: kind.isTimed ? seconds : nil, targetRPE: rpe, dropWeights: dropWeights)
    }
}

/// La progresión que declaró el plan (cenit-1 `progresion` + `incremento_kg`).
public struct DeclaredProgression: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// Sube el peso si completas todo.
        case linear
        /// Sube reps dentro del rango y luego peso.
        case double
        /// 5/3/1, por % del máximo.
        case percentage
        /// Por repeticiones en reserva.
        case reserve
        /// No se conoció: se usa doble y se deja para confirmar.
        case unknown
    }

    public var kind: Kind
    public var incrementKg: Double?
    /// Lo que venía escrito, para mostrarlo si no se conoció.
    public var raw: String?

    public init(kind: Kind, incrementKg: Double? = nil, raw: String? = nil) {
        self.kind = kind
        self.incrementKg = incrementKg
        self.raw = raw
    }

    /// El motor de progresión todavía no la tiene: se guarda la más cercana y se pide confirmar.
    public var needsConfirmation: Bool { kind == .unknown || kind == .percentage || kind == .reserve }
}

/// Un programa de varias semanas. Lo guarda un `ProgramSink`.
public struct ImportedProgram: Codable, Hashable, Sendable {
    public var name: String
    public var weeks: Int
    /// Semanas de descarga (desde 1).
    public var deloadWeeks: [Int]
    /// Los días en orden: ids de `ImportedRoutine`.
    public var dayIDs: [UUID]

    public init(name: String, weeks: Int, deloadWeeks: [Int], dayIDs: [UUID]) {
        self.name = name
        self.weeks = weeks
        self.deloadWeeks = deloadWeeks
        self.dayIDs = dayIDs
    }
}

/// Una sesión del historial de otra app.
public struct ImportedWorkout: Codable, Hashable, Sendable, Identifiable {
    public struct Exercise: Codable, Hashable, Sendable {
        public var name: String
        public var sets: [ImportedSet]
        public var supersetGroup: Int?
        public var note: String?

        public init(name: String, sets: [ImportedSet], supersetGroup: Int? = nil, note: String? = nil) {
            self.name = name
            self.sets = sets
            self.supersetGroup = supersetGroup
            self.note = note
        }
    }

    public var id: UUID
    public var name: String
    public var startedAt: Date
    public var duration: TimeInterval?
    public var note: String?
    public var exercises: [Exercise]

    public init(id: UUID = UUID(), name: String, startedAt: Date, duration: TimeInterval? = nil, note: String? = nil,
                exercises: [Exercise]) {
        self.id = id
        self.name = name
        self.startedAt = startedAt
        self.duration = duration
        self.note = note
        self.exercises = exercises
    }
}

/// Algo que se marcó para revisar. La app arma el texto (español e inglés) con `code`.
public struct ImportIssue: Codable, Hashable, Sendable {
    public enum Severity: String, Codable, Sendable {
        /// Se corrigió solo (o se usó un valor por omisión) y se avisa.
        case warning
        /// Falta algo obligatorio: se marca en la revisión.
        case error
    }

    public enum Code: Codable, Hashable, Sendable {
        /// El JSON no se pudo leer en esta línea.
        case syntax(LineJSON.SyntaxProblem)
        /// El bloque dice otro formato ("cenit-2").
        case unsupportedFormat(String)
        case missingPlanName
        case noDays
        case missingDayName(day: Int)
        case unknownType(String)
        case noExercises(day: String)
        case missingExerciseName
        case missingSets(exercise: String)
        case missingReps(exercise: String)
        case invalidReps(exercise: String, value: String)
        case unknownProgression(exercise: String, value: String)
        case progressionNotSupported(exercise: String, kind: DeclaredProgression.Kind)
        case unknownSetKind(exercise: String, value: String)
        case supersetPartnerNotFound(exercise: String, partner: String)
        case invalidWeeks(String)
        case deloadOutOfRange(week: Int)
        /// CSV: una fila que no se pudo leer.
        case unreadableRow
        /// CSV: no se reconocieron las columnas.
        case unknownColumns
    }

    public var code: Code
    public var severity: Severity
    /// Línea dentro del texto pegado o del archivo (desde 1).
    public var line: Int?

    public init(_ code: Code, severity: Severity, line: Int? = nil) {
        self.code = code
        self.severity = severity
        self.line = line
    }
}
