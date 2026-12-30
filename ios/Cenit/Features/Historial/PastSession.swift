import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitInsights
import CenitMotion

/// Una sesión pasada del Historial (Fin v3 en modo pasada): su `WorkoutSession` (la guardada o, si el historial no la
/// trae, armada con sus series), su resumen con los récords revisados contra lo de antes, y lo que se le hace: corregir
/// una serie, borrarla, compartirla o repetirla.
///
/// Los récords no se guardan en ningún lado: salen del historial (`RecordBook`, `RecordTimeline`). Por eso corregir una
/// serie o borrar una sesión los recalcula solos, en el Fin de las sesiones siguientes, en el Historial y en Progreso.
@MainActor
enum PastSession {
    // MARK: La sesión y su resumen

    /// La sesión tal como se hizo. Las sembradas o importadas no guardan la foto: se arma con sus series.
    static func session(of workout: Workout) -> WorkoutSession {
        if let stored = workout.session, stored.endedAt != nil { return stored }
        var exercises: [SessionExercise] = []
        var logs: [SetLog] = []
        for (slot, sets) in slots(of: workout) {
            guard let first = sets.first else { continue }
            let key = first.exercise?.key ?? slot
            exercises.append(SessionExercise(id: slot, exerciseID: key, name: first.exercise?.localizedName ?? key, sets: sets.map(spec)))
            for (index, set) in sets.enumerated() {
                logs.append(SetLog(ref: SetRef(slot: slot, index: index), exerciseID: key, kind: set.kind, side: set.side,
                                   performance: set.performance, seconds: set.seconds, rpe: set.rpe, source: set.repSource,
                                   dropSegments: set.dropSegments, completedAt: set.completedAt))
            }
        }
        return WorkoutSession.completed(routineID: workout.routineKey, routineName: workout.routineName, exercises: exercises,
                                        logs: logs, history: RecordBook(), startedAt: workout.startedAt,
                                        endedAt: workout.endedAt ?? workout.startedAt)
    }

    /// Las series de una sesión sin foto, por lugar (en el orden de la sesión) y por número de serie.
    private static func slots(of workout: Workout) -> [(String, [WorkoutSet])] {
        var order: [String] = []
        var bySlot: [String: [WorkoutSet]] = [:]
        for set in workout.sortedSets {
            if bySlot[set.slot] == nil { order.append(set.slot) }
            bySlot[set.slot, default: []].append(set)
        }
        return order.map { slot in (slot, (bySlot[slot] ?? []).sorted { ($0.setIndex, $0.order) < ($1.setIndex, $1.order) }) }
    }

    private static func spec(_ set: WorkoutSet) -> SetSpec {
        SetSpec(kind: set.kind, weight: set.targetWeight, reps: set.kind.isTimed ? nil : set.targetReps, side: set.side,
                seconds: set.seconds, dropWeights: set.dropSegments.map(\.weight))
    }

    /// El resumen del Fin, con los récords contra todo lo que se hizo antes (como está guardado hoy).
    static func summary(of workout: Workout, all: [Workout], routines: [Routine]) -> WorkoutSummary {
        let before = TrainingHistory(workouts: all.filter { $0.endedAt != nil && $0.startedAt < workout.startedAt && $0 !== workout })
        let session = session(of: workout).rebased(on: before.recordBook())
        var summary = session.summary(effort: workout.effort, health: health(of: workout), now: workout.endedAt ?? workout.startedAt)
        summary.routineName = displayName(of: workout, routines: routines)
        return summary
    }

    /// Lo que guardó Salud al terminar. Nil si no hay nada (el historial sembrado o importado).
    static func health(of workout: Workout) -> WorkoutHealth? {
        guard workout.activeKilocalories != nil || workout.averageHeartRate != nil || workout.peakHeartRate != nil else { return nil }
        return WorkoutHealth(activeKilocalories: workout.activeKilocalories, averageHeartRate: workout.averageHeartRate,
                             peakHeartRate: workout.peakHeartRate, estimatedEffortScore: workout.estimatedEffortScore)
    }

    /// El nombre de la rutina en el idioma de la app (el entrenamiento guarda el nombre con que se hizo).
    static func displayName(of workout: Workout, routines: [Routine]) -> String {
        routines.first { $0.key == workout.routineKey }?.localizedName ?? workout.routineName
    }

    /// Lo que dice Salud de una sesión pasada: la traza, las zonas y sus cifras (en las demos, lo simulado).
    @MainActor
    static func healthReport(of workout: Workout) async -> HealthReport {
        await HealthServices.health.report(for: healthRange(of: workout))
    }

    /// El rango de Salud de una sesión pasada: el de su foto o, sin foto, de principio a fin con sus series.
    static func healthRange(of workout: Workout) -> HealthWorkoutRange {
        let end = workout.endedAt ?? workout.startedAt
        if let session = workout.session {
            var range = session.healthRange(end: end)
            range.manualID = session.manualHealthID ?? workout.legacyManualHealthID
            if range.manualID != nil { range.linkedID = workout.healthWorkoutID.flatMap(UUID.init(uuidString:)) }
            return range
        }
        let sets = workout.sortedSets
        return HealthWorkoutRange(start: workout.startedAt, end: end, activeDuration: duration(of: workout),
                                  setTimes: sets.filter(\.kind.isWorking).map(\.completedAt).sorted(),
                                  routineName: workout.routineName, workingSetsDone: sets.filter(\.kind.isWorking).count,
                                  workingSetsPlanned: sets.filter(\.kind.isWorking).count)
    }

