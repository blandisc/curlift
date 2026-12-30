import Foundation
import SwiftData
import CenitCore
import CenitDesign

// El programa en SwiftData. Es opcional: sin programa activo la app funciona igual que antes.
//
// - `EnrolledProgram`: una corrida de un programa (el activo tiene `endedAt == nil`). Guarda el `Program` completo en
//   JSON (así funcionan igual los del catálogo y los importados), la fecha de inicio, la pausa, el Training Max por
//   ejercicio y las descargas aceptadas.
// - `EnrolledProgramWeek`: cada semana con su tipo (normal, descarga o prueba). Una descarga detectada y aceptada cambia
//   aquí el tipo de la semana.
// - `EnrolledProgramDay`: cada día con su rutina enlazada (`routineKey`) y su día preferido de la semana.
// - `Workout.programTagData`: una sesión empezada desde el programa guarda su corrida, semana y día (`ProgramSessionTag`).
//
// Toda propiedad tiene valor por defecto y toda relación es opcional (listo para CloudKit).

@Model
final class EnrolledProgram {
    /// Identificador de esta corrida.
    var runID: String = ""
    var programID: String = ""
    /// El `Program` de CenitCore en JSON.
    var programData: Data?
    var startedAt: Date = Date.now
    var pausedAt: Date?
    var endedAt: Date?
    /// `[String: Double]` en JSON: Training Max por ejercicio.
    var trainingMaxesData: Data?
    /// `[String]` en JSON: los ciclos ya cerrados por ejercicio ("squat#1"), para no subir el Training Max dos veces.
    var closedCyclesData: Data?
    /// `[TrainingMaxUpdate]` en JSON: cada cambio del Training Max al cerrar un ciclo, con su porqué (`reason`).
    var trainingMaxLogData: Data?

    @Relationship(deleteRule: .cascade, inverse: \EnrolledProgramWeek.program) var weeks: [EnrolledProgramWeek]? = []
    @Relationship(deleteRule: .cascade, inverse: \EnrolledProgramDay.program) var days: [EnrolledProgramDay]? = []

    /// Vacío, para restaurar un respaldo campo por campo (`BackupRestore`).
    init() {}

    init(runID: String, program: Program, startedAt: Date) {
        self.runID = runID
        self.programID = program.id
        self.programData = try? JSONEncoder().encode(program)
        self.startedAt = startedAt
    }

    var isActive: Bool { endedAt == nil }

    var trainingMaxes: [String: Double] {
        get { trainingMaxesData.flatMap { try? JSONDecoder().decode([String: Double].self, from: $0) } ?? [:] }
        set { trainingMaxesData = try? JSONEncoder().encode(newValue) }
    }

    var closedCycles: Set<String> {
        get { closedCyclesData.flatMap { try? JSONDecoder().decode([String].self, from: $0) }.map(Set.init) ?? [] }
        set { closedCyclesData = try? JSONEncoder().encode(newValue.sorted()) }
    }

    /// Los cambios del Training Max, del más viejo al más nuevo.
    var trainingMaxLog: [TrainingMaxUpdate] {
        get { trainingMaxLogData.flatMap { try? JSONDecoder().decode([TrainingMaxUpdate].self, from: $0) } ?? [] }
        set { trainingMaxLogData = try? JSONEncoder().encode(newValue) }
    }

    var sortedDays: [EnrolledProgramDay] { (days ?? []).sorted { $0.order < $1.order } }
    var sortedWeeks: [EnrolledProgramWeek] { (weeks ?? []).sorted { $0.index < $1.index } }

    /// El programa guardado con lo que se cambió aquí encima: rutinas enlazadas, días preferidos y semanas.
    var program: Program? {
        guard var program = programData.flatMap({ try? JSONDecoder().decode(Program.self, from: $0) }) else { return nil }
        for day in sortedDays {
            guard let index = program.days.firstIndex(where: { $0.id == day.dayID }) else { continue }
            program.days[index].routineKey = day.routineKey.isEmpty ? nil : day.routineKey
            program.days[index].preferredWeekday = day.preferredWeekday
            // Los días que se alternan llevan la rutina de su lugar en la primera semana.
            if let turns = program.rotation, !turns.isEmpty {
                program.rotation?[index % turns.count].routineKey = program.days[index].routineKey
            }
        }
        let weeks = sortedWeeks
        if !weeks.isEmpty {
            program.deloadWeeks = weeks.filter { $0.kind == .deload }.map(\.index)
            program.testWeeks = weeks.filter { $0.kind == .test }.map(\.index)
        }
        return program
    }

