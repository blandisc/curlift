import Foundation

// MARK: - El programa
//
// API pública, estable y `Codable` (Importar plan crea programas con ella; ver `ProgramFormat.version`):
//
// Definición (lo que se guarda y se importa)
// - `Program`: id, nombre y resumen en dos idiomas (`ProgramText`), nivel, meta, semanas, los días de cada semana
//   (`ProgramDay`), semanas de descarga y de prueba, largo del ciclo (5/3/1), la política de descarga (`DeloadPolicy`),
//   los ejercicios clave ("Cómo sube cada ejercicio") y la proyección de la gráfica de Explorar (`ProgramProjection`).
//   `Program.validate()` dice qué le falta a un programa importado.
// - `ProgramDay`: un día de la semana del programa: nombre, tipo (`TrainingType.rawValue` de CenitDesign: "empuje",
//   "tiron", "pierna", "full", "rapido"), día preferido (1 = lunes), la rutina enlazada (`routineKey`) y sus ejercicios.
// - `ProgramExercise`: ejercicio (`exerciseKey` del catálogo; `name` si no existe), series, reps (o rango), última serie
//   AMRAP, RIR objetivo, peso inicial y la regla de progresión declarada (`ProgressionRule`).
// - `ProgressionRule` (en `Progression.swift`): lineal, doble progresión, % del Training Max (5/3/1) y por reserva (RIR).
//
// Avance (se calcula, no se guarda)
// - `ProgramEnrollment`: el programa en curso: fecha de inicio, pausa, fin, Training Max por ejercicio y descargas
//   aceptadas.
// - `ProgramSessionRecord`: una sesión hecha desde el programa (semana y día fijados al empezarla, series hechas y planeadas).
// - `ProgramSchedule.status(...)` → `ProgramStatus`: en qué semana vas, el día que toca, cada semana con sus días
//   (hecho, toca, pendiente), cumplimiento (70 %, `Compliance`) y sesiones a tiempo.
// - `ProgramEngine.prescribe(...)` → `ProgramPrescription`: las series de hoy de un ejercicio, con la descarga aplicada
//   y su `ProgressionProposal` (regla, dato de entrada y resultado: el `reason` estructurado).
// - `ProgramEngine.today(...)` → `ProgramToday`: lo que toca hoy según el programa.
// - `DeloadDetector.suggest(...)` → `DeloadSuggestion`: la descarga detectada (nunca se inserta sola).
// - `ProgramProjector.stairs(...)`: el peso semana a semana del ejercicio de la proyección (la "escalera" de Explorar).
//
// Todo es determinista: con los mismos datos sale lo mismo.

/// Versión del formato de `Program` en JSON. Sube solo con cambios que rompen; los campos nuevos son opcionales.
public enum ProgramFormat {
    public static let version = 1
}

/// Un texto en los dos idiomas de la app. Un programa importado puede traer el mismo texto en ambos.
public struct ProgramText: Codable, Hashable, Sendable {
    public var es: String
    public var en: String

    public init(_ es: String, en: String? = nil) {
        self.es = es
        self.en = en ?? es
    }

    /// El texto en el idioma pedido (inglés si `english`, si existe).
    public func resolved(english: Bool) -> String { english && !en.isEmpty ? en : es }
}

public enum ProgramLevel: String, Codable, CaseIterable, Sendable {
    case beginner, intermediate, advanced
}

public enum ProgramGoal: String, Codable, CaseIterable, Sendable {
    case strength, hypertrophy, general
}

/// De dónde viene el programa.
public enum ProgramSource: String, Codable, Sendable {
    /// Del catálogo de Cénit (Explorar).
    case catalog
    /// De Importar plan.
    case imported
    /// Hecho por la persona.
    case custom
}

/// Un ejercicio dentro de un día del programa, con su regla declarada.
public struct ProgramExercise: Codable, Hashable, Sendable {
    /// Llave del ejercicio en el catálogo de la app.
    public var exerciseKey: String
    /// Nombre si el ejercicio no está en el catálogo (lo trae un plan importado).
    public var name: ProgramText?
    /// Series de trabajo.
    public var sets: Int
    /// Reps objetivo (el mínimo del rango en doble progresión).
    public var reps: Int
    /// Tope del rango de reps, si lo hay ("8 a 10").
    public var maxReps: Int?
    /// La última serie es AMRAP (tantas como puedas).
    public var lastSetAMRAP: Bool
    /// Reps en reserva objetivo.
    public var targetRIR: Double?
    /// Peso de arranque cuando no hay historial.
    public var startWeight: Double?
    public var rule: ProgressionRule
    /// Series por tiempo (la plancha): los segundos de cada una. Nil: van por reps.
    public var seconds: Int?
    /// Tope del rango de tiempo ("30 a 60 s"). Nil: siempre `seconds`.
    public var maxSeconds: Int?
    /// Descanso entre series, en segundos. Nil: el general de la app.
    public var restSeconds: Int?
    /// Los ejercicios del día con el mismo número van en pareja: haces uno, luego el otro, y descansas.
    public var pair: Int?