    // MARK: Corregir la hora

    /// Editar → Hora: la sesión empezó en `start` y terminó en `end` (si `end` es antes, termina en `start`). Las series
    /// se recorren con el inicio y se quedan dentro del rango; la duración sale del rango nuevo. Devuelve el rango de Salud
    /// de antes, para cambiarlo también allá (`updateHealthTime`). Nil si no cambió nada.
    @discardableResult
    static func setTime(of workout: Workout, start: Date, end: Date, context: ModelContext,
                        target: (any SaveTarget)? = nil) -> HealthWorkoutRange? {
        let finish = max(start, end)
        guard start != workout.startedAt || finish != workout.endedAt else { return nil }
        guard !context.hasChanges || context.saveOrReport() else { return nil }
        let before = healthRange(of: workout)
        let shift = start.timeIntervalSince(workout.startedAt)
        if let stored = workout.session, stored.endedAt != nil {
            workout.sessionData = try? JSONEncoder().encode(stored.retimed(start: start, end: finish))
        }
        for set in workout.sortedSets {
            set.completedAt = min(max(set.completedAt.addingTimeInterval(shift), start), finish)
        }
        workout.startedAt = start
        workout.endedAt = finish
        guard SaveProblems.current.saveDraft(target ?? context, revert: { context.rollback() }) else { return nil }
        return before
    }

    /// "Duración 56 min": lo que dura con la hora que se está corrigiendo.
    static func durationLine(from start: Date, to end: Date) -> String {
        let minutes = Int((max(0, end.timeIntervalSince(start)) / 60).rounded())
        return String(localized: "Duración \(minutes) min", comment: "Editar la hora de una sesión pasada")
    }

    /// Después de `setTime`: si el entrenamiento de Salud ligado es de Cénit, se reemplaza con la hora nueva (misma
    /// identidad, `HKMetadataKeySyncIdentifier`). Si lo guardó el reloj, se le pide al reloj que lo mueva (contesta con el
    /// nuevo y la sesión se liga a ese). Lo de otra app no se toca.
    static func updateHealthTime(of workout: Workout, from old: HealthWorkoutRange, context: ModelContext,
                                 health: any HealthSource = HealthServices.health,
                                 watch: (any WatchHealthChannel)? = WatchLink.shared,
                                 requests: WatchHealthRequests = .shared) async {
        let linked = workout.healthWorkoutID.flatMap(UUID.init(uuidString:))
        if let linked, !HealthDeletionQueue.isExclusive(linked, to: workout, in: context) { return }
        let new = healthRange(of: workout)
        if let id = linked, let outcome = await health.retime(id, from: old, to: new, effort: workout.effort) {
            if case .saved(let saved) = outcome, saved != id {
                workout.healthWorkoutID = saved.uuidString
                context.saveOrReport()
            }
            return
        }
        guard case .cenitWatch(let info) = await health.owner(of: linked, range: old), let watch, watch.canAskWatch,
              workout.modelContext === context, !workout.isDeleted,
              workout.healthWorkoutID.flatMap(UUID.init(uuidString:)) == linked,
              linked == nil || linked == info.id,
              HealthDeletionQueue.isExclusive(info.id, to: linked == nil ? nil : workout, in: context) else { return }
        if linked == nil {
            // Llegó del reloj sin ligar: se liga, así la respuesta del reloj (el nuevo) encuentra la sesión.
            workout.healthWorkoutID = info.id.uuidString
            context.saveOrReport()
        }
        requests.ask(WatchHealthRequest(workoutUUID: info.id, start: info.start, end: info.end,
                                        action: .retime(start: new.start, end: new.end)), via: watch)
    }

    /// Tiempo activo (sin pausas): el de la sesión guardada o, sin foto, de principio a fin.
    nonisolated static func duration(of workout: Workout) -> TimeInterval {
        let end = workout.endedAt ?? workout.startedAt
        if let session = workout.session { return session.activeDuration(at: end) }
        return max(0, end.timeIntervalSince(workout.startedAt))
    }

    /// "La vez pasada" de una sesión para la frase del Fin: duración, series de trabajo y kilos levantados.
    static func previous(_ workout: Workout) -> PreviousWorkout {
        let working = workout.sortedSets.filter(\.kind.isWorking)
        let volume = working.reduce(0.0) { total, set in
            total + SetLog.volume(set.performance, drops: set.dropSegments, kind: set.kind, side: set.side, exerciseID: set.exercise?.key ?? "")
        }
        return PreviousWorkout(date: workout.startedAt, duration: duration(of: workout), workingSetsDone: working.count,
                               volume: volume)
    }

    /// La sesión anterior de la misma rutina (de `all`, ya terminadas), para la frase del Fin en la Sesión pasada.
    static func previous(of workout: Workout, all: [Workout]) -> PreviousWorkout? {
        guard !workout.routineKey.isEmpty,
              let previous = all.filter({ $0.routineKey == workout.routineKey && $0.endedAt != nil && $0.startedAt < workout.startedAt })
                .max(by: { $0.startedAt < $1.startedAt }) else { return nil }
        return self.previous(previous)
    }

