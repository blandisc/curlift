import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitImport
import CenitTools

/// Dónde va el programa de un plan con semanas. En la app es `EnrollingProgramSink`, que lo vuelve el programa activo;
/// `PendingProgramSink` queda para las pruebas.
@MainActor
protocol ProgramSink {
    /// Se llama después de guardar las rutinas. `routines` va en el orden de `program.dayIDs`.
    /// Regresa la clave del programa creado, o nil si todavía no se puede guardar.
    func save(_ program: ImportedProgram, routines: [Routine], context: ModelContext) throws -> String?
}

/// Mientras no exista el modelo de Programa: recuerda lo que se pidió (para las pruebas) y no guarda nada.
@MainActor
final class PendingProgramSink: ProgramSink {
    private(set) var received: [(program: ImportedProgram, routineKeys: [String])] = []

    func save(_ program: ImportedProgram, routines: [Routine], context: ModelContext) throws -> String? {
        received.append((program, routines.map(\.key)))
        return nil
    }

    /// Ya existe dónde guardar el programa (al integrar, la implementación real dice que sí).
    var isAvailable: Bool { false }
}

/// Vuelve el plan importado el programa activo: un `ProgramDay` por rutina guardada (en el orden de `dayIDs`), las semanas
/// de descarga del plan y la regla de cada ejercicio, que ya quedó guardada en su `RoutineExercise`.
@MainActor
struct EnrollingProgramSink: ProgramSink {
    var now: Date

    func save(_ program: ImportedProgram, routines: [Routine], context: ModelContext) throws -> String? {
        guard !routines.isEmpty else { return nil }
        let id = "importado-\(UUID().uuidString.prefix(8).lowercased())"
        let days = routines.enumerated().map { index, routine in
            ProgramDay(id: "dia-\(index + 1)", name: ProgramText(routine.name, en: routine.nameEN),
                       trainingType: routine.trainingType.rawValue,
                       preferredWeekday: routine.weekdays.sorted().first, routineKey: routine.key,
                       estimatedMinutes: routine.estimatedMinutes,
                       exercises: routine.sortedItems.compactMap(Self.exercise))
        }
        let enrolled = ProgramStore.start(Program(id: id, name: ProgramText(program.name), source: .imported,
                                                  weeksCount: max(1, program.weeks), days: days,
                                                  deloadWeeks: program.deloadWeeks),
                                          context: context, now: now, saves: false)
        return enrolled.runID
    }

    /// Un ejercicio de la rutina como ejercicio del programa. Sin regla declarada, doble progresión en su rango (o lineal).
    private static func exercise(_ item: RoutineExercise) -> ProgramExercise? {
        guard let key = item.exercise?.key else { return nil }
        let working = item.specs.filter(\.kind.isWorking)
        guard let first = working.first else { return nil }
        let reps = first.kind.isTimed ? 0 : (item.repRange?.lowerBound ?? first.reps ?? 0)
        let rule = item.progression ?? item.repRange.map { .doubleProgression(minReps: $0.lowerBound, maxReps: $0.upperBound,
                                                                               increment: 2.5) } ?? .linear(increment: 2.5)
        return ProgramExercise(exerciseKey: key, sets: working.count, reps: reps,
                               maxReps: item.repRange?.upperBound, startWeight: first.weight == 0 ? nil : first.weight,
                               rule: rule, seconds: first.seconds)
    }
}

/// La confirmación solo vale para la corrida que se mostró.
struct ProgramReplacement: Error, Identifiable {
    let runID: String
    let name: String
    var id: String { runID }
}

/// Qué se guarda desde "Revisa tu plan".
struct ImportSaveOptions: Equatable {
    var routines = true
    /// El historial de la otra app (CSV).
    var history = true
    /// Con semanas: el programa (si hay dónde guardarlo).
    var program = false
    var reviewedNewSessions: Int?
    var replacingRunID: String?
}

/// Lo que se creó.
struct ImportSaveResult {
    var routines: [Routine] = []
    var createdExercises: [Exercise] = []
    var workouts: [Workout] = []
    /// Las sesiones del archivo que ya estaban en Cénit (misma hora de inicio y mismas series): no se repiten.
    var skippedWorkouts = 0
    var programKey: String?
    var agentChange: AgentChange?
}