    public init(exerciseKey: String, name: ProgramText? = nil, sets: Int, reps: Int, maxReps: Int? = nil,
                lastSetAMRAP: Bool = false, targetRIR: Double? = nil, startWeight: Double? = nil, rule: ProgressionRule,
                seconds: Int? = nil, maxSeconds: Int? = nil, restSeconds: Int? = nil, pair: Int? = nil) {
        self.seconds = seconds
        self.maxSeconds = maxSeconds
        self.restSeconds = restSeconds
        self.pair = pair
        self.exerciseKey = exerciseKey
        self.name = name
        self.sets = sets
        self.reps = reps
        self.maxReps = maxReps
        self.lastSetAMRAP = lastSetAMRAP
        self.targetRIR = targetRIR
        self.startWeight = startWeight
        self.rule = rule
    }

    enum CodingKeys: String, CodingKey {
        case exerciseKey, name, sets, reps, maxReps, lastSetAMRAP, targetRIR, startWeight, rule, seconds, maxSeconds,
             restSeconds, pair
    }

    /// Tolerante: los campos opcionales pueden faltar en un JSON importado.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exerciseKey = try c.decode(String.self, forKey: .exerciseKey)
        name = try c.decodeIfPresent(ProgramText.self, forKey: .name)
        sets = try c.decodeIfPresent(Int.self, forKey: .sets) ?? 3
        reps = try c.decodeIfPresent(Int.self, forKey: .reps) ?? 8
        maxReps = try c.decodeIfPresent(Int.self, forKey: .maxReps)
        lastSetAMRAP = try c.decodeIfPresent(Bool.self, forKey: .lastSetAMRAP) ?? false
        targetRIR = try c.decodeIfPresent(Double.self, forKey: .targetRIR)
        startWeight = try c.decodeIfPresent(Double.self, forKey: .startWeight)
        rule = try c.decode(ProgressionRule.self, forKey: .rule)
        seconds = try c.decodeIfPresent(Int.self, forKey: .seconds)
        maxSeconds = try c.decodeIfPresent(Int.self, forKey: .maxSeconds)
        restSeconds = try c.decodeIfPresent(Int.self, forKey: .restSeconds)
        pair = try c.decodeIfPresent(Int.self, forKey: .pair)
    }

    /// Las reps de una sesión pasada caen en lo que pide este ejercicio.
    public func covers(reps done: Int) -> Bool { (reps...max(reps, maxReps ?? reps)).contains(done) }

    /// Los segundos de hoy: el mínimo del rango y, si la última vez llegaste, `Self.secondsStep` más, sin pasar del tope.
    public func seconds(after last: Int?) -> Int? {
        guard let seconds else { return nil }
        guard let maxSeconds, let last, last >= seconds else { return seconds }
        return max(seconds, min(maxSeconds, last + Self.secondsStep))
    }

    static let secondsStep = 5
}

/// Un día de la semana del programa ("Empuje B").
public struct ProgramDay: Codable, Hashable, Sendable, Identifiable {
    /// Estable dentro del programa ("d1").
    public var id: String
    public var name: ProgramText
    /// `TrainingType.rawValue` (CenitDesign): "empuje", "tiron", "pierna", "full", "rapido".
    public var trainingType: String
    /// Día de la semana sugerido, desde el lunes (1 = lunes … 7 = domingo).
    public var preferredWeekday: Int?
    /// La rutina de la app que hace este día. Nil hasta que se enlaza o se crea al empezar el programa.
    public var routineKey: String?
    public var estimatedMinutes: Int?
    public var exercises: [ProgramExercise]

    public init(id: String, name: ProgramText, trainingType: String, preferredWeekday: Int? = nil, routineKey: String? = nil,
                estimatedMinutes: Int? = nil, exercises: [ProgramExercise] = []) {
        self.id = id
        self.name = name
        self.trainingType = trainingType
        self.preferredWeekday = preferredWeekday
        self.routineKey = routineKey
        self.estimatedMinutes = estimatedMinutes
        self.exercises = exercises
    }

    enum CodingKeys: String, CodingKey {
        case id, name, trainingType, preferredWeekday, routineKey, estimatedMinutes, exercises
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(ProgramText.self, forKey: .name)
        trainingType = try c.decodeIfPresent(String.self, forKey: .trainingType) ?? "full"
        preferredWeekday = try c.decodeIfPresent(Int.self, forKey: .preferredWeekday)
        routineKey = try c.decodeIfPresent(String.self, forKey: .routineKey)
        estimatedMinutes = try c.decodeIfPresent(Int.self, forKey: .estimatedMinutes)
        exercises = try c.decodeIfPresent([ProgramExercise].self, forKey: .exercises) ?? []
    }
}

/// Qué es una semana del programa.
public enum ProgramWeekKind: String, Codable, Sendable {
    case normal
    /// Descarga: menos series y el mismo peso o un poco menos.
    case deload
    /// Prueba de récords.
    case test
}

