import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitInsights

/// Guarda la sesión en SwiftData mientras ocurre: cada serie como `WorkoutSet` (para el historial y los récords)
/// y la sesión completa como JSON en el `Workout` (para retomarla tal cual).
@MainActor
final class SessionStore {
    let workout: Workout
    let context: ModelContext
    private var exercises: [String: Exercise] = [:]
    /// Nota "solo de hoy" por lugar: va en cada serie de ese ejercicio, también en las que se hagan después.
    private(set) var todayNotes: [String: String] = [:]

    /// Crea el entrenamiento nuevo.
    init(context: ModelContext, routineName: String, routineKey: String, type: TrainingType, startedAt: Date) {
        self.context = context
        let workout = Workout(startedAt: startedAt, routineName: routineName, routineKey: routineKey, type: type)
        context.insert(workout)
        self.workout = workout
    }

    /// Retoma un entrenamiento guardado.
    init(context: ModelContext, resuming workout: Workout) {
        self.context = context
        self.workout = workout
        // La de un ejercicio sin series vive en la foto de la sesión; la de sus series manda si hay.
        for (slot, note) in workout.session?.exerciseNotes ?? [:] where !note.isEmpty { todayNotes[slot] = note }
        for set in workout.sets ?? [] { if let note = set.note, !note.isEmpty { todayNotes[set.slot] = note } }
        if workout.endedAt == nil, let url = stopwatchURL, let data = try? Data(contentsOf: url),
           let draft = try? JSONDecoder().decode(StoppedStopwatch.self, from: data), draft.workout == workout.persistentModelID {
            stopped = draft
        }
    }

    /// Borrador local de la placa. El objetivo de la rutina y la foto de la sesión conservan su formato.
    private struct StoppedStopwatch: Codable {
        let workout: PersistentIdentifier
        let ref: SetRef
        let exerciseID: String
        let seconds: Int
    }

    private var stopped: StoppedStopwatch?
    private var stopwatchURL: URL? {
        guard let config = context.container.configurations.first, let id = workout.persistentModelID.storeIdentifier else { return nil }
        let directory = config.isStoredInMemoryOnly ? URL.temporaryDirectory : config.url.deletingLastPathComponent()
        return directory.appending(path: "stopwatch-\(id)-\(workout.startedAt.timeIntervalSinceReferenceDate.bitPattern).json")
    }

    func stoppedSeconds(for ref: SetRef, in session: WorkoutSession) -> Int? {
        guard let stopped, stopped.ref == ref, stopped.exerciseID == session.exercise(ref.slot)?.exerciseID,
              session.endedAt == nil, session.stopwatch?.ref != ref, session.spec(ref)?.kind.isTimed == true,
              session.status(of: ref) == .current || session.status(of: ref) == .pending else { return nil }
        return stopped.seconds
    }

    private func clearStopwatch() {
        guard stopped != nil else { return }
        stopped = nil
        if let url = stopwatchURL { try? FileManager.default.removeItem(at: url) }
    }

    func exercise(_ key: String) -> Exercise? {
        if let cached = exercises[key] { return cached }
        let found = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
        exercises[key] = found
        return found
    }

    /// Guarda la foto de la sesión.
    func save(_ session: WorkoutSession, stoppedSeconds: Int? = nil) {
        // Si la foto no se puede codificar, se queda la última buena (antes quedaba nil y la sesión no se podía retomar).
        do {
            workout.sessionData = try JSONEncoder().encode(session)
            if let stoppedSeconds, let ref = session.current, let exercise = session.exercise(ref.slot), let url = stopwatchURL {
                let draft = StoppedStopwatch(workout: workout.persistentModelID, ref: ref, exerciseID: exercise.exerciseID, seconds: stoppedSeconds)
                try JSONEncoder().encode(draft).write(to: url, options: .atomic)
                stopped = draft
            } else if let stopped, self.stoppedSeconds(for: stopped.ref, in: session) == nil {
                clearStopwatch()
            }
        } catch {
            SaveProblems.current.report(error, target: nil, origin: "SessionStore.save: codificar la sesión")
        }
        workout.endedEarly = session.endedEarly
        context.saveOrReport()
    }