/// Convierte el plan revisado en rutinas, ejercicios nuevos e historial de SwiftData. Solo se llama desde "Guardar"
/// en la revisión: nada entra sin pasar por ahí.
@MainActor
struct ImportSaver {
    let context: ModelContext
    var programSink: any ProgramSink = PendingProgramSink()
    /// El registro de cambios de agentes. Nil: el de SwiftData (`PersistentAgentChangeLog`) en este almacén.
    var agentLog: (any AgentChangeRecorder)?
    var now: Date = .now
    var fetchHistory: ((ModelContext) throws -> [Workout])?

    func save(_ review: ImportReview, options: ImportSaveOptions) throws -> ImportSaveResult {
        precondition(review.canSave, "Solo se guarda un plan revisado")
        if options.program, review.plan.program != nil, let active = try ProgramStore.checkedActive(in: context),
           active.runID != options.replacingRunID {
            throw ProgramReplacement(runID: active.runID, name: active.program?.recorridoName ?? active.programID)
        }
        // Una sola lectura antes de insertar nada, tanto para la cifra confirmada como para guardar.
        var known = SessionFingerprintIndex()
        if options.history, !review.plan.history.isEmpty {
            known = try ImportDuplicates.index(in: context, fetch: fetchHistory)
            if let expected = options.reviewedNewSessions, known.split(review.plan.history).new != expected {
                throw ImportDuplicates.ValidationError.historyChanged
            }
        }
        var result = ImportSaveResult()
        let library = try context.fetch(FetchDescriptor<Exercise>())
        var byKey = Dictionary(library.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })

        // Ejercicios nuevos: uno por nombre (si dos días traen "Remo Kroc", es el mismo).
        var created: [String: Exercise] = [:]
        func exercise(for item: ImportReview.Item, type: TrainingType) -> Exercise? {
            switch item.resolution {
            case .library(let key): return byKey[key]
            case .create(let name):
                let folded = ExerciseMatcher.normalize(name)
                if let found = created[folded] { return found }
                let load = ImportSaver.load(for: name, sets: item.exercise.sets)
                let new = Exercise(key: "importado-\(UUID().uuidString)", name: name, nameEN: name, muscle: ImportSaver.muscle(for: type),
                                   load: load, isBodyweight: load == .bodyweight)
                new.isCustom = true
                context.insert(new)
                created[folded] = new
                byKey[new.key] = new
                result.createdExercises.append(new)
                return new
            case .pending: return nil
            }
        }

        var routinesByDay: [UUID: Routine] = [:]
        if options.routines {
            for day in review.days {
                let type = TrainingType(rawValue: day.type.rawValue) ?? .full
                var draft = RoutineDraft(type: type)
                draft.name = day.displayName
                for item in day.items {
                    guard let ex = exercise(for: item, type: type) else { continue }
                    let isNew = result.createdExercises.contains { $0 === ex }
                    let rest = item.exercise.restSeconds.map { RestSetting.fixed(seconds: $0) }
                    draft.items.append(RoutineDraft.DraftItem(
                        exerciseKey: ex.key, name: ex.localizedName, muscle: ex.muscle, loadKind: ex.loadKind, isBodyweight: ex.isBodyweight,
                        supersetGroup: item.exercise.supersetGroup, sets: Self.timedIfNeeded(item.exercise.sets, measure: ex.measure).map { RoutineDraft.DraftSet(spec: $0.spec) },
                        note: item.exercise.note ?? "", progression: item.exercise.progressionRule(defaultIncrement: ex.loadKind.step),
                        repRange: item.exercise.repRange.map { $0.min...$0.max },
                        // El descanso es del ejercicio: solo se pone si es nuevo o si no tenía uno.
                        restSetting: isNew || ex.restSetting == nil ? rest ?? ex.restSetting : ex.restSetting))
                }
                draft.normalizeSupersets()
                guard !draft.items.isEmpty else { continue }
                let routine = draft.save(into: nil, context: context, now: now.addingTimeInterval(Double(result.routines.count)), persists: false)
                routinesByDay[day.id] = routine
                result.routines.append(routine)
            }
        } else {
            // Solo historial: igual hacen falta los ejercicios nuevos.
            for day in review.days { for item in day.items { _ = exercise(for: item, type: TrainingType(rawValue: day.type.rawValue) ?? .full) } }
        }

