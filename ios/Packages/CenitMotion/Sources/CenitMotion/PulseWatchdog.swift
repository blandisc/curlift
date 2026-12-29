import Foundation

/// El vigilante del pulso del reloj. Sin HealthKit: decide con fechas y estados, y se prueba solo.
///
/// - Una lectura vale como «ahora» hasta `staleAfter` (15 s; en un entrenamiento llega cada ~5 s). Después ya no se
///   enseña el último número como si fuera de ahora, ni decide un descanso por pulso.
/// - Si el entrenamiento de Salud quedó en pausa sin que la sesión esté en pausa (una pausa que no llegó al iPhone, un
///   «Seguir» perdido) más de 10 s, se reanuda: en pausa, Salud no mide el pulso.
/// - Si corre y no llega nada en 15 s, se le vuelve a pedir el pulso a la fuente, cada 15 s mientras siga callado.
/// - Sin entrenamiento de Salud (lo cerró watchOS u otra app), el pulso no está: se dice, no desaparece callado.
public struct PulseWatchdog: Hashable, Sendable {
    public static let staleAfter: TimeInterval = 15
    public static let retryEvery: TimeInterval = 15
    /// Una pausa de Salud que la sesión no tiene se espera este tanto antes de reanudarla: al tocar «Pausar» en el reloj,
    /// Salud se pausa antes de que el iPhone conteste con su pausa.
    public static let pauseGrace: TimeInterval = 10

    /// Lo que sabe el reloj del entrenamiento de Salud.
    public enum HealthSession: Hashable, Sendable {
        case running, paused, ended
    }

    /// Lo que hay que hacerle al entrenamiento de Salud.
    public enum Action: Hashable, Sendable {
        case none
        /// Estaba en pausa sin que la sesión lo esté: se reanuda.
        case resume
        /// Corre pero no manda pulso: se le vuelve a pedir.
        case requestAgain
    }

    /// Lo que se puede decir del pulso.
    public enum Status: Hashable, Sendable {
        /// Llegó una lectura hace menos de 15 s.
        case live
        /// Empezó hace poco y aún no llega la primera.
        case waiting
        /// La sesión está en pausa: no se mide (a propósito).
        case paused
        /// Corre y no llega nada desde hace más de 15 s.
        case stalled
        /// No hay entrenamiento de Salud: no hay pulso.
        case unavailable
    }

    public private(set) var startedAt: Date?
    public private(set) var lastSampleAt: Date?
    public private(set) var lastRetryAt: Date?
    public private(set) var pausedAloneSince: Date?

    public init() {}

    /// Empieza (o se retoma) un entrenamiento de Salud.
    public mutating func begin(at date: Date) {
        startedAt = date
        lastSampleAt = nil
        lastRetryAt = nil
        pausedAloneSince = nil
    }

    public mutating func stop() { self = PulseWatchdog() }

    public mutating func sample(at date: Date) {
        lastSampleAt = max(lastSampleAt ?? date, date)
        lastRetryAt = nil
    }

    /// La lectura vale si es de hace menos de 15 s.
    public func isFresh(at date: Date) -> Bool {
        guard let last = lastSampleAt else { return false }
        return date.timeIntervalSince(last) <= Self.staleAfter
    }

    public func status(at date: Date, session: HealthSession?, workoutPaused: Bool) -> Status {
        guard let session, session != .ended, startedAt != nil else { return .unavailable }
        if isFresh(at: date) { return .live }
        if workoutPaused { return .paused }
        let since = lastSampleAt ?? startedAt ?? date
        return date.timeIntervalSince(since) > Self.staleAfter ? .stalled : .waiting
    }

    /// Cada tic: qué hacer para que el pulso siga llegando.
    public mutating func check(at date: Date, session: HealthSession?, workoutPaused: Bool) -> Action {
        guard let session, session != .ended, startedAt != nil, !workoutPaused else {
            pausedAloneSince = nil
            return .none
        }
        if session == .paused {
            guard let since = pausedAloneSince else { pausedAloneSince = date; return .none }
            guard date.timeIntervalSince(since) >= Self.pauseGrace else { return .none }
            pausedAloneSince = nil
            return .resume
        }
        pausedAloneSince = nil
        guard status(at: date, session: session, workoutPaused: false) == .stalled else { return .none }
        if let retry = lastRetryAt, date.timeIntervalSince(retry) < Self.retryEvery { return .none }
        lastRetryAt = date
        return .requestAgain
    }

    /// El reloj manda el pulso por WatchConnectivity solo sin sesión reflejada (con ella, el iPhone lo lee de su propio
    /// `HKLiveWorkoutBuilder`), y como mucho uno cada 5 s.
    public static let relayEvery: TimeInterval = 5

    public static func shouldRelay(mirrored: Bool, lastRelayAt: Date?, at date: Date) -> Bool {
        guard !mirrored else { return false }
        guard let last = lastRelayAt else { return true }
        return date.timeIntervalSince(last) >= relayEvery
    }
}
