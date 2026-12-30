import Foundation
import os
import HealthKit
import SwiftData
import WatchConnectivity
import CenitCore
import CenitMotion
import CenitTools

// MARK: - Lo que el reloj borra o mueve en Salud

/// Cómo se le pide algo de Salud al reloj (lo implementa `WatchLink`; las pruebas, uno falso).
@MainActor
protocol WatchHealthChannel: AnyObject {
    /// Hay un reloj con Cénit que lo puede recibir (aunque ahora esté lejos: la cola del sistema lo entrega después).
    var canAskWatch: Bool { get }
    func send(_ request: WatchHealthRequest)
}

/// Lo que el iPhone le pidió al reloj en Salud y todavía no contesta, y lo que no se pudo (para decirlo). Nada se queda a
/// medias sin avisar: si el reloj contesta que no pudo, o no contesta en `patience`, el Historial lo dice («El entrenamiento
/// del reloj del 22 nov se quedó en Salud. Bórralo en la app Salud»).
@MainActor
@Observable
final class WatchHealthRequests {
    static let shared = WatchHealthRequests(defaults: .standard)
    static let key = "cenit.reloj.saludPendiente"
    /// Lo más que se espera al reloj (puede estar apagado o lejos unos días).
    static let patience: TimeInterval = 3 * 86_400

    struct Pending: Codable, Hashable {
        var request: WatchHealthRequest
        var sentAt: Date
    }

    /// Lo que no se pudo hacer en Salud.
    struct Notice: Codable, Hashable, Identifiable {
        enum Kind: String, Codable { case stayed, notMoved }
        var id: UUID
        var kind: Kind
        /// El día del entrenamiento (para decir cuál).
        var day: Date
    }

    private(set) var pending: [Pending] = []
    private(set) var notices: [Notice] = []
    @ObservationIgnored private let defaults: UserDefaults?

    init(defaults: UserDefaults?) {
        self.defaults = defaults
        if let data = defaults?.data(forKey: Self.key), let saved = try? JSONDecoder().decode(Stored.self, from: data) {
            pending = saved.pending
            notices = saved.notices
        }
    }

    private struct Stored: Codable {
        var pending: [Pending]
        var notices: [Notice]
    }

    /// Se pide al reloj y se anota.
    func ask(_ request: WatchHealthRequest, via channel: WatchHealthChannel, now: Date = .now) {
        pending.append(Pending(request: request, sentAt: now))
        save()
        channel.send(request)
    }

    /// Lo que contestó el reloj. Si movió el entrenamiento, la sesión se liga al nuevo. Si no pudo, queda el aviso.
    func receive(_ result: WatchHealthResult, context: ModelContext?) {
        guard let index = pending.firstIndex(where: { $0.request.id == result.requestID }) else { return }
        let request = pending.remove(at: index).request
        if case .retimed(let new) = result.outcome, let context {
            let old = result.workoutUUID.uuidString
            let linked = (try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.healthWorkoutID == old }))) ?? []
            for workout in linked { workout.healthWorkoutID = new.uuidString }
            context.saveOrReport()
        }
        if !result.isDone { notices.append(notice(for: request)) }
        save()
    }

    /// Lo que el reloj no contestó a tiempo pasa a aviso.
    func expire(now: Date = .now) {
        let late = pending.filter { now.timeIntervalSince($0.sentAt) > Self.patience }
        guard !late.isEmpty else { return }
        pending.removeAll { now.timeIntervalSince($0.sentAt) > Self.patience }
        notices += late.map { notice(for: $0.request) }
        save()
    }

    func dismiss(_ notice: Notice) {
        notices.removeAll { $0.id == notice.id }
        save()
    }

    private func notice(for request: WatchHealthRequest) -> Notice {
        let kind: Notice.Kind = if case .retime = request.action { .notMoved } else { .stayed }
        return Notice(id: request.id, kind: kind, day: request.start)
    }

    private func save() {
        guard let defaults, let data = try? JSONEncoder().encode(Stored(pending: pending, notices: notices)) else { return }
        defaults.set(data, forKey: Self.key)
    }

    /// «El entrenamiento del reloj del 22 nov se quedó en Salud. Bórralo en la app Salud.»
    static func line(_ notice: Notice) -> String {
        let day = notice.day.formatted(.dateTime.day().month(.abbreviated))
        return switch notice.kind {
        case .stayed: String(localized: "El entrenamiento del reloj del \(day) se quedó en Salud. Bórralo en la app Salud.",
                             comment: "BS2: el reloj no pudo borrar su entrenamiento de Salud")
        case .notMoved: String(localized: "La hora del entrenamiento del reloj del \(day) no cambió en Salud.",
                               comment: "BS2: el reloj no pudo mover su entrenamiento de Salud a la hora nueva")
        }
    }
}

/// El archivo se publica antes de borrar en SwiftData. Un cierre entre ambos pasos deja la fila
/// original en disco, y en ese caso jamás se ejecuta el borrado de Salud.
@MainActor @Observable
final class HealthDeletionQueue {
    static let shared = HealthDeletionQueue(file: URL.applicationSupportDirectory.appendingPathComponent("cenit-health-deletes.json"))