    var enrollment: ProgramEnrollment {
        ProgramEnrollment(id: runID, programID: programID, startedAt: startedAt, pausedAt: pausedAt, endedAt: endedAt,
                          trainingMaxes: trainingMaxes,
                          acceptedDeloads: sortedWeeks.filter { $0.acceptedDeload }.map(\.index))
    }
}

@Model
final class EnrolledProgramWeek {
    var index: Int = 1
    var kindRaw: String = ProgramWeekKind.normal.rawValue
    /// La descarga la propuso la app (detectada) y la persona la aceptó.
    var acceptedDeload: Bool = false
    var program: EnrolledProgram?

    init(index: Int, kind: ProgramWeekKind) {
        self.index = index
        self.kindRaw = kind.rawValue
    }

    var kind: ProgramWeekKind {
        get { ProgramWeekKind(rawValue: kindRaw) ?? .normal }
        set { kindRaw = newValue.rawValue }
    }
}

@Model
final class EnrolledProgramDay {
    var dayID: String = ""
    var order: Int = 0
    /// 1 = lunes … 7 = domingo.
    var preferredWeekday: Int?
    /// La rutina que hace este día.
    var routineKey: String = ""
    var program: EnrolledProgram?

    init(dayID: String, order: Int, preferredWeekday: Int?, routineKey: String) {
        self.dayID = dayID
        self.order = order
        self.preferredWeekday = preferredWeekday
        self.routineKey = routineKey
    }
}

enum ProgramSchema {
    static let models: [any PersistentModel.Type] = [EnrolledProgram.self, EnrolledProgramWeek.self, EnrolledProgramDay.self]
}

/// La semana y el día del programa de una sesión, fijados al empezarla.
struct ProgramSessionTag: Codable, Hashable, Sendable {
    var runID: String
    var week: Int
    var dayID: String
}

