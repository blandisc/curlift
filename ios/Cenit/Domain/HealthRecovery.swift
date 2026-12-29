import Foundation
import SwiftData
import CenitCore

/// Los entrenamientos que «Empezar» dejó fuera de Salud (20 a): el iPhone arrancaba sin el reloj y la sesión se quedaba solo
/// en Cénit sin que la persona lo hubiera pedido. Aquí se buscan y, si ella lo confirma, se agregan.
///
/// - **Nada solo:** `find` solo lee. `add` escribe lo que la persona ya vio en la lista, y vuelve a revisar Salud antes de
///   cada uno.
/// - **Sin duplicar:** si a esa hora ya hay otro entrenamiento en Salud, de quien sea, no se agrega. Si Salud no se pudo leer,
///   tampoco: «no lo encontré» y «no pude buscar» no son lo mismo. Y sin permiso de leer, Salud contesta sin error y solo
///   con lo de Cénit; por eso antes se comprueba que se vea algo de alguien más (`seesOthers`).
/// - **Sin inventar:** va la hora, las pausas y las series; calorías y pulso, vacíos. El esfuerzo, solo el que se eligió.
/// - **Se puede quitar:** cada uno lleva `CenitHealthMetadata.recovered`; `undo` borra esos y ningún otro.
@MainActor
enum HealthRecovery {
    /// Desde la primera versión que preguntaba con qué aparato empezar hasta que se instaló la que arranca con el reloj. Lo
    /// que después se guarde «Solo en el iPhone» es a propósito y no entra. El corte es la hora en que se instaló la
    /// 2612.25.1 en un aparato real.
    static let affected = DateInterval(start: date(20, 0, 0), end: date(25, 14, 13, 3))