    /// Los Training Max que subieron al terminar esta sesión: los cambios de `trainingMaxLog` con la fecha de su fin.
    static func trainingMaxUpdates(of workout: Workout, programs: [EnrolledProgram]) -> [TrainingMaxUpdate] {
        guard let end = workout.endedAt else { return [] }
        return programs.flatMap(\.trainingMaxLog).filter { update in
            update.date.map { abs($0.timeIntervalSince(end)) < 1 } ?? false
        }
    }

    /// Los ejercicios con lastre sobre el peso corporal ("+10 × 8").
    static func pairIDs(of workout: Workout) -> Set<String> {
        Set(workout.sortedSets.compactMap { set in set.exercise.flatMap { PairedDumbbells.isPair($0) ? $0.key : nil } })
    }

    static func bodyweightIDs(of workout: Workout) -> Set<String> {
        Set(workout.sortedSets.compactMap { set in set.exercise.flatMap { $0.isBodyweight ? $0.key : nil } })
    }

    /// La nota «solo de hoy» de cada ejercicio (por lugar): la que se guardó en sus series y, si el ejercicio no tuvo
    /// ninguna, la de la foto de la sesión.
    static func exerciseNotes(of workout: Workout) -> [String: String] {
        var notes = (workout.session?.exerciseNotes ?? [:]).filter { !$0.value.isEmpty }
        var fromSets: Set<String> = []
        for set in workout.sortedSets {
            guard let note = set.note, !note.isEmpty else { continue }
            if fromSets.insert(set.slot).inserted { notes[set.slot] = note }
        }
        return notes
    }

    // MARK: Quién contó la serie

    /// Si una serie la contó el reloj (Agregados v1): sin revisar (`watchAutomatic`) o revisada
    /// (`watchConfirmed`, `watchCorrected`). Las capturadas a mano no tienen origen que mostrar.
    enum WatchOrigin: Hashable {
        case counted, reviewed

        init?(_ source: RepSource) {
            switch source {
            case .watchAutomatic: self = .counted
            case .watchConfirmed, .watchCorrected: self = .reviewed
            case .manual, .imported, .agent: return nil
            }
        }
    }

    /// El origen de cada serie hecha que contó el reloj.
    static func watchOrigins(of workout: Workout) -> [SetRef: WatchOrigin] {
        var result: [SetRef: WatchOrigin] = [:]
        for log in session(of: workout).logs {
            if let origin = WatchOrigin(log.source) { result[log.ref] = origin }
        }
        return result
    }

    /// Los ejercicios (por lugar) con alguna serie del reloj: el relojito va antes de su mejor serie en "Lo que hiciste".
    static func watchSlots(_ origins: [SetRef: WatchOrigin]) -> Set<String> {
        Set(origins.keys.map(\.slot))
    }

    /// "La contó tu reloj" o "La contó tu reloj · revisada": el subtítulo de editar una serie pasada.
    static func watchLine(_ origin: WatchOrigin) -> String {
        switch origin {
        case .counted: String(localized: "La contó tu reloj", comment: "Sesión pasada: una serie que contó el reloj")
        case .reviewed: String(localized: "La contó tu reloj · revisada", comment: "Sesión pasada: una serie del reloj ya revisada")
        }
    }

    // MARK: Editar y borrar

    /// La serie guardada de una referencia de la sesión.
    static func workoutSet(for ref: SetRef, in workout: Workout) -> WorkoutSet? {
        if let stored = workout.session, stored.endedAt != nil {
            return workout.sortedSets.first { $0.slot == ref.slot && $0.setIndex == ref.index }
        }
        guard let sets = slots(of: workout).first(where: { $0.0 == ref.slot })?.1, sets.indices.contains(ref.index) else { return nil }
        return sets[ref.index]
    }

    /// Corrige una serie hecha de una sesión pasada (peso, reps y esfuerzo), con origen `manual`; si la contó el reloj,
    /// queda revisada como en la sesión: igual es `watchConfirmed`, cambiada es `watchCorrected`. Los récords de esta
    /// sesión y de las siguientes se recalculan solos.
    static func editSet(_ ref: SetRef, of workout: Workout, weight: Double, reps: Int, effort: EffortLevel?, context: ModelContext) {
        let set = workoutSet(for: ref, in: workout)
        editSet(ref, of: workout, DoneSetChange(weight: weight, reps: reps, effort: effort, seconds: set?.seconds,
                                                dropSegments: set?.dropSegments ?? [], side: set?.side ?? .both), context: context)
    }

