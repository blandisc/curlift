import Foundation
import os
import SwiftData
import CenitCore
import CenitDesign

/// Las sesiones guardadas como valores, leídas de SwiftData una sola vez (con dos años de historial, Entrenar leía cada
/// serie de cada sesión cinco o seis veces por cada cosa que calculaba y abrir la pestaña tardaba segundos). Cómo vas, los
/// récords, el Historial, la ficha y la progresión (`TrainingHistory`) leen de aquí.
///
/// Se invalida por sesión, nunca por tiempo: al guardar (`ModelContext.didSave`) se olvidan las sesiones que cambiaron
/// (la sesión, una de sus series o una serie nueva), y lo que está cambiado sin guardar en el contexto no se lee de la
/// caja (se lee de SwiftData como antes). Así lo que se ve es siempre lo guardado.
@MainActor
enum WorkoutDigest {
    /// Una serie como valor.
    struct SetValue: Hashable, Sendable {
        /// La clave del ejercicio; nil si la serie perdió su ejercicio (se borró).
        var exerciseKey: String?
        var slot: String
        var kind: SetKind
        var side: SetSide
        var performance: SetPerformance
        var dropSegments: [SetPerformance]
        var rpe: Double?
        var seconds: Int?
        var targetWeight: Double
        var targetReps: Int

        init(_ set: WorkoutSet) {
            exerciseKey = set.exercise?.key
            slot = set.slot
            kind = set.kind
            side = set.side
            performance = set.performance
            dropSegments = set.dropSegments
            rpe = set.rpe
            seconds = set.seconds
            targetWeight = set.targetWeight
            targetReps = set.targetReps
        }
    }

    /// Una sesión como valor: lo que leen las cuentas de historial.
    struct Value: Sendable {
        var id: PersistentIdentifier
        var startedAt: Date
        var endedAt: Date?
        /// `PastSession.duration` (lo activo, sin pausas).
        var duration: TimeInterval
        var type: TrainingType
        /// Sus series en el orden en que se hicieron (`Workout.sortedSets`).
        var sets: [SetValue]

        init(_ workout: Workout, sorted: [WorkoutSet]) {
            id = workout.persistentModelID
            startedAt = workout.startedAt
            endedAt = workout.endedAt
            duration = PastSession.duration(of: workout)
            type = workout.trainingType
            sets = sorted.map(SetValue.init)
        }

        /// Como la lee `CenitCore` (`ProgresoData.logged`).
        var logged: LoggedWorkout<PersistentIdentifier, TrainingType> {
            LoggedWorkout(id: id, startedAt: startedAt, duration: duration, kind: type,
                          sets: sets.map { set in
                              LoggedSet(exerciseID: set.exerciseKey ?? set.slot, kind: set.kind, performance: set.performance,
                                        dropSegments: set.dropSegments, rpe: set.rpe)
                          })
        }
    }

    private static var cache: [PersistentIdentifier: Value] = [:]
    /// De qué sesión es cada serie leída (para olvidar la sesión cuando cambia una serie).
    private static var owners: [PersistentIdentifier: PersistentIdentifier] = [:]
    private static var observer: NSObjectProtocol?

    /// Cuántas sesiones hay en la caja (pruebas).
    static var cachedCount: Int { cache.count }

    /// Las sesiones como valores, en el mismo orden. Las terminadas salen de la caja; las abiertas y lo cambiado sin
    /// guardar se leen de SwiftData.
    static func values(of workouts: [Workout]) -> [Value] {
        observe()
        let dirty = unsavedWorkouts(around: workouts)
        prefetch(workouts)
        return workouts.map { workout in value(of: workout, dirty: dirty) }
    }