/// Cómo se descarga: el 60 % de las series y el mismo peso o un 10 % menos.
public struct DeloadPolicy: Codable, Hashable, Sendable {
    /// Fracción de las series de trabajo que se hacen (se redondea hacia arriba; al menos una).
    public var setsFraction: Double
    /// Fracción del peso (1 = el mismo).
    public var weightFraction: Double

    public init(setsFraction: Double = 0.6, weightFraction: Double = 0.9) {
        self.setsFraction = setsFraction
        self.weightFraction = weightFraction
    }

    public static let standard = DeloadPolicy()

    /// Series de trabajo en descarga.
    public func sets(from count: Int) -> Int {
        guard count > 0 else { return 0 }
        return max(1, Int((Double(count) * setsFraction - 1e-9).rounded(.up)))
    }
}

/// La proyección de Explorar: el peso de un ejercicio de arranque a fin, "con tus números · estimado".
public struct ProgramProjection: Codable, Hashable, Sendable {
    public var exerciseKey: String
    /// Peso de arranque si no hay historial de ese ejercicio.
    public var referenceStart: Double
    /// Ganancia esperada al terminar, como fracción (0.15 = +15 %). La declara la plantilla.
    public var expectedGain: Double

    public init(exerciseKey: String, referenceStart: Double, expectedGain: Double) {
        self.exerciseKey = exerciseKey
        self.referenceStart = referenceStart
        self.expectedGain = expectedGain
    }
}

/// Un programa: semanas, días y la regla de cada ejercicio.
public struct Program: Codable, Hashable, Sendable, Identifiable {
    public var format: Int
    public var id: String
    public var name: ProgramText
    /// "Sube en lineal y doble progresión. Descarga en la semana 8."
    public var summary: ProgramText
    public var level: ProgramLevel?
    public var goal: ProgramGoal?
    public var source: ProgramSource
    public var weeksCount: Int
    /// Los días de cada semana, en orden. Todas las semanas tienen los mismos días.
    public var days: [ProgramDay]
    /// Semanas de descarga fija (desde 1).
    public var deloadWeeks: [Int]
    /// Semanas de prueba de récords (desde 1).
    public var testWeeks: [Int]
    /// Semanas por ciclo (5/3/1: 4). Nil si no tiene ciclos.
    public var cycleLength: Int?
    public var deload: DeloadPolicy
    /// Los ejercicios que se muestran en "Cómo sube cada ejercicio", en orden.
    public var keyLifts: [String]
    public var projection: ProgramProjection?
    /// Los días que se alternan cuando hay más sesiones por semana que días distintos (A y B, tres veces por semana: A, B, A
    /// y la que sigue B, A, B). `days` son los lugares de la semana, con lo que toca en la primera; `inWeek(_:)` pone lo
    /// de cualquier otra. Nil: todas las semanas llevan los mismos días.
    public var rotation: [ProgramDay]?

    public init(id: String, name: ProgramText, summary: ProgramText = ProgramText(""), level: ProgramLevel? = nil,
                goal: ProgramGoal? = nil, source: ProgramSource = .custom, weeksCount: Int, days: [ProgramDay],
                deloadWeeks: [Int] = [], testWeeks: [Int] = [], cycleLength: Int? = nil, deload: DeloadPolicy = .standard,
                keyLifts: [String] = [], projection: ProgramProjection? = nil, rotation: [ProgramDay]? = nil) {
        self.rotation = rotation
        self.format = ProgramFormat.version
        self.id = id
        self.name = name
        self.summary = summary
        self.level = level
        self.goal = goal
        self.source = source
        self.weeksCount = weeksCount
        self.days = days
        self.deloadWeeks = deloadWeeks
        self.testWeeks = testWeeks
        self.cycleLength = cycleLength
        self.deload = deload
        self.keyLifts = keyLifts
        self.projection = projection
    }

    enum CodingKeys: String, CodingKey {
        case format, id, name, summary, level, goal, source, weeksCount, days, deloadWeeks, testWeeks, cycleLength, deload,
             keyLifts, projection, rotation
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = try c.decodeIfPresent(Int.self, forKey: .format) ?? ProgramFormat.version
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(ProgramText.self, forKey: .name)
        summary = try c.decodeIfPresent(ProgramText.self, forKey: .summary) ?? ProgramText("")
        level = try c.decodeIfPresent(ProgramLevel.self, forKey: .level)
        goal = try c.decodeIfPresent(ProgramGoal.self, forKey: .goal)
        source = try c.decodeIfPresent(ProgramSource.self, forKey: .source) ?? .imported
        weeksCount = try c.decode(Int.self, forKey: .weeksCount)
        days = try c.decode([ProgramDay].self, forKey: .days)
        deloadWeeks = try c.decodeIfPresent([Int].self, forKey: .deloadWeeks) ?? []
        testWeeks = try c.decodeIfPresent([Int].self, forKey: .testWeeks) ?? []
        cycleLength = try c.decodeIfPresent(Int.self, forKey: .cycleLength)
        deload = try c.decodeIfPresent(DeloadPolicy.self, forKey: .deload) ?? .standard
        keyLifts = try c.decodeIfPresent([String].self, forKey: .keyLifts) ?? []
        projection = try c.decodeIfPresent(ProgramProjection.self, forKey: .projection)
        rotation = try c.decodeIfPresent([ProgramDay].self, forKey: .rotation)
    }