    /// Corrige una serie de una sesión pasada con todo lo que se toca: también los segundos (T1-B), los tramos del drop
    /// (T3-B) y el lado (T4-B).
    @discardableResult
    static func editSet(_ ref: SetRef, of workout: Workout, _ change: DoneSetChange, context: ModelContext) -> Bool {
        let performance = SetPerformance(weight: change.weight, reps: change.reps)
        let set = workoutSet(for: ref, in: workout)
        let before = session(of: workout).log(ref)
        guard set != nil || before != nil else { return false }
        let old = before?.source ?? set?.repSource ?? .manual
        let changed = (before?.performance ?? set?.performance) != performance
        let source: RepSource = old.isFromWatch ? old.reviewed(changed: changed) : .manual
        let timed = (before?.kind ?? set?.kind)?.isTimed ?? false
        if var stored = workout.session, stored.endedAt != nil, stored.log(ref) != nil {
            stored.editLog(ref, performance: performance, rpe: .some(change.effort?.rpe), seconds: timed ? .some(change.seconds) : nil,
                           source: source, dropSegments: change.dropSegments, side: change.side, phoneEditedAt: .now)
            workout.sessionData = try? JSONEncoder().encode(stored)
        }
        if let set {
            set.weight = change.weight
            set.reps = change.reps
            set.rpe = change.effort?.rpe
            set.repSourceRaw = source.rawValue
            if timed { set.seconds = change.seconds }
            set.sideRaw = change.side.rawValue
            if set.kind == .drop {
                set.dropSegmentsData = change.dropSegments.isEmpty ? nil : try? JSONEncoder().encode(change.dropSegments)
            }
        }
        return context.saveOrReport()
    }

    /// Borra una serie hecha de una sesión pasada: queda como no hecha.
    static func deleteSet(_ ref: SetRef, of workout: Workout, context: ModelContext) {
        let set = workoutSet(for: ref, in: workout)
        if var stored = workout.session, stored.endedAt != nil {
            stored.removeLog(ref)
            workout.sessionData = try? JSONEncoder().encode(stored)
        }
        if let set { context.delete(set) }
        context.saveOrReport()
    }

    // MARK: Agregar y quitar

    /// La sesión ya no tiene ninguna serie: contaría como día entrenado, así que se pregunta si se borra.
    static func isEmpty(_ workout: Workout) -> Bool { (workout.sets ?? []).isEmpty }

    /// Solo valores del editor. Ni la foto ni las filas de SwiftData cambian al abrir o descartar.
    struct Addition {
        let slot: String?
        let key: String
        let name: String
        let spec: SetSpec
        let completedAt: Date
        let number: Int
        let load: LoadKind
        let bodyweight: Bool
        let pair: Bool
        var custom: ExerciseDraft?
    }

    static func draftSet(to slot: String, of workout: Workout) -> Addition? {
        let past = session(of: workout)
        guard let exercise = past.exercise(slot) else { return nil }
        let last = past.logs.filter { $0.ref.slot == slot }.max { $0.ref.index < $1.ref.index }
        var spec = last.map { log in
            SetSpec(kind: log.kind, weight: log.performance.weight, reps: log.kind.isTimed ? nil : log.performance.reps,
                    side: log.side, seconds: log.seconds)
        } ?? exercise.sets.last ?? .work(0, reps: 10)
        if spec.kind == .drop { spec.kind = .normal }
        let after = (last?.completedAt ?? workout.startedAt).addingTimeInterval(Self.addedSetGap)
        let item = workout.sortedSets.first { $0.slot == slot }?.exercise
        let number = exercise.sets.count { ($0.kind == .warmup) == (spec.kind == .warmup) } + 1
        return Addition(slot: slot, key: exercise.exerciseID, name: exercise.name, spec: spec, completedAt: after,
                        number: number, load: item?.loadKind ?? .barbell, bodyweight: item?.isBodyweight ?? false,
                        pair: item.map(PairedDumbbells.isPair) ?? false)
    }

    static func draftExercise(key: String, of workout: Workout, context: ModelContext) -> Addition? {
        guard let exercise = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first else { return nil }
        let history = TrainingHistory(context: context, before: workout.startedAt)
        let spec = exercise.defaultSpec(last: history.lastTop(of: key), seconds: history.lastSeconds(of: key))
        return Addition(slot: nil, key: key, name: exercise.localizedName, spec: spec, completedAt: workout.endedAt ?? workout.startedAt,
                        number: 1, load: exercise.loadKind, bodyweight: exercise.isBodyweight, pair: PairedDumbbells.isPair(exercise))
    }

    static func draftExercise(_ draft: ExerciseDraft, of workout: Workout) -> Addition {
        let spec: SetSpec = draft.measure.isTimed ? .timed(seconds: 45) : SetSpec(kind: draft.unilateral ? .unilateral : .normal, weight: 0, reps: 10)
        return Addition(slot: nil, key: "", name: draft.trimmedName, spec: spec, completedAt: workout.endedAt ?? workout.startedAt,
                        number: 1, load: draft.load, bodyweight: draft.isBodyweight,
                        pair: PairedDumbbells.isPair(key: "", loadKind: draft.load, isUnilateral: draft.unilateral, equipment: ""), custom: draft)
    }

    @discardableResult
    static func addSet(to slot: String, of workout: Workout, context: ModelContext) -> SetRef? {
        draftSet(to: slot, of: workout).flatMap { saveAddition($0, to: workout, context: context) }
    }

    @discardableResult
    static func addExercise(key: String, to workout: Workout, context: ModelContext) -> SetRef? {
        draftExercise(key: key, of: workout, context: context).flatMap { saveAddition($0, to: workout, context: context) }
    }

    /// "Borrar ejercicio": sus series se quitan de la sesión, del historial y de los récords.
    static func deleteExercise(_ slot: String, of workout: Workout, context: ModelContext) {
        if var stored = workout.session, stored.endedAt != nil {
            stored.removeExercise(slot)
            workout.sessionData = try? JSONEncoder().encode(stored)
        }
        for set in workout.sets ?? [] where set.slot == slot { context.delete(set) }
        context.saveOrReport()
    }

