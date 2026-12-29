import Foundation

/// Borrar o mover en Salud el entrenamiento que guardó el reloj.
///
/// HealthKit solo deja borrar lo que guardó la misma app (`HKHealthStore.delete`, `deleteObjects`: «Your app can delete
/// only those objects that it has previously saved»), y para Salud la app del reloj es otra fuente
/// (`com.cenit.app.watchkitapp`). Por eso el iPhone se lo pide al reloj por la cola garantizada de WatchConnectivity
/// (`transferUserInfo`, llega aunque el reloj esté lejos o la app cerrada) y el reloj, que es la fuente, lo hace y contesta.
public struct WatchHealthRequest: Codable, Hashable, Sendable, Identifiable {
    public enum Action: Codable, Hashable, Sendable {
        /// Borrar el entrenamiento con su pulso y sus calorías.
        case delete
        /// Moverlo a otra hora (Editar → Hora): el reloj guarda uno igual a la hora nueva y quita el de antes.
        case retime(start: Date, end: Date)
    }

    public var id: UUID
    /// El `HKWorkout.uuid`.
    public var workoutUUID: UUID
    /// Dónde estaba (para buscarlo y para decirlo si no se pudo).
    public var start: Date
    public var end: Date
    public var action: Action

    public init(id: UUID = UUID(), workoutUUID: UUID, start: Date, end: Date, action: Action) {
        self.id = id
        self.workoutUUID = workoutUUID
        self.start = start
        self.end = end
        self.action = action
    }
}

/// Lo que contesta el reloj.
public struct WatchHealthResult: Codable, Hashable, Sendable {
    public enum Outcome: Codable, Hashable, Sendable {
        case deleted
        /// Se movió: el entrenamiento nuevo.
        case retimed(UUID)
        /// Ya no estaba (se borró en la app Salud): no queda nada que hacer.
        case notFound
        /// No es de Cénit o no es de fuerza: no se toca.
        case refused
        /// Salud no dejó (sin permiso, un error).
        case failed
    }

    public var requestID: UUID
    public var workoutUUID: UUID
    public var outcome: Outcome

    public init(requestID: UUID, workoutUUID: UUID, outcome: Outcome) {
        self.requestID = requestID
        self.workoutUUID = workoutUUID
        self.outcome = outcome
    }

    /// Se hizo lo que se pidió (o ya no había nada que hacer).
    public var isDone: Bool {
        switch outcome {
        case .deleted, .retimed, .notFound: true
        case .refused, .failed: false
        }
    }
}

/// Lo que el reloj acepta tocar: solo entrenamientos de fuerza que guardó él mismo. Nunca uno de Entreno de Apple ni de
/// otra app, aunque el iPhone lo pida.
public enum WatchHealthPolicy {
    public static func mayTouch(sourceBundle: String, ownBundle: String?, isStrength: Bool) -> Bool {
        guard let ownBundle, !ownBundle.isEmpty else { return false }
        return sourceBundle == ownBundle && isStrength
    }

    /// Una pausa o un regreso del entrenamiento de Salud (`HKWorkoutEvent` `.pause` / `.resume`).
    public struct PauseEvent: Hashable, Sendable {
        public enum Kind: Hashable, Sendable { case pause, resume }
        public var kind: Kind
        public var date: Date

        public init(_ kind: Kind, at date: Date) {
            self.kind = kind
            self.date = date
        }
    }

    /// Mover el entrenamiento a otra hora: sus pausas se recorren con el inicio (de `originalStart` a `start`) y se quedan
    /// solo las que caen dentro del rango nuevo, en orden y alternadas (pausa, regreso, pausa…). Un regreso sin su pausa
    /// se quita; una pausa que se queda abierta al final se cierra con un regreso en `end`.
    public static func retimedPauses(_ events: [PauseEvent], from originalStart: Date, start: Date, end: Date) -> [PauseEvent] {
        let shift = start.timeIntervalSince(originalStart)
        var result: [PauseEvent] = []
        for event in events.sorted(by: { $0.date < $1.date }) {
            let date = event.date.addingTimeInterval(shift)
            guard date >= start, date <= end else { continue }
            let expected: PauseEvent.Kind = result.last?.kind == .pause ? .resume : .pause
            guard event.kind == expected else { continue }
            result.append(PauseEvent(event.kind, at: date))
        }
        if result.last?.kind == .pause { result.append(PauseEvent(.resume, at: end)) }
        return result
    }

    /// El esfuerzo (1 a 10) que se vuelve a ligar al entrenamiento movido: el último que tenía ligado, uno solo (si tenía
    /// varios no se duplican). Nil si no tenía.
    public static func effortToCarry(_ scores: [(value: Double, date: Date)]) -> Int? {
        guard let last = scores.max(by: { $0.date < $1.date }) else { return nil }
        return min(10, max(1, Int(last.value.rounded())))
    }
}