    public var daysPerWeek: Int { days.count }
    public var totalSessions: Int { weeksCount * days.count }

    /// Qué es la semana `week` (desde 1). Las descargas aceptadas cuentan como fijas.
    public func kind(ofWeek week: Int, extraDeloads: [Int] = []) -> ProgramWeekKind {
        if testWeeks.contains(week) { return .test }
        if deloadWeeks.contains(week) || extraDeloads.contains(week) { return .deload }
        return .normal
    }

    /// La semana dentro del ciclo (desde 1). Sin ciclo, la semana tal cual.
    public func weekInCycle(_ week: Int) -> Int {
        guard let cycleLength, cycleLength > 0 else { return week }
        return (max(1, week) - 1) % cycleLength + 1
    }

    /// Ciclos cerrados antes de la semana `week`.
    public func completedCycles(before week: Int) -> Int {
        guard let cycleLength, cycleLength > 0 else { return 0 }
        return (max(1, week) - 1) / cycleLength
    }

    public func day(_ id: String) -> ProgramDay? { days.first { $0.id == id } }

    /// El calendario cambia el orden de los turnos, nunca los índices que usa la rotación.
    /// En programas sin fechas completas, los turnos sin fecha conservan su lugar.
    var calendarDays: [ProgramDay] {
        var ordered = days
        let slots = days.indices.filter { days[$0].preferredWeekday != nil }
        let dated = slots.map { days[$0] }.sorted { ($0.preferredWeekday ?? 0) < ($1.preferredWeekday ?? 0) }
        for (index, day) in zip(slots, dated) { ordered[index] = day }
        return ordered
    }

    /// El programa con los días que tocan en la semana `week` (desde 1). Cada lugar conserva su id y su día de la semana;
    /// cambia lo que se entrena. Sin días que se alternan, es el mismo.
    public func inWeek(_ week: Int) -> Program {
        guard let rotation, !rotation.isEmpty else { return self }
        var program = self
        for index in program.days.indices {
            let turn = rotation[((max(1, week) - 1) * days.count + index) % rotation.count]
            program.days[index].name = turn.name
            program.days[index].trainingType = turn.trainingType
            program.days[index].routineKey = turn.routineKey
            program.days[index].estimatedMinutes = turn.estimatedMinutes
            program.days[index].exercises = turn.exercises
        }
        return program
    }

    /// El ejercicio sale en varios días con reps distintas (pesado un día y moderado otro): cada día lleva su propio peso.
    public func variesByDay(_ exerciseKey: String) -> Bool {
        let ranges = days.flatMap(\.exercises).filter { $0.exerciseKey == exerciseKey && $0.seconds == nil }
            .map { [$0.reps, $0.maxReps ?? $0.reps] }
        return Set(ranges).count > 1
    }

    /// Los ejercicios del programa con su regla, sin repetir (el primer día donde aparece manda).
    public var exercisesByKey: [String: ProgramExercise] {
        var result: [String: ProgramExercise] = [:]
        for day in days {
            for exercise in day.exercises where result[exercise.exerciseKey] == nil { result[exercise.exerciseKey] = exercise }
        }
        return result
    }

    /// Lo que le falta a un programa (por ejemplo, uno importado) para poder empezarse.
    public func validate() -> [ProgramIssue] {
        var issues: [ProgramIssue] = []
        if weeksCount < 1 { issues.append(.noWeeks) }
        if days.isEmpty { issues.append(.noDays) }
        if Set(days.map(\.id)).count != days.count { issues.append(.duplicateDayIDs) }
        for day in days where day.exercises.isEmpty && day.routineKey == nil { issues.append(.emptyDay(dayID: day.id)) }
        for week in deloadWeeks + testWeeks where !(1...max(1, weeksCount)).contains(week) {
            issues.append(.weekOutOfRange(week))
        }
        for day in days {
            for exercise in day.exercises where exercise.sets < 1 || exercise.reps < 0 {
                issues.append(.invalidSets(dayID: day.id, exerciseKey: exercise.exerciseKey))
            }
            if let weekday = day.preferredWeekday, !(1...7).contains(weekday) { issues.append(.invalidWeekday(dayID: day.id)) }
        }
        return issues
    }
}

/// Un problema de un programa (Importar lo muestra en "Revisa tu plan").
public enum ProgramIssue: Codable, Hashable, Sendable {
    case noWeeks
    case noDays
    case duplicateDayIDs
    case emptyDay(dayID: String)
    case weekOutOfRange(Int)
    case invalidSets(dayID: String, exerciseKey: String)
    case invalidWeekday(dayID: String)
}

