import Foundation

/// Esfuerzo en cinco niveles: el de la serie (barras de RPE de la sesión) y el de la sesión ("¿Qué tan dura fue?" del Fin).
public enum EffortLevel: String, Codable, CaseIterable, Sendable, Comparable {
    case easy, good, hard, veryHard, maxEffort

    /// RPE de la serie: fácil 6 · bien 7 · duro 8 · muy duro 9 · al límite 10.
    public var rpe: Double {
        switch self {
        case .easy: 6
        case .good: 7
        case .hard: 8
        case .veryHard: 9
        case .maxEffort: 10
        }
    }

    /// Reps en reserva: 4 (o más), 3, 2, 1, 0.
    public var repsInReserve: Int { Int(10 - rpe) }

    /// Valor que se escribe en Salud (`workoutEffortScore`, 1 a 10). Sigue las bandas de Apple:
    /// 1–3 fácil, 4–6 moderado, 7–8 duro, 9–10 al límite; "duro" y "muy duro" parten la banda 7–8.
    public var healthEffortScore: Int {
        switch self {
        case .easy: 3
        case .good: 5
        case .hard: 7
        case .veryHard: 8
        case .maxEffort: 10
        }
    }

    /// Nivel desde el estimado del reloj o de Salud (por ejemplo, "Reloj: 7" es duro).
    public init(healthEffortScore score: Int) {
        switch score {
        case ...3: self = .easy
        case 4...6: self = .good
        case 7: self = .hard
        case 8: self = .veryHard
        default: self = .maxEffort
        }
    }

    /// Nivel desde un RPE de serie (redondeado).
    public init(rpe: Double) {
        switch rpe.rounded() {
        case ...6: self = .easy
        case 7: self = .good
        case 8: self = .hard
        case 9: self = .veryHard
        default: self = .maxEffort
        }
    }

    private var order: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (lhs: EffortLevel, rhs: EffortLevel) -> Bool { lhs.order < rhs.order }
}

/// Cumplimiento de un programa.
public enum Compliance {
    /// Una sesión cuenta como completada con el 70 % de sus series de trabajo.
    public static let completedThreshold = 0.7

    public static func sessionCounts(workingDone: Int, workingPlanned: Int) -> Bool {
        workingPlanned > 0 && Double(workingDone) / Double(workingPlanned) >= completedThreshold - 1e-9
    }

    /// Sesiones del programa completadas ÷ sesiones planeadas hasta hoy.
    public static func ratio(completed: Int, planned: Int) -> Double {
        planned == 0 ? 0 : Double(completed) / Double(planned)
    }
}

/// Datos de Salud del entrenamiento, si los hay. El dominio no los calcula; solo los lleva al resumen.
public struct WorkoutHealth: Codable, Hashable, Sendable {
    public var activeKilocalories: Double?
    public var averageHeartRate: Double?
    public var peakHeartRate: Double?
    /// Estimado de esfuerzo del reloj (1 a 10), si existe.
    public var estimatedEffortScore: Int?

    public init(activeKilocalories: Double? = nil, averageHeartRate: Double? = nil, peakHeartRate: Double? = nil,
                estimatedEffortScore: Int? = nil) {
        self.activeKilocalories = activeKilocalories
        self.averageHeartRate = averageHeartRate
        self.peakHeartRate = peakHeartRate
        self.estimatedEffortScore = estimatedEffortScore
    }
}

/// Una serie en el resumen: un punto de "Lo que hiciste".
public struct SetSummary: Codable, Hashable, Sendable {
    public var ref: SetRef
    public var kind: SetKind
    /// Hecha, saltada o pendiente (= no hecha, si la sesión terminó antes).
    public var status: SetStatus
    public var performance: SetPerformance?
    public var seconds: Int?
    public var isRecord: Bool
    /// El lado que se hizo (una unilateral puede ser de un solo lado). Nil si no se hizo.
    public var side: SetSide?
}

public struct ExerciseSummary: Codable, Hashable, Sendable {
    public var slot: String
    public var exerciseID: String
    public var name: String
    public var sets: [SetSummary]
    /// Mejor serie de trabajo: la más pesada y, en empate, la de más reps. Nil si no se hizo ninguna.
    public var best: SetPerformance?
    /// En series por tiempo, la más larga.
    public var bestSeconds: Int?
    public var hasRecord: Bool
    public var workingDone: Int
    public var workingPlanned: Int
    /// Ninguna serie hecha: "no hecho".
    public var isUndone: Bool { workingDone == 0 && sets.allSatisfy { $0.status != .done } }
}