    /// La primera vez (muchas sesiones sin leer), sus series se traen en una sola lectura y no sesión por sesión: con dos
    /// años de historial, leer cada sesión por separado tardaba cerca de un segundo.
    private static func prefetch(_ workouts: [Workout]) {
        let missing = workouts.lazy.filter { cache[$0.persistentModelID] == nil }.prefix(prefetchThreshold + 1).count
        guard missing > prefetchThreshold, let context = workouts.first?.modelContext else { return }
        var descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil })
        descriptor.relationshipKeyPathsForPrefetching = [\.sets]
        _ = try? context.fetch(descriptor)
        var sets = FetchDescriptor<WorkoutSet>()
        sets.relationshipKeyPathsForPrefetching = [\.exercise]
        _ = try? context.fetch(sets)
    }

    /// Desde cuántas sesiones sin leer conviene traerlas todas de una vez.
    static let prefetchThreshold = 20

    /// Una sesión como valor.
    static func value(of workout: Workout) -> Value {
        observe()
        return value(of: workout, dirty: unsavedWorkouts(around: [workout]))
    }

    /// Series de trabajo que tocaban por lugar, según la foto de la sesión.
    private static var planned: [PersistentIdentifier: [String: Int]] = [:]

    /// Cuántas series de trabajo tocaban en esos lugares. 0 si la sesión no guardó su foto (importada).
    static func plannedSets(of workout: Workout, slots: Set<String>) -> Int {
        observe()
        let id = workout.persistentModelID
        let cacheable = workout.endedAt != nil && workout.modelContext?.hasChanges == false
        let counts: [String: Int]
        if cacheable, let cached = planned[id] {
            counts = cached
        } else {
            counts = Dictionary((workout.session?.exercises ?? []).map { exercise in
                (exercise.id, exercise.sets.filter { $0.kind.isWorking && !$0.kind.isTimed }.count)
            }, uniquingKeysWith: +)
            if cacheable { planned[id] = counts }
        }
        return slots.reduce(0) { $0 + (counts[$1] ?? 0) }
    }

    /// Las sesiones como las lee `CenitCore`.
    static func logged(_ workouts: [Workout]) -> [LoggedWorkout<PersistentIdentifier, TrainingType>] {
        values(of: workouts).map(\.logged)
    }

    // MARK: Los récords de todo el historial

    typealias Timeline = RecordTimeline<PersistentIdentifier, TrainingType>
    /// La cronología de récords ya calculada y de qué sesiones salió. Se olvida al cambiar cualquier sesión.
    private static var records: (ids: [PersistentIdentifier], timeline: Timeline)?

    /// Los récords de esas sesiones terminadas. Con años de historial es lo que más cuesta de Cómo vas: se calcula una vez
    /// (en segundo plano, `warm`) y sirve a Cómo vas, Tus récords y Tu semana.
    static func timeline(of workouts: [Workout]) -> Timeline {
        let ids = workouts.map(\.persistentModelID)
        let clean = unsavedWorkouts(around: workouts).isDisjoint(with: ids)
        observe()
        if clean, let records, records.ids == ids { return records.timeline }
        let timeline = Timeline(workouts: logged(workouts))
        if clean, workouts.allSatisfy({ $0.endedAt != nil }) { records = (ids, timeline) }
        return timeline
    }

    // MARK: Un historial largo, en segundo plano

    /// Desde cuántas sesiones sin leer se leen fuera del hilo principal. Con menos, leerlas al dibujar no se nota.
    static let warmThreshold = 300
    private static var warming: Task<Void, Never>?
    /// Lo que cambió mientras se leía en segundo plano: eso no se guarda (puede ser lo de antes).
    private static var changedWhileWarming: Set<PersistentIdentifier> = []
    /// Sube al olvidar todo: una lectura que empezó antes ya no sirve.
    private static var epoch = 0

    /// Si falta tanto por leer que hacerlo ahora detendría la pantalla.
    static func needsWarming(_ workouts: [Workout]) -> Bool {
        guard workouts.count > warmThreshold else { return false }
        return workouts.lazy.filter { $0.endedAt != nil && cache[$0.persistentModelID] == nil }.prefix(warmThreshold + 1).count > warmThreshold
    }

    /// Lee en segundo plano las sesiones terminadas si faltan muchas; al terminar ya están en la caja. Si ya se están
    /// leyendo, espera a esa misma lectura.
    static func warm(_ container: ModelContainer) async {
        if let warming { return await warming.value }
        observe()
        let finished = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil })
        let count = (try? container.mainContext.fetchCount(finished)) ?? 0
        guard count - cache.count > warmThreshold else { return }
        let task = Task {
            // Si a media lectura se olvidó todo (se restauró un respaldo), se lee otra vez.
            for _ in 0..<2 {
                changedWhileWarming.removeAll()
                let started = epoch
                let read = await Task.detached(priority: .userInitiated) { readAll(container) }.value
                guard started == epoch else { continue }
                for item in read.items where !changedWhileWarming.contains(item.value.id) && cache[item.value.id] == nil {
                    cache[item.value.id] = item.value
                    for set in item.sets { owners[set] = item.value.id }
                }
                if changedWhileWarming.isEmpty { records = (read.items.map(\.value.id), read.timeline) }
                break
            }
            changedWhileWarming.removeAll()
            warming = nil
        }
        warming = task
        await task.value
    }

    /// Si hay una lectura en segundo plano en curso.
    static var isWarming: Bool { warming != nil }

    private struct Read: Sendable {
        var value: Value
        var sets: [PersistentIdentifier]
    }

    nonisolated private static func readAll(_ container: ModelContainer) -> (items: [Read], timeline: Timeline) {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        var sets = FetchDescriptor<WorkoutSet>()
        sets.relationshipKeyPathsForPrefetching = [\.exercise]
        let kept = (try? context.fetch(sets)) ?? []
        var finished = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }, sortBy: [SortDescriptor(\.startedAt)])
        finished.relationshipKeyPathsForPrefetching = [\.sets]
        let items = withExtendedLifetime(kept) {
            ((try? context.fetch(finished)) ?? []).map { workout in
                let sorted = workout.sortedSets
                return Read(value: Value(workout, sorted: sorted), sets: sorted.map(\.persistentModelID))
            }
        }
        return (items, Timeline(workouts: items.map(\.value.logged)))
    }

    /// Olvida todo (pruebas, borrar los datos, restaurar un respaldo).
    static func reset() {
        epoch += 1
        cache.removeAll()
        owners.removeAll()
        planned.removeAll()
        records = nil
    }

    private static func value(of workout: Workout, dirty: Set<PersistentIdentifier>) -> Value {
        let id = workout.persistentModelID
        let cacheable = workout.endedAt != nil && workout.modelContext != nil && !dirty.contains(id)
        if cacheable, let cached = cache[id] { return cached }
        let sorted = workout.sortedSets
        let value = Value(workout, sorted: sorted)
        if cacheable {
            cache[id] = value
            for set in sorted { owners[set.persistentModelID] = id }
        }
        return value
    }

    /// Las sesiones con algo cambiado sin guardar en su contexto (ellas, sus series o una serie nueva o borrada).
    private static func unsavedWorkouts(around workouts: [Workout]) -> Set<PersistentIdentifier> {
        var dirty: Set<PersistentIdentifier> = []
        var seen: Set<ObjectIdentifier> = []
        for workout in workouts.prefix(1) + workouts.suffix(1) {
            guard let context = workout.modelContext, seen.insert(ObjectIdentifier(context)).inserted, context.hasChanges else { continue }
            for model in context.insertedModelsArray + context.changedModelsArray + context.deletedModelsArray {
                if let workout = model as? Workout {
                    dirty.insert(workout.persistentModelID)
                } else if let set = model as? WorkoutSet {
                    if let owner = owners[set.persistentModelID] { dirty.insert(owner) }
                    if let owner = set.workout?.persistentModelID { dirty.insert(owner) }
                }
            }
        }
        return dirty
    }

    /// Al guardar cualquier contexto: se olvidan las sesiones que cambiaron.
    private static func observe() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: nil) { note in
            let keys: [ModelContext.NotificationKey] = [.insertedIdentifiers, .updatedIdentifiers, .deletedIdentifiers]
            let ids = keys.flatMap { note.userInfo?[$0.rawValue] as? [PersistentIdentifier] ?? [] }
            let all = note.userInfo?[ModelContext.NotificationKey.invalidatedAllIdentifiers.rawValue] != nil
            if Thread.isMainThread {
                // En el hilo principal el contexto que guardó es el de la app: se usa ahí mismo, sin cruzar de hilo.
                nonisolated(unsafe) let saved = note.object as? ModelContext
                MainActor.assumeIsolated { all ? reset() : forget(ids, in: saved) }
            } else {
                // Un contexto de fondo: sin él no se puede saber de qué sesión es una serie nueva; ante la duda, todo.
                Task { @MainActor in all ? reset() : forget(ids, in: nil) }
            }
        }
    }

    private static func forget(_ ids: [PersistentIdentifier], in context: ModelContext?) {
        if ids.contains(where: { $0.entityName == "Workout" || $0.entityName == "WorkoutSet" }) { records = nil }
        for id in ids {
            planned.removeValue(forKey: id)
            if warming != nil { changedWhileWarming.insert(id) }
            if cache.removeValue(forKey: id) != nil { continue }
            if let owner = owners.removeValue(forKey: id) {
                cache.removeValue(forKey: owner)
                if warming != nil { changedWhileWarming.insert(owner) }
                continue
            }
            // Una serie nueva (o una que no se había leído): su sesión, si se puede saber; si no, se olvida todo.
            guard id.entityName == "WorkoutSet" else { continue }
            if let context, let set = context.registeredModel(for: id) as WorkoutSet? {
                if let owner = set.workout?.persistentModelID {
                    cache.removeValue(forKey: owner)
                    if warming != nil { changedWhileWarming.insert(owner) }
                }
            } else {
                reset()
                return
            }
        }
    }
}