    /// Entre la última serie y la que se agrega: dos minutos (como un descanso).
    static let addedSetGap: TimeInterval = 120

    /// Guarda una serie hecha en la foto de la sesión (si la tiene) y como `WorkoutSet`, dentro de la hora de la sesión.
    static func saveAddition(_ draft: Addition, change: DoneSetChange? = nil, to workout: Workout,
                             context: ModelContext, target: (any SaveTarget)? = nil) -> SetRef? {
        guard workout.modelContext === context, !workout.isDeleted, !context.hasChanges || context.saveOrReport() else { return nil }
        // Al fallar una inserción SwiftData puede retener la relación inversa hasta el siguiente guardado.
        // El borrador aislado nunca publica esa copia y el reintento parte de la última sesión guardada.
        let id = workout.persistentModelID
        let staging = ModelContext(context.container)
        let session = FetchDescriptor<Workout>(predicate: #Predicate { $0.persistentModelID == id })
        guard let copy = try? staging.fetch(session).first,
              let ref = append(draft, change: change, to: copy, context: staging),
              SaveProblems.current.saveDraft(target ?? staging, revert: { staging.rollback() }) else { return nil }
        _ = try? context.fetch(session)
        return ref
    }

    private static func append(_ draft: Addition, change: DoneSetChange?, to workout: Workout, context: ModelContext) -> SetRef? {
        let key = draft.key
        let exercise = draft.custom?.insert(in: context) ?? (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first)
        guard exercise != nil || draft.slot != nil else { return nil }
        let exerciseKey = exercise?.key ?? key, spec = draft.spec
        let end = workout.endedAt ?? workout.startedAt
        let when = min(max(draft.completedAt, workout.startedAt), end)
        let performance = SetPerformance(weight: change?.weight ?? spec.weight, reps: change?.reps ?? spec.reps ?? 0)
        let seconds = spec.kind.isTimed ? (change?.seconds ?? spec.seconds) : nil
        let side = change?.side ?? spec.side
        let ref: SetRef
        let log: SetLog
        if var stored = workout.session, stored.endedAt != nil {
            let place = draft.slot ?? stored.addExercise(SessionExercise(exerciseID: exerciseKey, name: draft.name, sets: []))
            guard let added = stored.addDoneSet(to: place, spec: spec, completedAt: when, rpe: change?.effort?.rpe) else { return nil }
            stored.editLog(added, performance: performance, seconds: .some(seconds), side: side, phoneEditedAt: .now)
            guard let found = stored.log(added), let data = try? JSONEncoder().encode(stored) else { return nil }
            ref = added
            log = found
            workout.sessionData = data
        } else {
            let existing = slots(of: workout)
            let place = draft.slot ?? uniqueSlot(exerciseKey, taken: Set(existing.map(\.0)))
            let count = existing.first { $0.0 == place }?.1.count ?? 0
            ref = SetRef(slot: place, index: count)
            log = SetLog(ref: ref, exerciseID: exerciseKey, kind: spec.kind, side: side, performance: performance,
                         seconds: seconds, rpe: change?.effort?.rpe, completedAt: when)
        }
        let order = (workout.sets ?? []).map(\.order).max().map { $0 + 1 } ?? 0
        let set = WorkoutSet(order: order, exercise: exercise, log: log, target: spec)
        // Sin foto, el lugar se ordena por número de serie: la nueva va después de las que ya estaban.
        if workout.session?.endedAt == nil {
            set.setIndex = ((workout.sets ?? []).filter { $0.slot == ref.slot }.map(\.setIndex).max() ?? -1) + 1
        }
        context.insert(set)
        set.workout = workout
        return ref
    }

    private static func uniqueSlot(_ base: String, taken: Set<String>) -> String {
        var candidate = base
        var n = 2
        while taken.contains(candidate) {
            candidate = "\(base)-\(n)"
            n += 1
        }
        return candidate
    }

    // MARK: Registrar una sesión que olvidé

    typealias CopiedPlan = [(Exercise, SessionExercise)]

    /// La revisión no inserta sesiones. Guardar usa exactamente las series vistas.
    static func preview(routine: Routine?, start begin: Date, context: ModelContext) -> CopiedPlan {
        let history = TrainingHistory(context: context, before: begin)
        var planned: [(Exercise, SessionExercise)] = []
        for item in routine?.sortedItems ?? [] {
            guard let exercise = item.exercise else { continue }
            let sets = item.specs.map { lastTime($0, of: exercise.key, history: history, equipment: exercise.loadKind.equipment) }
            planned.append((exercise, SessionExercise(exerciseID: exercise.key, name: exercise.localizedName, sets: sets,
                                                      supersetGroup: item.supersetGroup)))
        }
        return planned
    }

    /// Crea una sesión ya terminada a mano: empieza en `start` y dura `minutes` (sin pasar de `now`). Con rutina, trae sus
    /// ejercicios y series como hechas con lo de la última vez **antes de esa fecha** (lo que no se ha hecho nunca, como
    /// está en la rutina); vacía, sin ejercicios (se agregan en Editar). A Salud la manda `sendToHealth`.
    static func logForgotten(routine: Routine?, start: Date, minutes: Int, now: Date, context: ModelContext, reviewed: CopiedPlan? = nil) -> Workout {
        let workout = insertForgotten(routine: routine, start: start, minutes: minutes, now: now, context: context, reviewed: reviewed)
        context.saveOrReport()
        return workout
    }

    static func insertForgotten(routine: Routine?, start: Date, minutes: Int, now: Date, context: ModelContext,
                                reviewed: CopiedPlan?, suggestion: HealthWorkoutInfo? = nil) -> Workout {
        let begin = min(start, now)
        let end = min(begin.addingTimeInterval(TimeInterval(max(1, minutes) * 60)), max(begin, now))
        let name = routine?.localizedName ?? String(localized: "Sesión libre")
        let key = routine?.key ?? SessionModel.freeRoutineKey
        let workout = Workout(startedAt: begin, routineName: name, routineKey: key, type: routine?.trainingType ?? SessionModel.freeType)
        // El enlace se guarda en la misma transacción que la sesión, antes de cualquier reintento.
        workout.healthWorkoutID = suggestion?.id.uuidString
        workout.activeKilocalories = suggestion?.activeKilocalories
        context.insert(workout)
        let planned = reviewed ?? preview(routine: routine, start: begin, context: context)
        // Los lugares que la sesión les da (dos veces el mismo ejercicio: "press-2").
        let slots = WorkoutSession(routineID: key, routineName: name, exercises: planned.map(\.1), startedAt: begin).exercises
        let total = slots.reduce(0) { $0 + $1.sets.count }
        let gap = end.timeIntervalSince(begin) / Double(total + 1)
        var logs: [SetLog] = []
        var step = 0
        for exercise in slots {
            for (index, spec) in exercise.sets.enumerated() {
                step += 1
                logs.append(SetLog(ref: SetRef(slot: exercise.id, index: index), exerciseID: exercise.exerciseID, kind: spec.kind,
                                   side: spec.side, performance: SetPerformance(weight: spec.weight, reps: spec.reps ?? 0),
                                   seconds: spec.kind.isTimed ? spec.seconds : nil,
                                   dropSegments: spec.kind == .drop ? spec.dropWeights.map { SetPerformance(weight: $0, reps: spec.reps ?? 0) } : [],
                                   completedAt: begin.addingTimeInterval(gap * Double(step))))
            }
        }
        var session = WorkoutSession.completed(routineID: key, routineName: name, exercises: slots, logs: logs, history: RecordBook(),
                                               startedAt: begin, endedAt: end)
        session.manualHealthID = UUID()
        workout.sessionData = try? JSONEncoder().encode(session)
        workout.endedAt = end
        workout.endedEarly = false
        let byKey = Dictionary(planned.map { ($0.0.key, $0.0) }, uniquingKeysWith: { first, _ in first })
        for (order, log) in session.logs.enumerated() {
            let set = WorkoutSet(order: order, exercise: byKey[log.exerciseID], log: log, target: session.spec(log.ref))
            context.insert(set)
            set.workout = workout
        }
        return workout
    }

    /// Una serie de la rutina con lo de la última vez antes de esa fecha: el peso y las reps de su mejor serie (las de
    /// trabajo) o sus segundos (por tiempo). El calentamiento se queda como en la rutina.
    static func lastTime(_ spec: SetSpec, of key: String, history: TrainingHistory, equipment: LoadEquipment) -> SetSpec {
        var result = spec
        guard spec.kind.isWorking else { return result }
        if spec.kind.isTimed {
            if let seconds = history.lastSeconds(of: key) { result.seconds = seconds }
        } else if let last = history.lastTop(of: key) {
            // Un drop lleva sus tramos en la misma proporción (`Planner.setWeight`).
            Planner.setWeight(&result, last.weight, equipment: equipment)
            result.reps = last.reps
        }
        return result
    }

    /// Persiste primero la intención exacta. Sin enlace exclusivo y confirmado solo se quita del historial.
    @discardableResult
    static func delete(_ workout: Workout, context: ModelContext, plan: HealthRemovalPlan = .nothing,
                       health: any HealthSource = HealthServices.health,
                       watch: (any WatchHealthChannel)? = WatchLink.shared, requests: WatchHealthRequests = .shared,
                       target: (any SaveTarget)? = nil, queue: HealthDeletionQueue = .shared) -> Bool {
        guard workout.modelContext === context, !workout.isDeleted, !context.hasChanges || context.saveOrReport() else { return false }
        var pending: UUID?
        if case .removesFromHealth(let id) = plan, workout.healthWorkoutID.flatMap(UUID.init(uuidString:)) == id,
           HealthDeletionQueue.isExclusive(id, to: workout, in: context) {
            guard queue.enqueue(.init(session: workout.persistentModelID, id: id, start: workout.startedAt,
                                      end: workout.endedAt ?? workout.startedAt)) else { return false }
            pending = id
        }
        context.delete(workout)
        guard SaveProblems.current.saveDraft(target ?? context, revert: { context.rollback() }) else {
            if let pending { queue.cancel(pending) }
            return false
        }
        workout.forgetManualHealthID()
        if pending != nil {
            Task { await queue.retry(in: context, health: health, watch: watch, requests: requests) }
        }
        return true
    }

    static func removalPlan(of workout: Workout, health: any HealthSource = HealthServices.health,
                            watch: (any WatchHealthChannel)? = WatchLink.shared) async -> HealthRemovalPlan {
        guard let context = workout.modelContext, let id = workout.healthWorkoutID.flatMap(UUID.init(uuidString:)) else { return .nothing }
        let owner = await health.owner(of: id, range: healthRange(of: workout))
        guard workout.modelContext === context, !workout.isDeleted, workout.healthWorkoutID.flatMap(UUID.init(uuidString:)) == id else { return .nothing }
        guard HealthDeletionQueue.isExclusive(id, to: workout, in: context) else { return .shared }
        let plan = HealthRemovalPlan.plan(owner, canAskWatch: watch?.canAskWatch ?? false)
        if case .removesFromHealth(let found) = plan, found != id { return .nothing }
        return plan
    }

    /// La hoja de borrar dice qué pasa en Salud; nunca promete lo que no se puede.
    static func deleteMessage(_ plan: HealthRemovalPlan) -> String {
        switch plan {
        case .nothing:
            String(localized: "Se quita de tu historial y tus récords. No se puede deshacer.")
        case .shared:
            String(localized: "Se quita de tu historial y tus récords. Otra sesión usa ese entrenamiento, así que se queda en Salud.")
        case .removesFromHealth:
            String(localized: "Se quita de tu historial y tus récords. También se borra de Salud: pulso, calorías y minutos. No se puede deshacer.",
                   comment: "BS2: borrar una sesión también la borra de Apple Salud")
        case .watchWorkoutStays:
            String(localized: "Se quita de tu historial y tus récords. El entrenamiento del reloj se queda en Salud; bórralo en la app Salud.",
                   comment: "BS2: el reloj no está para borrar su entrenamiento de Salud")
        case .otherAppStays:
            String(localized: "Se quita de tu historial y tus récords. El entrenamiento de otra app se queda en Salud.",
                   comment: "BS2: Curlift nunca borra lo de otra app en Salud")
        }
    }

    static func deleteConfirm(_ plan: HealthRemovalPlan) -> String {
        if case .removesFromHealth = plan { return String(localized: "Borrar de los dos", comment: "BS2: borrar de Curlift y de Salud") }
        return String(localized: "Borrar la sesión")
    }

    // MARK: Salud de lo que registras a mano

    static func verifiedSuggestion(_ selected: HealthWorkoutInfo, health: any HealthSource = HealthServices.health) async -> HealthWorkoutInfo? {
        let found = await health.foreignStrengthWorkouts(from: selected.start, to: selected.end)
        return found.first { $0.id == selected.id && $0.isStrength && !$0.isCenit && $0.start == selected.start && $0.end == selected.end }
    }

    /// "Registrar una sesión" la manda a Salud como entrenamiento de fuerza, con su inicio y su fin, y las calorías con
    /// el mismo método que una sesión normal (las del reloj si las hay; si no, las de otras fuentes; si no, el estimado de
    /// 3.5 MET con tu peso, que es lo único que Cénit escribe). Si el reloj u otra app ya tiene ese entrenamiento, no se
    /// guarda otro: se liga a ese (`HealthDuplicates`). Sin permiso, se queda solo en Cénit.
    @discardableResult
    static func sendToHealth(_ workout: Workout, context: ModelContext, health: any HealthSource = HealthServices.health,
                             suggestion: UUID? = nil) async -> HealthSaveOutcome {
        guard workout.modelContext === context, !workout.isDeleted, workout.endedAt != nil,
              workout.healthWorkoutID == suggestion?.uuidString else { return .notSaved }
        var range = healthRange(of: workout)
        range.linkedID = suggestion
        range.bodyMassKilograms = (try? context.fetch(FetchDescriptor<UserProfile>()).first)?.bodyMassKilograms
        let report = await health.report(for: range)
        guard workout.modelContext === context, !workout.isDeleted, workout.healthWorkoutID == suggestion?.uuidString,
              workout.startedAt == range.start, workout.endedAt == range.end else { return .notSaved }
        // «Usar estos datos» ya guardó el enlace. Solo completamos las mediciones de esa actividad.
        let outcome: HealthSaveOutcome
        if let suggestion {
            guard report.watchWorkoutID == suggestion else { return .notSaved }
            outcome = .associated(suggestion)
        } else {
            outcome = await health.save(range, report: report, effort: workout.effort)
        }
        switch outcome {
        case .saved(let id), .associated(let id):
            guard workout.modelContext === context, !workout.isDeleted else {
                // Solo deshacer el alta manual propia. Nunca una asociación ni una copia previa.
                if case .saved = outcome, range.manualID != nil, report.cenitWorkoutID == nil,
                   HealthDeletionQueue.isExclusive(id, to: nil, in: context) {
                    _ = await health.removeWorkout(id, range: range)
                }
                return .notSaved
            }
            workout.healthWorkoutID = id.uuidString
            if let measured = report.health {
                workout.activeKilocalories = workout.activeKilocalories ?? measured.activeKilocalories
                workout.averageHeartRate = workout.averageHeartRate ?? measured.averageHeartRate
                workout.peakHeartRate = workout.peakHeartRate ?? measured.peakHeartRate
                workout.estimatedEffortScore = workout.estimatedEffortScore ?? measured.estimatedEffortScore
            }
            context.saveOrReport()
        case .notSaved:
            break
        }
        return outcome
    }

    /// El esfuerzo de una sesión pasada cambió: se liga al entrenamiento de Salud que ya tiene (el de Cénit o el del reloj).
    static func updateHealthEffort(of workout: Workout, health: any HealthSource = HealthServices.health) async {
        guard let raw = workout.healthWorkoutID, let id = UUID(uuidString: raw), let effort = workout.effort else { return }
        _ = await health.update(after: .associated(id), range: healthRange(of: workout), report: nil, effort: effort)
    }

    // MARK: Compartir

    /// El resumen en texto para compartir: "Empuje B · jueves 22 de octubre / 56 min · 19 series · 8.4 t / Récords: …".
    static func shareText(_ summary: WorkoutSummary, bodyweightIDs: Set<String>, pairIDs: Set<String> = []) -> String {
        WorkoutMessage(summary, bodyweightIDs: bodyweightIDs, pairIDs: pairIDs).text
    }

    /// "Jueves 22 de octubre" (la hoja ···).
    static func dayLine(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide)).replacingOccurrences(of: ",", with: "").sentenceCased
    }
}

