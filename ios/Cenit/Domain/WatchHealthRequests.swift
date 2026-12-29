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