// MARK: - Inscripción y avance

/// El programa en curso de la persona.
public struct ProgramEnrollment: Codable, Hashable, Sendable {
    /// Identificador de esta corrida (un mismo programa se puede empezar otra vez).
    public var id: String
    public var programID: String
    public var startedAt: Date
    /// En pausa desde esta fecha. Nil: activo.
    public var pausedAt: Date?
    public var endedAt: Date?
    /// Training Max por ejercicio (kg): la cifra con la que prescribe el 5/3/1.
    public var trainingMaxes: [String: Double]
    /// Descargas detectadas que la persona aceptó (semanas, desde 1).
    public var acceptedDeloads: [Int]

    public init(id: String, programID: String, startedAt: Date, pausedAt: Date? = nil, endedAt: Date? = nil,
                trainingMaxes: [String: Double] = [:], acceptedDeloads: [Int] = []) {
        self.id = id
        self.programID = programID
        self.startedAt = startedAt
        self.pausedAt = pausedAt
        self.endedAt = endedAt
        self.trainingMaxes = trainingMaxes
        self.acceptedDeloads = acceptedDeloads
    }

    public var isActive: Bool { endedAt == nil }
    public var isPaused: Bool { pausedAt != nil && endedAt == nil }
}

/// Una sesión hecha desde el programa. La semana y el día se fijan al empezarla.
public struct ProgramSessionRecord: Codable, Hashable, Sendable {
    public var date: Date
    public var week: Int
    public var dayID: String
    public var workingDone: Int
    public var workingPlanned: Int

    public init(date: Date, week: Int, dayID: String, workingDone: Int, workingPlanned: Int) {
        self.date = date
        self.week = week
        self.dayID = dayID
        self.workingDone = workingDone
        self.workingPlanned = workingPlanned
    }

    /// Cuenta como completada con el 70 % de sus series de trabajo.
    public var isCompleted: Bool { Compliance.sessionCounts(workingDone: workingDone, workingPlanned: workingPlanned) }
}

/// El estado de un día dentro de una semana del programa.
public enum ProgramDayState: String, Codable, Sendable {
    case done
    /// El que sigue (el primero sin hacer de la semana actual).
    case next
    case pending
}

public struct ProgramDayStatus: Codable, Hashable, Sendable {
    public var dayID: String
    public var state: ProgramDayState
    /// Cuándo se hizo.
    public var date: Date?
}

public struct ProgramWeekStatus: Codable, Hashable, Sendable {
    public var index: Int
    public var kind: ProgramWeekKind
    public var days: [ProgramDayStatus]

    /// Los turnos por hacer, con las rutinas de esta semana.
    public func pendingDays(in program: Program) -> [ProgramDay] {
        program.inWeek(index).calendarDays.filter { day in
            days.contains { $0.dayID == day.id && $0.state != .done }
        }
    }

    public var isComplete: Bool { days.allSatisfy { $0.state == .done } }
    public var doneCount: Int { days.filter { $0.state == .done }.count }
}

/// En qué semana vas y cómo vas.
public struct ProgramStatus: Codable, Hashable, Sendable {
    /// La semana actual (desde 1): la primera con días sin hacer. Al terminar, la última.
    public var currentWeek: Int
    public var weeksCount: Int
    public var weeks: [ProgramWeekStatus]
    public var isFinished: Bool
    public var isPaused: Bool
    /// El día que sigue. Nil al terminar.
    public var nextDayID: String?
    /// Sesiones completadas (70 % o más).
    public var completedSessions: Int
    /// Sesiones que ya tocaban: las completadas más las de la semana actual cuyo día preferido ya pasó.
    public var plannedToDate: Int
    /// Completadas en la misma semana de calendario que la primera de su semana del programa.
    public var onTimeSessions: Int
    /// Días sin hacer que quedan en la semana actual.
    public var remainingThisWeek: Int

    public var compliance: Double { Compliance.ratio(completed: min(completedSessions, plannedToDate), planned: plannedToDate) }
    public var currentWeekKind: ProgramWeekKind { weeks.first { $0.index == currentWeek }?.kind ?? .normal }
    public var progress: Double { weeksCount == 0 ? 0 : Double(completedSessions) / Double(weeksCount * max(1, weeks.first?.days.count ?? 1)) }
}