        if options.history {
            let matcher = review.matcher
            // Importar el mismo archivo dos veces (o uno más nuevo que se traslapa) no duplica: lo que ya está se salta.
            for imported in review.plan.history {
                let fingerprint = SessionFingerprint(imported)
                guard !known.contains(fingerprint) else {
                    result.skippedWorkouts += 1
                    continue
                }
                known.insert(fingerprint)
                result.workouts.append(saveWorkout(imported, review: review, matcher: matcher, byKey: &byKey, created: &created,
                                                   createdList: &result.createdExercises))
            }
        }

        if options.program, let program = review.plan.program {
            // Al quitar todos los ejercicios de un día ya no coinciden los índices.
            let ordered = program.dayIDs.compactMap { routinesByDay[$0] }
            result.programKey = try programSink.save(program, routines: ordered, context: context)
        }
        try context.save()

        if var change = review.plan.agentChange(routineKeys: result.routines.map(\.key), programKey: result.programKey, date: now,
                                                modelName: FoundationModelsReader.modelName) {
            change.edits = Self.fullSnapshots(change.edits, routines: result.routines)
            (agentLog ?? PersistentAgentChangeLog(context: context)).record(change)
            result.agentChange = change
        }
        return result
    }

    /// La foto de cada rutina creada, completa (`ToolRoutine`: ejercicios, series, notas, días), en vez del nombre y la
    /// lista que arma `CenitImport`. Así el registro de cambios puede borrarla al deshacer y recrearla igual al rehacer,
    /// con el mismo código de las herramientas de agentes (`AgentToolEdits`).
    static func fullSnapshots(_ edits: [AgentEdit], routines: [Routine]) -> [AgentEdit] {
        let byKey = Dictionary(routines.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        return edits.map { edit in
            guard case .create(let entity, _) = edit, entity.kind == "routine", let routine = byKey[entity.id] else { return edit }
            return .create(entity: entity, snapshot: ToolCodec.jsonValue(routine.toolSnapshot))
        }
    }

    /// Una sesión del historial, con sus series marcadas como importadas.
    private func saveWorkout(_ imported: ImportedWorkout, review: ImportReview, matcher: ExerciseMatcher, byKey: inout [String: Exercise],
                             created: inout [String: Exercise], createdList: inout [Exercise]) -> Workout {
        let type = TrainingType(rawValue: (TypeWords.guess(fromName: imported.name) ?? .full).rawValue) ?? .full
        let workout = Workout(startedAt: imported.startedAt, routineName: imported.name, routineKey: "", type: type)
        workout.endedAt = imported.startedAt.addingTimeInterval(imported.duration ?? 3600)
        workout.notes = imported.note
        context.insert(workout)
        var sets: [WorkoutSet] = []
        var order = 0
        for (slot, item) in imported.exercises.enumerated() {
            // Lo que se decidió en la revisión para ese nombre; si no salió en las rutinas, el empate directo.
            let folded = ExerciseMatcher.normalize(item.name)
            let exercise: Exercise? = {
                if let resolved = review.resolution(forName: item.name) {
                    switch resolved {
                    case .library(let key): return byKey[key]
                    // Con el nombre que se le puso en la revisión, no con el del archivo.
                    case .create(let name): return created[ExerciseMatcher.normalize(name)]
                    case .pending: return nil
                    }
                }
                switch matcher.match(item.name) {
                case .recognized(let key): return byKey[key]
                case .confirm, .new:
                    if let found = created[folded] { return found }
                    let load = ImportSaver.load(for: item.name, sets: item.sets)
                    let new = Exercise(key: "importado-\(UUID().uuidString)", name: item.name, nameEN: item.name,
                                       muscle: ImportSaver.muscle(for: type), load: load, isBodyweight: load == .bodyweight)
                    new.isCustom = true
                    context.insert(new)
                    created[folded] = new
                    byKey[new.key] = new
                    createdList.append(new)
                    return new
                }
            }()
            let slotID = "\(exercise?.key ?? folded)#\(slot)"
            for (index, set) in item.sets.enumerated() {
                let completed = imported.startedAt.addingTimeInterval(Double(order) * 150)
                let log = SetLog(ref: SetRef(slot: slotID, index: index), exerciseID: exercise?.key ?? folded, kind: set.kind, side: set.side,
                                 performance: SetPerformance(weight: set.weight ?? 0, reps: set.reps ?? 0), seconds: set.seconds,
                                 rpe: set.rpe, source: .imported,
                                 dropSegments: set.dropWeights.map { SetPerformance(weight: $0, reps: set.reps ?? 0) }, completedAt: completed)
                let saved = WorkoutSet(order: order, exercise: exercise, log: log, target: nil)
                saved.note = index == 0 ? item.note : nil
                context.insert(saved)
                sets.append(saved)
                order += 1
            }
        }
        workout.sets = sets
        return workout
    }

    // MARK: Ejercicios nuevos

    /// El músculo de un ejercicio nuevo sale del tipo del día (se corrige después en la ficha).
    static func muscle(for type: TrainingType) -> MuscleGroup {
        switch type {
        case .empuje: .chest
        case .tiron: .back
        case .pierna: .legs
        case .full, .rapido: .core
        }
    }

    /// La carga se adivina por el nombre ("con mancuernas", "(Cable)"). Con peso en negativo (ayuda de la máquina) es con tu peso.
    static func load(for name: String, sets: [ImportedSet] = []) -> LoadKind {
        if sets.contains(where: { ($0.weight ?? 0) < 0 }) { return .bodyweight }
        let words = Set(ExerciseMatcher.normalize(name).split(separator: " ").map(String.init))
        if words.contains("dumbbell") { return .dumbbells }
        if words.contains("cable") { return .cable }
        if words.contains("machine") || words.contains("smith") { return .machine }
        if words.contains("barbell") { return .barbell }
        let bodyweight = ["dominada", "pullup", "chinup", "fondo", "dip", "pushup", "flexion", "lagartija", "plancha", "plank", "bodyweight"]
        if !words.isDisjoint(with: bodyweight) { return .bodyweight }
        return .barbell
    }
}