/// Un récord por ejercicio para el Fin ("Press banca · Antes 97.5 × 6 · 100 × 6").
public struct RecordHighlight: Codable, Hashable, Sendable {
    public var exerciseID: String
    public var name: String
    /// Todos los tipos que se rompieron, en orden de prioridad.
    public var kinds: [RecordKind]
    /// La serie y su "antes" según el tipo de mayor prioridad.
    public var performance: SetPerformance
    public var previous: SetPerformance
}

/// Todo lo que muestra el Fin. Datos puros, para la UI, Salud, el resumen de Foundation Models y los agentes.
public struct WorkoutSummary: Codable, Hashable, Sendable {
    public var routineName: String
    public var startedAt: Date
    public var endedAt: Date
    /// Tiempo activo, sin pausas.
    public var duration: TimeInterval
    /// Series de trabajo hechas y planeadas (las saltadas cuentan como planeadas).
    public var workingSetsDone: Int
    public var workingSetsPlanned: Int
    /// Kilos levantados en series de trabajo (peso × reps, con los tramos de los drops).
    public var volume: Double
    public var records: [SessionRecord]
    public var highlights: [RecordHighlight]
    public var exercises: [ExerciseSummary]
    public var endedEarly: Bool
    /// Cuenta para el cumplimiento del programa (70 % de las series de trabajo).
    public var countsAsCompleted: Bool
    public var effort: EffortLevel?
    public var health: WorkoutHealth?

    /// "8.4 t levantadas".
    public var tonnes: Double { volume / 1000 }
}

extension WorkoutSession {
    /// Resumen del Fin. Si la sesión no ha terminado, usa `now` como fin.
    public func summary(effort: EffortLevel? = nil, health: WorkoutHealth? = nil, now: Date = .now) -> WorkoutSummary {
        let records = records
        let recordRefs = Set(records.map(\.ref))
        var exercises: [ExerciseSummary] = []
        for ex in self.exercises {
            let sets = ex.sets.indices.map { index -> SetSummary in
                let ref = SetRef(slot: ex.id, index: index)
                let log = log(ref)
                var status = status(of: ref)
                if status == .current { status = .pending }
                // Si la serie hecha se corrigió de tipo ("Normal" → "Al fallo"), manda lo corregido.
                return SetSummary(ref: ref, kind: log?.kind ?? ex.sets[index].kind, status: status, performance: log?.performance,
                                  seconds: log?.seconds, isRecord: recordRefs.contains(ref), side: log?.side)
            }
            let working = sets.filter { $0.kind.isWorking }
            let done = working.filter { $0.status == .done }
            let lifted = done.filter { !$0.kind.isTimed }.compactMap(\.performance)
            let best = lifted.max { ($0.weight, $0.reps) < ($1.weight, $1.reps) }
            exercises.append(ExerciseSummary(slot: ex.id, exerciseID: ex.exerciseID, name: ex.name, sets: sets, best: best,
                                             bestSeconds: done.compactMap(\.seconds).max(), hasRecord: sets.contains(where: \.isRecord),
                                             workingDone: done.count, workingPlanned: working.count))
        }

        var highlights: [RecordHighlight] = []
        for exercise in exercises where exercise.hasRecord {
            let mine = records.filter { $0.ref.slot == exercise.slot }.map(\.record)
            let kinds = RecordKind.allCases.filter { kind in mine.contains { $0.kind == kind } }
            guard let top = kinds.first, let pick = mine.filter({ $0.kind == top }).max(by: { $0.value < $1.value }) else { continue }
            highlights.append(RecordHighlight(exerciseID: exercise.exerciseID, name: exercise.name, kinds: kinds,
                                              performance: pick.performance, previous: pick.previous))
        }

        let done = exercises.reduce(0) { $0 + $1.workingDone }
        let planned = exercises.reduce(0) { $0 + $1.workingPlanned }
        let end = endedAt ?? now
        return WorkoutSummary(routineName: routineName, startedAt: startedAt, endedAt: end, duration: activeDuration(at: end),
                              workingSetsDone: done, workingSetsPlanned: planned,
                              volume: logs.filter(\.kind.isWorking).reduce(0) { $0 + $1.volume },
                              records: records, highlights: highlights, exercises: exercises,
                              endedEarly: endedAt == nil ? steps.contains { isPending($0) } : endedEarly,
                              countsAsCompleted: Compliance.sessionCounts(workingDone: done, workingPlanned: planned),
                              effort: effort ?? health?.estimatedEffortScore.map { EffortLevel(healthEffortScore: $0) },
                              health: health)
    }
}