    private static func date(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Mexico_City") ?? .current
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second)) ?? .distantPast
    }

    enum Status: Hashable, Sendable {
        /// No está en Salud: se puede agregar.
        case missing
        /// Cénit ya lo tenía en Salud y no lo había anotado.
        case alreadySaved(UUID)
        /// A esa hora hay otro (el del reloj o el de otra app).
        case overlaps(source: String)
    }

    struct Item: Identifiable {
        let workout: Workout
        let status: Status
        var id: PersistentIdentifier { workout.persistentModelID }
    }

    struct Result: Hashable, Sendable {
        var added = 0
        var skipped = 0
        var failed = 0
    }

    /// Lo que quedó solo en Cénit en esas fechas, con al menos una serie, del más viejo al más nuevo.
    static func candidates(in context: ModelContext, affected: DateInterval = affected) -> [Workout] {
        let start = affected.start, end = affected.end
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate { $0.endedAt != nil && $0.healthWorkoutID == nil && $0.startedAt >= start && $0.startedAt < end },
            sortBy: [SortDescriptor(\.startedAt)])
        return ((try? context.fetch(descriptor)) ?? []).filter { workout in
            guard let finish = workout.endedAt, finish > workout.startedAt else { return false }
            return workout.session?.recordsOnlyInCenit == true && !workout.sortedSets.isEmpty
        }
    }

    /// La lista para confirmar. Solo lee. Lanza si Salud no se pudo leer, o si solo se ve lo de Cénit.
    static func find(in context: ModelContext, store: any HealthStoring, affected: DateInterval = affected) async throws -> [Item] {
        let workouts = candidates(in: context, affected: affected)
        guard !workouts.isEmpty else { return [] }
        guard store.isAvailable, store.shareStatus(.workouts) == .authorized else { throw HealthError.notReadable }
        guard try await seesOthers(store) else { throw HealthError.onlyOwnVisible }
        var items: [Item] = []
        for workout in workouts {
            guard let range = range(of: workout) else { continue }
            let status = try await status(of: range, store: store)
            if !isGone(workout) { items.append(Item(workout: workout, status: status)) }
        }
        return items
    }

    /// Los que Cénit ya tenía en Salud se anotan y salen de la lista: no falta nada con ellos. Devuelve los demás.
    static func settle(_ items: [Item], context: ModelContext) -> [Item] {
        items.filter { item in
            guard case .alreadySaved(let id) = item.status else { return true }
            note(id, in: item.workout, context: context)
            return false
        }
    }

    /// Se ve al menos un entrenamiento que no guardó Cénit, ni en el iPhone ni en el reloj, desde un año antes. Es la única
    /// seña de que hay permiso de leer. Quien no tenga ninguno se queda sin poder agregar: es mejor eso que duplicar.
    private static func seesOthers(_ store: any HealthStoring) async throws -> Bool {
        try await store.readWorkouts(from: affected.start.addingTimeInterval(-365 * 86_400), to: .now)
            .contains { !$0.isCenit && !$0.isCenitWatch }
    }

    /// Agrega los que faltan de `workouts`. Se anota cada uno al momento: si la app se cierra a la mitad, la siguiente vez
    /// sigue con los demás, y el que alcanzó a guardarse se reconoce por su identidad.
    static func add(_ workouts: [Workout], context: ModelContext, store: any HealthStoring) async -> Result {
        var result = Result()
        guard !isWorking else { return result }
        isWorking = true
        defer { isWorking = false }
        guard (try? await seesOthers(store)) == true else {
            result.failed = workouts.filter { !isGone($0) && $0.healthWorkoutID == nil }.count
            return result
        }
        for workout in workouts {
            guard !isGone(workout), workout.healthWorkoutID == nil, let range = range(of: workout) else { continue }
            do {
                switch try await status(of: range, store: store) {
                case .overlaps:
                    result.skipped += 1
                case .alreadySaved(let id):
                    result.skipped += 1
                    note(id, in: workout, context: context)
                case .missing:
                    guard !isGone(workout) else { continue }
                    var metadata = HealthMath.metadata(for: range)
                    metadata[CenitHealthMetadata.recovered] = "1"
                    let id = try await store.saveWorkout(HealthWorkoutDraft(start: range.start, end: range.end, pauses: range.pausesForSaving,
                                                                            activeKilocalories: nil, syncIdentifier: range.syncIdentifier,
                                                                            metadata: metadata))
                    // Se borró del Historial mientras Salud guardaba: tampoco se queda allá.
                    guard !isGone(workout) else {
                        try? await store.deleteWorkout(id)
                        continue
                    }
                    note(id, in: workout, context: context)
                    result.added += 1
                    if let effort = workout.effort { try? await store.relateEffort(effort.healthEffortScore, toWorkout: id) }
                }
            } catch {
                healthLog.error("No se recuperó un entrenamiento: \(error.localizedDescription, privacy: .public)")
                result.failed += 1
            }
        }
        return result
    }

    /// Los que `add` puso en Salud y siguen ahí. Un día de margen: la hora pudo corregirse después.
    static func recovered(store: any HealthStoring, affected: DateInterval = affected) async throws -> [HealthWorkoutInfo] {
        try await store.readWorkouts(from: affected.start.addingTimeInterval(-86_400), to: affected.end.addingTimeInterval(86_400))
            .filter { $0.isCenit && $0.metadata[CenitHealthMetadata.recovered] != nil }
    }

    /// Quita de Salud los que agregó `add`, y solo esos. Las sesiones siguen en Cénit. Devuelve cuántos quitó.
    static func undo(context: ModelContext, store: any HealthStoring, affected: DateInterval = affected) async throws -> Int {
        guard !isWorking else { return 0 }
        isWorking = true
        defer { isWorking = false }
        var removed = 0
        for own in try await recovered(store: store, affected: affected) {
            try await store.deleteWorkout(own.id)
            let raw: String? = own.id.uuidString
            for workout in (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.healthWorkoutID == raw }))) ?? [] {
                workout.healthWorkoutID = nil
            }
            context.saveOrReport()
            removed += 1
        }
        return removed
    }

    /// Dos toques seguidos no corren dos veces a la vez.
    private static var isWorking = false

    private static func isGone(_ workout: Workout) -> Bool { workout.isDeleted || workout.modelContext == nil }

    private static func range(of workout: Workout) -> HealthWorkoutRange? {
        guard let session = workout.session, let end = workout.endedAt else { return nil }
        return session.healthRange(end: end)
    }

    private static func note(_ id: UUID, in workout: Workout, context: ModelContext) {
        guard !isGone(workout) else { return }
        workout.healthWorkoutID = id.uuidString
        context.saveOrReport()
    }

    /// Más estricto que `HealthDuplicates`: cualquier entrenamiento que comparta tiempo cuenta. Aquí es mejor dejar uno
    /// fuera que contarlo dos veces.
    private static func status(of range: HealthWorkoutRange, store: any HealthStoring) async throws -> Status {
        let found = try await store.readWorkouts(from: range.start, to: range.end)
            .filter { HealthDuplicates.overlap(range.start, range.end, $0.start, $0.end) > 0 }
        if let own = found.first(where: { $0.isCenit && $0.syncIdentifier == range.syncIdentifier }) { return .alreadySaved(own.id) }
        if let other = found.first { return .overlaps(source: other.sourceName) }
        return .missing
    }
}