public enum ProgramSchedule {
    /// Calcula el avance: se avanza por sesiones completadas, no por calendario.
    /// - Parameters:
    ///   - records: las sesiones hechas desde este programa (de esta inscripción).
    ///   - today: hoy, para lo que ya tocaba.
    ///   - calendar: con la semana desde el lunes.
    public static func status(program: Program, enrollment: ProgramEnrollment, records: [ProgramSessionRecord],
                              today: Date, calendar: Calendar) -> ProgramStatus {
        let weeksCount = max(1, program.weeksCount)
        var done: [Int: [String: Date]] = [:]
        var completed = 0
        var onTime = 0
        var anchor: [Int: Date] = [:]
        for record in records.sorted(by: { $0.date < $1.date }) where record.isCompleted {
            guard (1...weeksCount).contains(record.week), program.day(record.dayID) != nil,
                  done[record.week]?[record.dayID] == nil else { continue }
            done[record.week, default: [:]][record.dayID] = record.date
            completed += 1
            if let first = anchor[record.week] {
                if calendar.isDate(first, equalTo: record.date, toGranularity: .weekOfYear) { onTime += 1 }
            } else {
                anchor[record.week] = record.date
                onTime += 1
            }
        }
        let current = (1...weeksCount).first { week in program.days.contains { done[week]?[$0.id] == nil } }
        let finished = current == nil
        let currentWeek = current ?? weeksCount
        let nextDay = current.flatMap { week in program.calendarDays.first { done[week]?[$0.id] == nil } }
        let weeks = (1...weeksCount).map { week in
            ProgramWeekStatus(index: week, kind: program.kind(ofWeek: week, extraDeloads: enrollment.acceptedDeloads),
                              days: program.days.map { day in
                                  let date = done[week]?[day.id]
                                  let state: ProgramDayState = date != nil ? .done
                                      : (week == current && day.id == nextDay?.id ? .next : .pending)
                                  return ProgramDayStatus(dayID: day.id, state: state, date: date)
                              })
        }
        // Lo que ya tocaba esta semana: días sin hacer cuyo día preferido ya pasó (hoy no cuenta todavía).
        var overdue = 0
        var remaining = 0
        if let current {
            let todayWeekday = mondayBasedWeekday(today, calendar: calendar)
            let weekStarted = done[current] != nil
                || (current == 1 && calendar.isDate(enrollment.startedAt, equalTo: today, toGranularity: .weekOfYear))
            // La primera semana empezada a media semana: lo que tocaba antes de empezar no va atrasado.
            let startWeekday = current == 1 && calendar.isDate(enrollment.startedAt, equalTo: today, toGranularity: .weekOfYear)
                ? mondayBasedWeekday(enrollment.startedAt, calendar: calendar) : 1
            for day in program.days where done[current]?[day.id] == nil {
                remaining += 1
                if weekStarted, let weekday = day.preferredWeekday, weekday < todayWeekday, weekday >= startWeekday { overdue += 1 }
            }
        }
        return ProgramStatus(currentWeek: currentWeek, weeksCount: weeksCount, weeks: weeks, isFinished: finished,
                             isPaused: enrollment.isPaused, nextDayID: nextDay?.id, completedSessions: completed,
                             plannedToDate: completed + overdue, onTimeSessions: onTime, remainingThisWeek: remaining)
    }

    /// Día de la semana desde el lunes (1 = lunes … 7 = domingo).
    public static func mondayBasedWeekday(_ date: Date, calendar: Calendar) -> Int {
        let weekday = calendar.component(.weekday, from: date)
        return weekday == 1 ? 7 : weekday - 1
    }
}

// MARK: - Lo que toca hoy

/// El contexto que la regla necesita además del historial.
public struct ProgressionContext: Codable, Hashable, Sendable {
    /// Training Max del ejercicio (5/3/1). Nil: se estima con el 90 % del e1RM del historial.
    public var trainingMax: Double?
    /// Semana dentro del ciclo (desde 1), para la tabla de porcentajes.
    public var weekInCycle: Int
    /// Peso corporal, si se conoce: el RIR de un ejercicio con lastre lo suma para estimar.
    public var bodyweight: Double?
    /// El peso es lastre sobre el cuerpo (dominadas, fondos).
    public var loadIsExtra: Bool
    /// Las reps de la rutina o del programa. Con saltos de peso grandes la lineal suma reps antes de subir, y al subir
    /// regresa a estas. Nil: las de la última vez.
    public var plannedReps: Int?
    /// Cuándo es la sesión, para notar una pausa larga. Nil: no se revisa.
    public var now: Date?

    public init(trainingMax: Double? = nil, weekInCycle: Int = 1, bodyweight: Double? = nil, loadIsExtra: Bool = false,
                plannedReps: Int? = nil, now: Date? = nil) {
        self.plannedReps = plannedReps
        self.now = now
        self.trainingMax = trainingMax
        self.weekInCycle = weekInCycle
        self.bodyweight = bodyweight
        self.loadIsExtra = loadIsExtra
    }
}

/// Las series de hoy de un ejercicio del programa.
public struct ProgramPrescription: Codable, Hashable, Sendable {
    public var exerciseKey: String
    public var sets: [SetSpec]
    public var proposal: ProgressionProposal
    public var weekKind: ProgramWeekKind
}

/// Lo que toca hoy según el programa.
public struct ProgramToday: Codable, Hashable, Sendable {
    public var week: Int
    public var weekKind: ProgramWeekKind
    public var day: ProgramDay
    /// El calendario efectivo coloca esta sesión hoy, después de aplicar retrasos y descansos.
    public var isScheduledToday: Bool
}