    struct Item: Codable {
        let session: PersistentIdentifier
        let id: UUID
        let start: Date
        let end: Date
    }

    private let file: URL?
    private var items: [Item] = []
    private var running: Set<UUID> = []
    private(set) var failed = false
    private var unreadable = false

    init(file: URL?) {
        self.file = file
        load()
    }

    /// Si el archivo está protegido o no se pudo leer, nunca sobrescribirlo con una cola vacía.
    private func load() {
        guard let file else { return }
        do {
            items = try JSONDecoder().decode([Item].self, from: Data(contentsOf: file))
            unreadable = false
        } catch CocoaError.fileReadNoSuchFile {
            unreadable = false
        } catch {
            unreadable = true
            failed = true
            SaveProblems.current.report(error, target: nil, origin: #fileID)
        }
    }

    /// Ni un fallo al leer ni una referencia de otra sesión permiten borrar en Salud.
    static func isExclusive(_ id: UUID, to workout: Workout?, in context: ModelContext) -> Bool {
        guard let references = try? references(to: id, in: context) else { return false }
        guard let workout else { return references.isEmpty }
        return references == [workout.persistentModelID]
    }

    private static func references(to id: UUID, in context: ModelContext) throws -> [PersistentIdentifier] {
        // No traer las fotos de meses de sesiones. Comparar como UUID admite también las letras en minúsculas.
        var linked = FetchDescriptor<Workout>(predicate: #Predicate { $0.healthWorkoutID != nil })
        linked.propertiesToFetch = [\.healthWorkoutID]
        return try context.fetch(linked).compactMap {
            $0.healthWorkoutID.flatMap(UUID.init(uuidString:)) == id ? $0.persistentModelID : nil
        }
    }

    func enqueue(_ item: Item) -> Bool {
        if unreadable { load() }
        guard !unreadable, !items.contains(where: { $0.id == item.id }) else { return false }
        return persist(items + [item])
    }

    func cancel(_ id: UUID) {
        _ = persist(items.filter { $0.id != id })
    }

    private func persist(_ next: [Item]) -> Bool {
        do {
            if let file {
                try JSONEncoder().encode(next).write(to: file, options: [.atomic, .completeFileProtection])
            }
            items = next
            if items.isEmpty { failed = false }
            return true
        } catch {
            SaveProblems.current.report(error, target: nil, origin: #fileID)
            return false
        }
    }

    /// Un almacén restaurado o de demostración no puede autorizar una operación del anterior.
    private func sameStore(_ item: Item, in context: ModelContext) -> Bool {
        guard let store = item.session.storeIdentifier else { return false }
        if #available(iOS 27, macOS 27, *) {
            return context.container.configurationName(forStoreIdentifier: store) != nil
        }
        // En iOS 26 el catálogo y las sesiones comparten el único almacén.
        var exercises = FetchDescriptor<Exercise>()
        exercises.fetchLimit = 1
        return (try? context.fetchIdentifiers(exercises).first?.storeIdentifier) == store
    }

    func retry(in context: ModelContext, health: any HealthSource, watch: (any WatchHealthChannel)? = WatchLink.shared,
               requests: WatchHealthRequests = .shared) async {
        if unreadable { load() }
        for item in items {
            let id = item.id
            guard items.contains(where: { $0.id == id }), sameStore(item, in: context), running.insert(id).inserted else { continue }
            defer { running.remove(id) }
            let range = HealthWorkoutRange(start: item.start, end: item.end, activeDuration: item.end.timeIntervalSince(item.start))
            let owner = await health.owner(of: id, range: range)
            guard safe(item, in: context) else { continue }
            switch owner {
            case .cenit(id):
                if await health.removeWorkout(id, range: range) { cancel(id) }
                else { failed = true }
            case .cenitWatch(let info) where info.id == id:
                guard let watch, watch.canAskWatch else { failed = true; continue }
                // La cola del reloj conserva el pendiente y el aviso hasta que llega la respuesta.
                if !requests.pending.contains(where: { $0.request.workoutUUID == id && $0.request.action == .delete }) {
                    requests.ask(WatchHealthRequest(workoutUUID: id, start: info.start, end: info.end, action: .delete), via: watch)
                }
                cancel(id)
            default:
                failed = true
            }
        }
    }

    private func safe(_ item: Item, in context: ModelContext) -> Bool {
        let fresh = ModelContext(context.container)
        let session = item.session
        let original = FetchDescriptor<Workout>(predicate: #Predicate { $0.persistentModelID == session })
        guard let count = try? fresh.fetchCount(original),
              let saved = try? Self.references(to: item.id, in: fresh),
              let current = try? Self.references(to: item.id, in: context) else { failed = true; return false }
        guard count == 0, saved.isEmpty, current.isEmpty else {
            // Quedó la sesión original o se volvió a ligar el entrenamiento. La autorización caducó.
            cancel(item.id)
            return false
        }
        return true
    }
}