extension String {
    /// Solo la primera letra en mayúscula ("Jueves 22 de octubre", no "Jueves 22 De Octubre").
    var sentenceCased: String {
        prefix(1).uppercased(with: .autoupdatingCurrent) + dropFirst()
    }

    /// Un día o un mes a media frase: "el lunes", "desde julio". En inglés llevan mayúscula siempre ("on Monday", "since
    /// July"); solo "Today" y "Yesterday" bajan.
    var dateInSentence: String { dateInSentence(english: AppLanguage.isEnglish) }

    func dateInSentence(english: Bool) -> String {
        guard english else { return prefix(1).lowercased(with: Locale(identifier: "es")) + dropFirst() }
        return ["Today", "Yesterday"].contains(self) ? lowercased() : self
    }

    /// Un nombre (de ejercicio, músculo o rutina) a media frase: baja solo la primera letra, y solo si la palabra no es una
    /// sigla ("Press Arnold" → "press Arnold", "RDL" se queda "RDL"). Antes se pasaba todo a minúsculas ("rdl", "press
    /// arnold"; corrida de entrenar).
    var inSentence: String { inSentence(locale: .autoupdatingCurrent) }

    func inSentence(locale: Locale) -> String {
        guard let first = first, first.isUppercase else { return self }
        let word = prefix { !$0.isWhitespace && $0 != "-" }
        // Una sigla (dos o más mayúsculas seguidas, "RDL", "TRX") se queda como está.
        if word.count > 1, word.dropFirst().first?.isUppercase == true { return self }
        return prefix(1).lowercased(with: locale) + dropFirst()
    }
}