extension ProgramStatus {
    /// Próximo día del ciclo, aunque aún no tenga fecha esta semana.
    public func nextDay(in program: Program) -> ProgramDay? {
        guard !isFinished, !isPaused, let nextDayID else { return nil }
        return program.inWeek(currentWeek).day(nextDayID)
    }
}

public enum ProgramEngine {
    /// El día que sigue y si toca hoy. Nil si el programa terminó o está en pausa.
    public static func today(program: Program, status: ProgramStatus, today: Date, calendar: Calendar) -> ProgramToday? {
        guard let day = status.nextDay(in: program) else { return nil }
        let weekday = ProgramSchedule.mondayBasedWeekday(today, calendar: calendar)
        let plan = ProgramCalendar.upcoming(program: program, status: status, today: today, calendar: calendar)
        return ProgramToday(week: status.currentWeek, weekKind: status.currentWeekKind, day: day,
                            isScheduledToday: plan[weekday] == day.id)
    }

    /// Las series de hoy de un ejercicio: la regla con el historial, y la descarga si la semana lo es.
    ///
    /// - Parameters:
    ///   - otherHistory: lo que has hecho de ese ejercicio con otras reps (otro día del programa u otra rutina). Solo se usa
    ///     si `history` viene vacío: de ahí sale con cuánto empezar.
    ///   - lastSeconds: por tiempo, lo más que aguantaste la última vez.
    public static func prescribe(_ exercise: ProgramExercise, week: Int, program: Program, history: [ExerciseOutcome],
                                 trainingMax: Double? = nil, equipment: LoadEquipment = .free, bodyweight: Double? = nil,
                                 loadIsExtra: Bool = false, extraDeloads: [Int] = [], now: Date? = nil,
                                 otherHistory: [ExerciseOutcome] = [], lastSeconds: Int? = nil) -> ProgramPrescription {
        let kind = program.kind(ofWeek: week, extraDeloads: extraDeloads)
        let context = ProgressionContext(trainingMax: trainingMax, weekInCycle: program.weekInCycle(week), bodyweight: bodyweight,
                                         loadIsExtra: loadIsExtra, plannedReps: exercise.reps, now: now)
        var proposal = Progression.next(rule: exercise.rule, history: history, equipment: equipment, context: context)
        if let seconds = exercise.seconds(after: lastSeconds) {
            // Por tiempo no hay peso que subir: solo cambian las series en una semana de descarga.
            let count = kind == .deload ? program.deload.sets(from: exercise.sets) : max(1, exercise.sets)
            return ProgramPrescription(exerciseKey: exercise.exerciseKey, sets: Array(repeating: .timed(seconds: seconds), count: count),
                                       proposal: Progression.next(rule: exercise.rule, history: []), weekKind: kind)
        }
        if history.isEmpty, proposal.weight == 0,
           let start = Readiness.startWeight(reps: exercise.reps, reserve: exercise.targetRIR ?? Readiness.startReserve,
                                             from: otherHistory, equipment: equipment, context: context) ?? exercise.startWeight {
            let rounded = equipment.rounded(start)
            proposal.weight = rounded
            proposal.previousWeight = rounded
        }
        var sets: [SetSpec]
        if let prescribed = proposal.prescribedSets, !prescribed.isEmpty {
            sets = prescribed
        } else {
            let reps = proposal.reps > 0 ? proposal.reps : exercise.reps
            let rpe = exercise.targetRIR.map { 10 - $0 }
            sets = (0..<max(1, exercise.sets)).map { index in
                let amrap = exercise.lastSetAMRAP && index == exercise.sets - 1
                return SetSpec(kind: amrap ? .amrap : .normal, weight: proposal.weight, reps: reps, targetRPE: rpe)
            }
        }
        // Las reglas por porcentaje traen su propia descarga en la tabla (la semana 4 del 5/3/1).
        let tableDeload: Bool = if case .percentOfTrainingMax = exercise.rule { true } else { false }
        if kind == .deload, !tableDeload {
            let count = program.deload.sets(from: sets.count)
            sets = Array(sets.prefix(count)).map { spec in
                var s = spec
                s.weight = equipment.rounded(Progression.lighter(spec.weight, by: 1 - program.deload.weightFraction))
                if s.kind == .amrap { s.kind = .normal }
                return s
            }
            proposal.reason.weekKind = .deload
        }
        return ProgramPrescription(exerciseKey: exercise.exerciseKey, sets: sets, proposal: proposal, weekKind: kind)
    }
}

// MARK: - Descarga detectada

/// Un punto de la tendencia de e1RM de un ejercicio: una sesión.
public struct OneRepMaxPoint: Codable, Hashable, Sendable {
    public var date: Date
    public var oneRepMax: Double
    /// RPE promedio de las series de trabajo. Nil si no se registró.
    public var rpe: Double?

    public init(date: Date, oneRepMax: Double, rpe: Double? = nil) {
        self.date = date
        self.oneRepMax = oneRepMax
        self.rpe = rpe
    }
}