    func record(_ log: SetLog, target: SetSpec?, session: WorkoutSession) {
        let order = (workout.sets ?? []).map(\.order).max().map { $0 + 1 } ?? 0
        let set = WorkoutSet(order: order, exercise: exercise(log.exerciseID), log: log, target: target)
        set.note = todayNotes[log.ref.slot]
        context.insert(set)
        set.workout = workout
        save(session)
    }

    /// Quita la serie deshecha.
    func remove(_ ref: SetRef, session: WorkoutSession) {
        for set in workout.sets ?? [] where set.slot == ref.slot && set.setIndex == ref.index {
            context.delete(set)
        }
        save(session)
    }

    /// Actualiza el esfuerzo (RPE) de una serie ya guardada.
    func updateRPE(_ ref: SetRef, rpe: Double?, session: WorkoutSession) {
        for set in workout.sets ?? [] where set.slot == ref.slot && set.setIndex == ref.index { set.rpe = rpe }
        save(session)
    }

    /// Devuelve los cambios del Training Max si esta sesión cerró un ciclo del 5/3/1 (el Fin los muestra en Récords).
    @discardableResult
    func finish(_ session: WorkoutSession, health: WorkoutHealth) -> [TrainingMaxUpdate] {
        workout.endedAt = session.endedAt
        workout.endedEarly = session.endedEarly
        workout.activeKilocalories = health.activeKilocalories
        workout.averageHeartRate = health.averageHeartRate
        workout.peakHeartRate = health.peakHeartRate
        workout.estimatedEffortScore = health.estimatedEffortScore
        save(session)
        // 5/3/1: si esta sesión cerró el ciclo, el Training Max sube (o se queda) con su AMRAP.
        guard workout.programTag != nil, let endedAt = session.endedAt else { return [] }
        return ProgramStore.closeCycles(context: context, now: endedAt)
    }

    /// «Seguir entrenando» en el Fin. El entrenamiento vuelve a estar abierto (se retoma si iOS cierra la app) y suelta lo
    /// del Fin: las cifras de Salud, el esfuerzo y el entrenamiento de Salud ligado (se guarda otro al terminar).
    func reopen(_ session: WorkoutSession) {
        workout.endedAt = nil
        workout.activeKilocalories = nil
        workout.averageHeartRate = nil
        workout.peakHeartRate = nil
        workout.estimatedEffortScore = nil
        workout.effort = nil
        workout.healthWorkoutID = nil
        save(session)
    }

    /// La sesión ya no existe (se borró, o se restauró un respaldo) y algo que venía en camino quiere escribirle.
    var isGone: Bool { workout.isDeleted || workout.modelContext == nil }

    /// Lo que leyó Salud después de terminar (llega unos instantes después del Fin).
    func updateHealth(_ health: WorkoutHealth?) {
        guard !isGone else { return }
        workout.activeKilocalories = health?.activeKilocalories
        workout.averageHeartRate = health?.averageHeartRate
        workout.peakHeartRate = health?.peakHeartRate
        workout.estimatedEffortScore = health?.estimatedEffortScore
        context.saveOrReport()
    }

    /// El entrenamiento de Salud de esta sesión: el que guardó Cénit o el del reloj al que se asoció.
    func setHealthWorkout(_ outcome: HealthSaveOutcome) {
        guard !isGone else { return }
        switch outcome {
        case .saved(let id), .associated(let id): workout.healthWorkoutID = id.uuidString
        case .notSaved: return
        }
        context.saveOrReport()
    }

    /// El peso del perfil (Tú), por si Salud no tiene: para estimar las calorías.
    var profileBodyMass: Double? { (try? context.fetch(FetchDescriptor<UserProfile>()).first)?.bodyMassKilograms }