// MARK: - Repetir esta sesión

extension SessionModel {
    /// "Repetir esta sesión": la misma rutina, los mismos ejercicios y los pesos de esa vez (`WorkoutSession.repeated`),
    /// con el flujo de siempre (almacén, descanso y Live Activity). Las sugerencias ("la vez pasada", "sube") salen del
    /// historial de hoy, como al empezar la rutina.
    convenience init(repeating workout: Workout, context: ModelContext, clock: SessionClock,
                     livePulse: Bool = HealthServices.hasLivePulse) {
        let start = clock.now
        let history = TrainingHistory(context: context, before: start)
        let key = workout.routineKey
        let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
        var info: [String: ExerciseInfo] = routine.map { Planner.plan(for: $0, history: history, now: start).info } ?? [:]
        let past = PastSession.session(of: workout)
        for exercise in past.exercises where info[exercise.exerciseID] == nil {
            let id = exercise.exerciseID
            if let found = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == id })).first {
                info[id] = Planner.info(for: found, history: history)
            }
        }
        let prefs = Preferences.current(in: context)
        var preferences = RestPreferences.session(prefs.restSetting, info: info)
        // Las mismas reglas que al empezar una rutina: sin reloj el descanso va por tiempo, y con "Calentamiento sugerido"
        // apagado los calentamientos de esa vez se saltan.
        if !livePulse { preferences = Self.timedRest(preferences) }
        var session = past.repeated(history: history.recordBook(), restPreferences: preferences, startedAt: start)
        if !prefs.suggestedWarmup { session.setWarmupsSkipped(true) }
        session.routineName = routine?.localizedName ?? workout.routineName
        let store = SessionStore(context: context, routineName: session.routineName, routineKey: key, type: workout.trainingType,
                                 startedAt: start)
        self.init(session: session, info: info, type: workout.trainingType, routineKey: key, store: store, clock: clock)
        store.save(session)
    }
}

extension AppModel {
    /// Empieza una sesión igual a una pasada. Si ya hay otra abierta, pregunta antes (una ya terminada se suelta primero).
    func repeatSession(_ workout: Workout, context: ModelContext, phoneOnly: Bool = false) {
        // Con otra sesión abierta pregunta como Empezar (la misma rutina abierta solo se abre).
        guard !asksBeforeStarting(.repeating(workout), context: context, phoneOnly: phoneOnly) else { return }
        let model = SessionModel(repeating: workout, context: context, clock: clock)
        prepare(model, phoneOnly: phoneOnly)
        adopt(model, presented: true)
    }
}