/// Por qué se propone descargar.
public enum DeloadTrigger: Codable, Hashable, Sendable {
    /// El e1RM bajó `drop` (fracción) en `weeks` semanas con esfuerzo igual o mayor.
    case oneRepMaxDrop(exerciseKey: String, drop: Double, weeks: Int)
    /// Llevas `weeks` semanas sin descargar.
    case weeksWithoutDeload(weeks: Int)
}

public struct DeloadSuggestion: Codable, Hashable, Sendable {
    public var trigger: DeloadTrigger
}

public enum DeloadDetector {
    /// Caída de e1RM que dispara la propuesta (5 %).
    public static let dropThreshold = 0.05
    /// Ventana de la tendencia (6 semanas).
    public static let windowWeeks = 6
    /// Semanas seguidas sin descargar que disparan la propuesta.
    public static let maxWeeksWithoutDeload = 6

    /// Propone una descarga (nunca la inserta sola): si el e1RM de un ejercicio bajó 5 % en 6 semanas con esfuerzo igual
    /// o mayor, o si llevas 6 semanas sin descargar (inventario §3.2).
    public static func suggest(trends: [String: [OneRepMaxPoint]], weeksSinceDeload: Int, today: Date,
                               calendar: Calendar) -> DeloadSuggestion? {
        guard let start = calendar.date(byAdding: .weekOfYear, value: -windowWeeks, to: today) else { return nil }
        for key in trends.keys.sorted() {
            let points = (trends[key] ?? []).filter { $0.date >= start && $0.date <= today }.sorted { $0.date < $1.date }
            guard let first = points.first, let last = points.last, first.date < last.date, first.oneRepMax > 0 else { continue }
            let drop = (first.oneRepMax - last.oneRepMax) / first.oneRepMax
            let effortHeld = (last.rpe ?? 0) >= (first.rpe ?? 0) - 1e-9
            if drop >= dropThreshold - 1e-9, effortHeld {
                let weeks = max(1, calendar.dateComponents([.weekOfYear], from: first.date, to: last.date).weekOfYear ?? 0)
                return DeloadSuggestion(trigger: .oneRepMaxDrop(exerciseKey: key, drop: drop, weeks: weeks))
            }
        }
        if weeksSinceDeload >= maxWeeksWithoutDeload {
            return DeloadSuggestion(trigger: .weeksWithoutDeload(weeks: weeksSinceDeload))
        }
        return nil
    }
}

// MARK: - Proyección (la "escalera" de Explorar)

public enum ProgramProjector {
    /// El peso de cada semana del ejercicio de la proyección: de `start` a `start × (1 + ganancia)`, redondeado a lo que
    /// existe; las semanas de descarga bajan según la política (la última semana no, porque muestra a dónde llegas).
    public static func stairs(program: Program, start: Double, equipment: LoadEquipment = .free) -> [Double] {
        let n = max(1, program.weeksCount)
        let gain = program.projection?.expectedGain ?? 0
        let end = start * (1 + gain)
        return (0..<n).map { i in
            let raw = n == 1 ? end : start + (end - start) * Double(i) / Double(n - 1)
            var weight = equipment.rounded(raw)
            if program.deloadWeeks.contains(i + 1), i < n - 1 {
                weight = equipment.rounded(weight * program.deload.weightFraction)
            }
            return weight
        }
    }

    /// Un levantamiento en el programa ("Cómo sube"): de dónde empezó a dónde termina en la última semana y dónde vas.
    public struct LiftPath: Hashable, Sendable {
        public var start: Double
        public var end: Double
        public var current: Double
        /// Dónde vas, de 0 (el inicio) a 1 (el final).
        public var fraction: Double
    }

    /// El camino de un levantamiento: el final es el inicio por la ganancia esperada del programa, redondeado a lo que
    /// existe. Nil si el programa no trae proyección o no sube.
    public static func path(start: Double, current: Double, program: Program, equipment: LoadEquipment = .free) -> LiftPath? {
        guard let gain = program.projection?.expectedGain, gain > 0, start > 0 else { return nil }
        let end = equipment.rounded(start * (1 + gain))
        guard end > start else { return nil }
        let fraction = min(1, max(0, (current - start) / (end - start)))
        return LiftPath(start: start, end: end, current: current, fraction: fraction)
    }

    /// La carga relativa de cada semana (0 a 1) para las barritas del carrusel: la escalera entre su máximo.
    public static func weeklyLoad(program: Program) -> [Double] {
        let start = program.projection?.referenceStart ?? 100
        let stairs = stairs(program: program, start: start)
        guard let top = stairs.max(), let bottom = stairs.min(), top > 0 else { return stairs.map { _ in 0 } }
        // De 0.3 a 1: así se ve la forma (subidas y descargas) aunque el cambio total sea de 10 %.
        guard top > bottom else { return stairs.map { _ in 1 } }
        return stairs.map { 0.3 + 0.7 * ($0 - bottom) / (top - bottom) }
    }
}