// MARK: - Lo calculado de una pantalla, guardado entre dibujos

/// Cuántas veces se ha guardado cualquier contexto de SwiftData. Las pantallas lo ponen en la clave de lo que guardan:
/// los modelos son referencias y cambian por dentro sin que cambie el arreglo de `@Query`; al guardar, la vuelta cambia.
enum ModelSaves {
    private static let counter = OSAllocatedUnfairLock(initialState: 0)
    nonisolated(unsafe) private static var observer: NSObjectProtocol?
    private static let start = OSAllocatedUnfairLock(initialState: false)

    /// La vuelta actual. La primera lectura empieza a escuchar los guardados (antes no había nada guardado en caché).
    static var revision: Int {
        let first = start.withLock { started in
            defer { started = true }
            return !started
        }
        if first {
            observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: nil) { _ in
                counter.withLock { $0 += 1 }
            }
        }
        return counter.withLock { $0 }
    }
}

/// Un valor calculado y su clave: si la clave no cambió, se devuelve el mismo sin volver a calcularlo. Va en `@State`
/// (una clase sin `@Observable`: guardar dentro de `body` no vuelve a dibujar la pantalla).
@MainActor
final class RenderMemo<Key: Equatable, Value> {
    private var key: Key?
    private var value: Value?
    /// Cuántas veces se calculó (pruebas).
    private(set) var computations = 0

    init() {}

    func value(for key: Key, compute: () -> Value) -> Value {
        if let value, self.key == key { return value }
        let fresh = compute()
        self.key = key
        value = fresh
        computations += 1
        return fresh
    }
}