extension Workout {
    var programTag: ProgramSessionTag? {
        get { programTagData.flatMap { try? JSONDecoder().decode(ProgramSessionTag.self, from: $0) } }
        set { programTagData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    /// Series de trabajo hechas y planeadas (las planeadas salen de la sesión guardada; sin ella, las hechas).
    var workingCounts: (done: Int, planned: Int) {
        let done = (sets ?? []).filter { $0.kind.isWorking }.count
        guard let session else { return (done, done) }
        let planned = session.exercises.reduce(0) { $0 + $1.sets.filter { $0.kind.isWorking }.count }
        return (done, max(planned, done))
    }
}

// MARK: - El programa activo

/// Lo que la app hace con el programa: empezarlo (enlazando o creando sus rutinas), pausarlo, terminarlo, su avance
/// y lo que toca en una sesión.
@MainActor
enum ProgramStore {
    /// El programa activo (el más reciente sin terminar), si hay.
    static func active(in context: ModelContext) -> EnrolledProgram? {
        try? checkedActive(in: context)
    }

    /// Antes de sustituir un programa, un error de lectura no equivale a que no haya ninguno.
    static func checkedActive(in context: ModelContext) throws -> EnrolledProgram? {
        let descriptor = FetchDescriptor<EnrolledProgram>(predicate: #Predicate { $0.endedAt == nil },
                                                          sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        return try context.fetch(descriptor).first
    }

    /// Las sesiones hechas desde esta corrida.
    static func records(for enrolled: EnrolledProgram, workouts: [Workout]) -> [ProgramSessionRecord] {
        workouts.compactMap { workout in
            guard workout.endedAt != nil, let tag = workout.programTag, tag.runID == enrolled.runID else { return nil }
            let counts = workout.workingCounts
            return ProgramSessionRecord(date: workout.startedAt, week: tag.week, dayID: tag.dayID,
                                        workingDone: counts.done, workingPlanned: counts.planned)
        }
    }

    static func status(of enrolled: EnrolledProgram, program: Program, workouts: [Workout], now: Date) -> ProgramStatus {
        ProgramSchedule.status(program: program, enrollment: enrolled.enrollment, records: records(for: enrolled, workouts: workouts),
                               today: now, calendar: WeekPlan.calendar)
    }

    // MARK: Empezar y terminar

    /// Empieza un programa: termina el que haya, enlaza las rutinas que ya existen (o las crea), aplica la regla de cada
    /// ejercicio a sus rutinas y calcula el Training Max de los ejercicios por porcentaje (90 % del e1RM).
    @discardableResult
    /// - Parameter saves: false si quien llama lo guarda después.
    static func start(_ program: Program, context: ModelContext, now: Date, saves: Bool = true) -> EnrolledProgram {
        if let current = active(in: context) {
            current.endedAt = now
            if current.programID != program.id { clearDays(of: current, context: context) }
        }
        let history = TrainingHistory(context: context, before: now)
        let enrolled = EnrolledProgram(runID: UUID().uuidString, program: program, startedAt: now)
        context.insert(enrolled)
        var maxes: [String: Double] = [:]
        var days: [EnrolledProgramDay] = []
        for (order, day) in program.days.enumerated() {
            // Los días que se alternan comparten rutina: el lunes y el viernes son la misma A, no dos copias.
            let turn = program.rotation.flatMap { $0.isEmpty ? nil : $0[order % $0.count] } ?? day
            let routine = linkOrCreateRoutine(for: turn, program: program, context: context, history: history)
            // Solo las rutinas del programa llevan su explicación, no una tuya que enlazaste.
            if routine.key == ownKey(turn, of: program) { RoutineNotes.explain(routine.key, program: program, day: turn, in: context, now: now) }
            if let weekday = day.preferredWeekday, routine.weekdays.isEmpty { routine.weekdays = [weekday] }
            days.append(EnrolledProgramDay(dayID: day.id, order: order,
                                           preferredWeekday: day.preferredWeekday ?? routine.weekdays.sorted().first,
                                           routineKey: routine.key))
            for exercise in day.exercises {
                guard case .percentOfTrainingMax = exercise.rule, maxes[exercise.exerciseKey] == nil else { continue }
                let sets = history.outcomes(of: exercise.exerciseKey).last?.sets ?? []
                if let band = OneRepMax.estimate(sets: sets.map { EffortSet($0) }) {
                    maxes[exercise.exerciseKey] = LoadKind.barbell.equipment.rounded(band.trainingMax)
                } else if let start = exercise.startWeight {
                    maxes[exercise.exerciseKey] = start
                }
            }
        }
        days.forEach(context.insert)
        enrolled.days = days
        let weeks = (1...max(1, program.weeksCount)).map { EnrolledProgramWeek(index: $0, kind: program.kind(ofWeek: $0)) }
        weeks.forEach(context.insert)
        enrolled.weeks = weeks
        enrolled.trainingMaxes = maxes
        if saves { context.saveOrReport() }
        return enrolled
    }

    /// Al cambiar de programa, las rutinas que Curlift creó para el que dejas pierden su día: si no, sus días que el nuevo deja libres
    /// seguirían saliendo en tu semana. Las tuyas que enlazaste conservan los suyos.
    private static func clearDays(of enrolled: EnrolledProgram, context: ModelContext) {
        let keys = Set(enrolled.sortedDays.map(\.routineKey).filter { $0.hasPrefix("\(enrolled.programID)-") })
        for routine in (try? context.fetch(FetchDescriptor<Routine>())) ?? [] where keys.contains(routine.key) { routine.weekdays = [] }
    }

    /// "Dejar el programa": se termina; las rutinas y el historial se quedan.
    static func end(_ enrolled: EnrolledProgram, context: ModelContext, now: Date) {
        enrolled.endedAt = now
        enrolled.pausedAt = nil
        context.saveOrReport()
    }

    static func setPaused(_ paused: Bool, _ enrolled: EnrolledProgram, context: ModelContext, now: Date) {
        enrolled.pausedAt = paused ? now : nil
        context.saveOrReport()
    }

    /// Acepta la descarga propuesta: la semana actual pasa a ser de descarga.
    static func acceptDeload(week: Int, _ enrolled: EnrolledProgram, context: ModelContext) {
        guard let target = enrolled.sortedWeeks.first(where: { $0.index == week }) else { return }
        target.kind = .deload
        target.acceptedDeload = true
        context.saveOrReport()
    }

    /// Recupera la plantilla en la inscripción actual. La rotación puede mostrar hoy un turno de otro lugar.
    @discardableResult
    static func restoreRoutine(dayID: String, _ enrolled: EnrolledProgram, context: ModelContext, now: Date) -> Bool {
        guard enrolled.isActive, let program = enrolled.program,
              let index = program.days.firstIndex(where: { $0.id == dayID }),
              let workouts = try? context.fetch(FetchDescriptor<Workout>()),
              let routines = try? context.fetch(FetchDescriptor<Routine>()),
              !context.hasChanges || context.saveOrReport() else { return false }
        let week = status(of: enrolled, program: program, workouts: workouts, now: now).currentWeek
        let turn: ProgramDay
        let slots: [EnrolledProgramDay]
        if let rotation = program.rotation, !rotation.isEmpty {
            let position = ((week - 1) * program.days.count + index) % rotation.count
            turn = rotation[position]
            slots = enrolled.sortedDays.filter { $0.order % rotation.count == position }
        } else {
            turn = program.days[index]
            slots = enrolled.sortedDays.filter { $0.dayID == dayID }
        }
        guard !slots.isEmpty, !routines.contains(where: { $0.key == turn.routineKey }) else { return false }
        let history = TrainingHistory(workouts: workouts.filter { $0.endedAt != nil && $0.startedAt < now })
        let routine = linkOrCreateRoutine(for: turn, program: program, context: context, history: history)
        guard !routine.sortedItems.isEmpty, routine.sortedItems.count == turn.exercises.count else {
            context.rollback()
            return false
        }
        if !routines.contains(where: { $0.key == routine.key }) {
            RoutineNotes.explain(routine.key, program: program, day: turn, in: context, now: now)
        }
        let occupied = Set(routines.flatMap(\.weekdays))
        for slot in slots {
            slot.routineKey = routine.key
            if let weekday = slot.preferredWeekday, !occupied.contains(weekday) { routine.weekdays.insert(weekday) }
        }
        return SaveProblems.current.saveDraft(context, revert: { context.rollback() })
    }

    /// Intercambia los turnos del programa. Devuelve los nombres que pierden el día sin recibir otro.
    @discardableResult
    static func setWeekday(_ weekday: Int, dayID: String, _ enrolled: EnrolledProgram, context: ModelContext) -> [String] {
        let days = enrolled.sortedDays
        guard (1...7).contains(weekday), let day = days.first(where: { $0.dayID == dayID }),
              day.preferredWeekday != weekday else { return [] }
        let routines: [Routine]
        do {
            routines = try context.fetch(FetchDescriptor<Routine>())
        } catch {
            SaveProblems.current.report(error, target: nil, origin: #function)
            return []
        }
        guard routines.contains(where: { $0.key == day.routineKey }) else { return [] }

        let displaced = days.filter { $0.preferredWeekday == weekday }
        let old = day.preferredWeekday
        // No desplazar a un tercero si el calendario se editó fuera del programa.
        let affected = Set(displaced.map(\.routineKey) + [day.routineKey])
        let outsideDays = Set(routines.filter { !affected.contains($0.key) }.flatMap(\.weekdays))
        let replacement = old.flatMap { slot -> Int? in
            guard !outsideDays.contains(slot),
                  !days.contains(where: { $0 !== day && $0.preferredWeekday == slot }) else { return nil }
            return slot
        }
        displaced.first?.preferredWeekday = replacement
        for other in displaced.dropFirst() { other.preferredWeekday = nil }
        day.preferredWeekday = weekday

        // Una misma rutina puede ocupar varios turnos (A/B/A). Conservar también sus días ajenos al programa.
        let swappedKey = replacement == nil ? nil : displaced.first?.routineKey
        var lost: [String] = []
        for routine in routines where affected.contains(routine.key) || routine.weekdays.contains(weekday) {
            var schedule = routine.weekdays
            schedule.remove(weekday)
            if routine.key == day.routineKey, let old { schedule.remove(old) }
            if affected.contains(routine.key) {
                let slots = days.filter { $0.routineKey == routine.key }.compactMap(\.preferredWeekday)
                schedule.formUnion(slots.filter { $0 == weekday || !outsideDays.contains($0) })
            }
            if routine.key != day.routineKey && routine.key != swappedKey {
                lost.append(routine.localizedName)
            }
            routine.weekdays = schedule
        }
        context.saveOrReport()
        return lost
    }

    /// Cambia el peso de arranque de un levantamiento que todavía no has hecho ("Cómo sube" → tocar el peso). Por
    /// porcentaje (5/3/1) es el Training Max; en las demás reglas, el peso de inicio del programa. Las series de trabajo de
    /// las rutinas del programa con ese ejercicio pasan al peso nuevo, para que el detalle y la sesión digan lo mismo.
    static func setStartWeight(_ weight: Double, exerciseKey key: String, _ enrolled: EnrolledProgram, context: ModelContext) {
        guard var program = enrolled.programData.flatMap({ try? JSONDecoder().decode(Program.self, from: $0) }) else { return }
        var isPercent = false
        for d in program.days.indices {
            for e in program.days[d].exercises.indices where program.days[d].exercises[e].exerciseKey == key {
                if case .percentOfTrainingMax = program.days[d].exercises[e].rule { isPercent = true }
                program.days[d].exercises[e].startWeight = weight
            }
        }
        for t in (program.rotation ?? []).indices {
            for e in program.rotation![t].exercises.indices where program.rotation![t].exercises[e].exerciseKey == key {
                program.rotation![t].exercises[e].startWeight = weight
            }
        }
        enrolled.programData = try? JSONEncoder().encode(program)
        if isPercent {
            var maxes = enrolled.trainingMaxes
            maxes[key] = weight
            enrolled.trainingMaxes = maxes
        } else {
            let keys = Set(enrolled.sortedDays.map(\.routineKey))
            let routines = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
            for routine in routines where keys.contains(routine.key) {
                for item in routine.sortedItems where item.exercise?.key == key {
                    for set in item.sortedSets where set.kind.isWorking && !set.kind.isTimed { set.weight = weight }
                }
            }
        }
        context.saveOrReport()
    }

    /// La clave de la rutina que el programa crea para un día.
    private static func ownKey(_ day: ProgramDay, of program: Program) -> String { "\(program.id)-\(day.id)" }

    /// La rutina de un día: la enlazada (`routineKey`), la que ya se creó para este programa o una nueva con sus ejercicios.
    /// En las enlazadas, la regla de cada ejercicio del programa reemplaza la de la rutina.
    private static func linkOrCreateRoutine(for day: ProgramDay, program: Program, context: ModelContext,
                                            history: TrainingHistory) -> Routine {
        let ownKey = Self.ownKey(day, of: program)
        let candidates = [day.routineKey, ownKey].compactMap { $0 }
        for key in candidates {
            if let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first {
                // La del propio programa ya trae sus reglas: al regresar a él, sigue como la dejaste.
                for item in routine.sortedItems where key != ownKey {
                    guard let exercise = day.exercises.first(where: { $0.exerciseKey == item.exercise?.key }) else { continue }
                    if exercise.seconds == nil { item.progressionData = try? JSONEncoder().encode(exercise.rule) }
                    if let max = exercise.maxReps { item.minReps = exercise.reps; item.maxReps = max }
                }
                return routine
            }
        }
        let type = TrainingType(rawValue: day.trainingType) ?? .full
        let routine = Routine(key: ownKey, name: day.name.es, nameEN: day.name.en, type: type,
                              estimatedMinutes: day.estimatedMinutes ?? 45)
        context.insert(routine)
        var order = 0
        for exercise in day.exercises {
            let key = exercise.exerciseKey
            guard let found = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
            else { continue }
            let item = RoutineExercise(order: order, exercise: found, supersetGroup: exercise.pair,
                                       progression: exercise.seconds == nil ? exercise.rule : nil,
                                       repRange: exercise.maxReps.map { exercise.reps...$0 })
            context.insert(item)
            item.routine = routine
            let past = history.outcomes(of: exercise, routineKey: ownKey, program: program)
            let prescription = ProgramEngine.prescribe(exercise, week: 1, program: program, history: past.own,
                                                       equipment: found.loadKind.equipment, loadIsExtra: found.isBodyweight,
                                                       otherHistory: past.other, lastSeconds: history.lastSeconds(of: key))
            for (n, spec) in prescription.sets.enumerated() {
                let set = RoutineSet(order: n, spec: spec)
                context.insert(set)
                set.item = item
            }
            order += 1
        }
        return routine
    }

    // MARK: Cerrar el ciclo (5/3/1)

    /// Las AMRAP de las sesiones de esta corrida: ejercicio, semana del programa, peso y reps.
    static func amraps(for enrolled: EnrolledProgram, workouts: [Workout]) -> [ProgramAMRAP] {
        workouts.flatMap { workout -> [ProgramAMRAP] in
            guard workout.endedAt != nil, let tag = workout.programTag, tag.runID == enrolled.runID else { return [] }
            return workout.sortedSets.compactMap { set in
                guard set.kind == .amrap, let key = set.exercise?.key else { return nil }
                return ProgramAMRAP(exerciseKey: key, week: tag.week, weight: set.weight, reps: set.reps)
            }
        }
    }

    /// Al terminar una sesión: si se cerró un ciclo, el Training Max de cada ejercicio por porcentaje sube (o se queda)
    /// según su AMRAP (`TrainingMaxCycle`). Cada ciclo se aplica una sola vez y el cambio queda con su porqué.
    @discardableResult
    static func closeCycles(context: ModelContext, now: Date) -> [TrainingMaxUpdate] {
        guard let enrolled = active(in: context), let program = enrolled.program else { return [] }
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        let status = status(of: enrolled, program: program, workouts: workouts, now: now)
        let result = TrainingMaxCycle.apply(program: program, status: status, trainingMaxes: enrolled.trainingMaxes,
                                            applied: enrolled.closedCycles, amraps: amraps(for: enrolled, workouts: workouts),
                                            equipment: LoadKind.barbell.equipment, date: now)
        guard !result.updates.isEmpty else { return [] }
        enrolled.trainingMaxes = result.trainingMaxes
        enrolled.closedCycles = result.applied
        enrolled.trainingMaxLog += result.updates
        context.saveOrReport()
        return result.updates
    }

    // MARK: La sesión

    /// Si la rutina es el día que sigue del programa activo, la sesión se marca con su semana y su día.
    static func tag(_ workout: Workout, routine: Routine, context: ModelContext, now: Date) {
        guard let enrolled = active(in: context), enrolled.pausedAt == nil, let program = enrolled.program else { return }
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        let status = status(of: enrolled, program: program, workouts: workouts, now: now)
        guard !status.isFinished,
              let week = status.weeks.first(where: { $0.index == status.currentWeek }),
              let day = week.pendingDays(in: program).first(where: { $0.routineKey == routine.key }) else { return }
        workout.programTag = ProgramSessionTag(runID: enrolled.runID, week: status.currentWeek, dayID: day.id)
    }

    /// Lo que el programa dice de una rutina para planear la sesión: su día, la semana y los Training Max.
    struct SessionPlan {
        var program: Program
        var day: ProgramDay
        var week: Int
        var trainingMaxes: [String: Double]
        var acceptedDeloads: [Int]
    }

    static func sessionPlan(for routine: Routine, now: Date) -> SessionPlan? {
        guard let context = routine.modelContext, let enrolled = active(in: context), enrolled.pausedAt == nil,
              let stored = enrolled.program,
              stored.days.contains(where: { $0.routineKey == routine.key }) else { return nil }
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        let status = status(of: enrolled, program: stored, workouts: workouts, now: now)
        let program = stored.inWeek(status.currentWeek)
        guard !status.isFinished, let week = status.weeks.first(where: { $0.index == status.currentWeek }),
              let day = week.pendingDays(in: stored).first(where: { $0.routineKey == routine.key })
                  ?? program.days.first(where: { $0.routineKey == routine.key }) else { return nil }
        return SessionPlan(program: program, day: day, week: status.currentWeek, trainingMaxes: enrolled.trainingMaxes,
                           acceptedDeloads: enrolled.enrollment.acceptedDeloads)
    }
}