    /// Una sesión libre guardada como rutina: el entrenamiento pasa a ser de esa rutina (su "vez pasada").
    func linkRoutine(_ routine: Routine) {
        workout.routineKey = routine.key
        workout.routineName = routine.name
        workout.typeRaw = routine.trainingType.rawValue
        context.saveOrReport()
    }

    /// Crea un ejercicio propio desde Agregar ejercicio y devuelve su clave.
    func createExercise(_ draft: ExerciseDraft, now: Date) -> String {
        draft.create(in: context, now: now).key
    }

    /// La nota de la sesión ("Me dolió el hombro"); vacía no se guarda.
    var note: String? { workout.notes }

    func saveNote(_ text: String) {
        let note = WorkoutNote.clean(text)
        guard workout.notes != note else { return }
        workout.notes = note
        context.saveOrReport()
    }

    func saveEffort(_ effort: EffortLevel?) {
        workout.effort = effort
        context.saveOrReport()
    }

    /// Descarta: no se guarda nada.
    func discard() {
        clearStopwatch()
        context.delete(workout)
        context.saveOrReport()
    }

    /// Guarda el modo de descanso de un ejercicio (alcance "Este ejercicio").
    func saveRest(_ setting: RestSetting?, exerciseKey: String) {
        exercise(exerciseKey)?.restSetting = setting
        context.saveOrReport()
    }

    // MARK: Preferencias

    var preferences: Preferences { Preferences.current(in: context) }