/// Las sesiones guardadas como huellas (`SessionFingerprint`), para saber qué de un archivo ya está en Cénit. Cuentan
/// todas las terminadas, también las que se registraron en Cénit (exportar y volver a importar no las duplica).
@MainActor
enum ImportDuplicates {
    static func fingerprint(_ workout: Workout) -> SessionFingerprint {
        SessionFingerprint(startedAt: workout.startedAt, marks: (workout.sets ?? []).map {
            SessionFingerprint.Mark(weight: $0.weight, reps: $0.reps, seconds: $0.seconds ?? 0)
        })
    }

    enum ValidationError: Error { case historyChanged, unavailable }

    static func index(in context: ModelContext, fetch: ((ModelContext) throws -> [Workout])? = nil) throws -> SessionFingerprintIndex {
        let workouts: [Workout]
        do {
            if let fetch { workouts = try fetch(context) }
            else { workouts = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil })) }
        } catch {
            throw ValidationError.unavailable
        }
        return SessionFingerprintIndex(workouts.map(fingerprint))
    }

    /// Cuántas sesiones del archivo son nuevas y cuántas ya estaban.
    static func split(_ history: [ImportedWorkout], in context: ModelContext) throws -> (new: Int, existing: Int) {
        guard !history.isEmpty else { return (0, 0) }
        return try index(in: context).split(history)
    }
}

extension ImportSaver {
    /// Un ejercicio que se mide en tiempo (plancha, cardio, estiramientos) con "reps": 60: la IA quiso decir 60 segundos.
    /// Antes se guardaban 60 repeticiones de plancha (pruebas de importación).
    static func timedIfNeeded(_ sets: [ImportedSet], measure: ExerciseMeasure) -> [ImportedSet] {
        guard measure.isTimed else { return sets }
        return sets.map { set in
            guard !set.kind.isTimed, set.kind != .warmup, let reps = set.reps, reps > 0 else { return set }
            var timed = set
            timed.kind = .timed
            timed.seconds = reps
            timed.reps = nil
            return timed
        }
    }
}