    /// El descanso de todos los ejercicios (alcance «Todos»): el general cambia y ninguno conserva el suyo.
    func saveRestForAll(_ setting: RestSetting) {
        preferences.restSetting = setting
        let own = (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.restSettingData != nil }))) ?? []
        for exercise in own { exercise.restSetting = nil }
        context.saveOrReport()
    }

    func savePreferences(suggestedWarmup: Bool? = nil, benchMode: Bool? = nil) {
        let prefs = preferences
        if let suggestedWarmup { prefs.suggestedWarmup = suggestedWarmup }
        if let benchMode { prefs.benchMode = benchMode }
        context.saveOrReport()
    }

    // MARK: Series hechas

    /// Corrige una serie ya guardada (editar una serie hecha).
    func updateSet(_ log: SetLog, session: WorkoutSession) {
        for set in workout.sets ?? [] where set.slot == log.ref.slot && set.setIndex == log.ref.index {
            set.weight = log.performance.weight
            set.reps = log.performance.reps
            set.rpe = log.rpe
            set.repSourceRaw = log.source.rawValue
            // Los segundos, el lado y los tramos también se corrigen (T1-B, T3-B y T4-B).
            set.seconds = log.seconds
            set.sideRaw = log.side.rawValue
            // El tipo también (calentamiento, al fallo, por lado…).
            set.kindRaw = log.kind.rawValue
            set.dropSegmentsData = log.dropSegments.isEmpty ? nil : try? JSONEncoder().encode(log.dropSegments)
        }
        save(session)
    }

    /// Quita todas las series guardadas de un lugar (quitar el ejercicio de la sesión).
    func removeAll(slot: String, session: WorkoutSession) {
        for set in workout.sets ?? [] where set.slot == slot { context.delete(set) }
        save(session)
    }

    // MARK: Notas

    /// El lugar pasa a otro ejercicio. Las notas de series ya guardadas no se tocan.
    func forgetTodayNote(slot: String) {
        todayNotes[slot] = nil
    }

    /// La nota "solo de hoy" de un ejercicio: se guarda en sus series de hoy.
    func setTodayNote(_ note: String?, slot: String) {
        let clean = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        todayNotes[slot] = clean?.isEmpty == false ? clean : nil
        for set in workout.sets ?? [] where set.slot == slot { set.note = todayNotes[slot] }
        context.saveOrReport()
    }

    /// La nota fijada del ejercicio en la rutina ("banco en la muesca 3"), en el idioma de la app. Si el ejercicio no está
    /// en la rutina (sesión libre o agregado hoy, `inRoutine` en false o sin su lugar), va a la nota del ejercicio de la
    /// biblioteca: antes se perdía.
    func savePinnedNote(_ note: String?, exerciseKey: String, inRoutine: Bool = true) {
        let clean = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = clean?.isEmpty == false ? clean : nil
        guard inRoutine, let item = routineItem(exerciseKey: exerciseKey) else {
            guard let exercise = exercise(exerciseKey) else { return }
            exercise.note = value
            context.saveOrReport()
            return
        }
        if AppLanguage.isEnglish { item.pinnedNoteEN = value } else { item.pinnedNote = value }
        context.saveOrReport()
    }

    // MARK: Rutina

    var routine: Routine? {
        let key = workout.routineKey
        return try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
    }

    func routineItem(exerciseKey: String) -> RoutineExercise? {
        routine?.uniqueItem(for: exerciseKey)
    }

    /// Reemplazo "Siempre en la rutina": el ejercicio cambia en la rutina, con el peso propuesto en sus series de trabajo.
    func replaceInRoutine(_ fromKey: String, with new: Exercise, weight: Double, defaultSpec: SetSpec) {
        guard let item = routineItem(exerciseKey: fromKey) else { return }
        item.exercise = new
        item.pinnedNote = nil
        item.pinnedNoteEN = nil
        item.progressionData = nil
        // La duración y la carga son las del sustituto, también entre dos ejercicios por tiempo.
        let sets = item.sortedSets
        if defaultSpec.kind.isTimed, sets.contains(where: { $0.kind.isWorking }) {
            for set in sets where set.kind == .warmup { context.delete(set) }
        }
        for set in sets where set.kind.isWorking {
            if set.kind.isTimed || defaultSpec.kind.isTimed {
                set.kindRaw = defaultSpec.kind.rawValue
                set.sideRaw = defaultSpec.side.rawValue
                set.weight = defaultSpec.weight
                set.reps = defaultSpec.reps ?? 0
                set.seconds = defaultSpec.seconds
                set.targetRPE = defaultSpec.targetRPE
                set.dropWeightsData = nil
            } else {
                set.weight = weight
            }
        }
        context.saveOrReport()
    }

    // MARK: Biblioteca

    /// La biblioteca con lo que dice el historial de cada ejercicio (para reemplazar y agregar).
    func catalog(history: TrainingHistory) -> [CatalogEntry] {
        Self.catalog(in: context, history: history)
    }

    /// La biblioteca de un almacén (también para Editar rutina, sin sesión).
    static func catalog(in context: ModelContext, history: TrainingHistory) -> [CatalogEntry] {
        // Lo oculto de la biblioteca no se propone (su historial se queda).
        let all = ((try? context.fetch(FetchDescriptor<Exercise>(sortBy: [SortDescriptor(\.key)]))) ?? []).filter { !$0.isHidden }
        return all.map { ex in
            let outcomes = history.outcomes(of: ex.key)
            let seconds = ex.measure.isTimed ? ex.defaultSpec(last: nil, seconds: history.lastSeconds(of: ex.key)).seconds : nil
            return CatalogEntry(key: ex.key, name: ex.localizedName, equipment: ex.localizedEquipment, muscle: ex.muscle,
                                loadKind: ex.loadKind, isBodyweight: ex.isBodyweight, lastSets: outcomes.last?.sets ?? [],
                                sessions: outcomes.count, nameES: ex.name, nameEN: ex.nameEN, timedSeconds: seconds)
        }
    }

    func history() -> TrainingHistory { TrainingHistory(context: context, before: workout.startedAt) }

    /// La vez pasada de esta rutina (para la frase del Fin): duración, series de trabajo y kilos levantados.
    func previousWorkout() -> PreviousWorkout? {
        let key = workout.routineKey, start = workout.startedAt
        var descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.routineKey == key && $0.endedAt != nil && $0.startedAt < start },
                                                  sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        descriptor.fetchLimit = 1
        guard !key.isEmpty, let previous = try? context.fetch(descriptor).first else { return nil }
        return PastSession.previous(previous)
    }
}
