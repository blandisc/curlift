import Foundation

/// Que el reloj no se quede con un estado viejo: el iPhone le manda uno por cada cambio y, si uno no llega, insiste.
///
/// Antes se volvía a mandar «con el siguiente cambio». En el descanso no cambia nada: si se perdía justo el estado que lo
/// empezaba, el reloj seguía en la serie hasta que el descanso terminaba. Se nota más por pulso, que dura más.
///
/// Solo decide; quien manda es `WatchLink`.
public struct WatchStateDelivery: Sendable {
    /// El último estado que el reloj debe tener.
    public private(set) var latest: WatchSessionState?
    /// No llegó y nadie lo ha vuelto a mandar.
    public private(set) var isPending = false
    private var attempts = 0

    public init() {}

    /// Un estado nuevo. Devuelve si hay que mandarlo: uno igual al último no, salvo que aquel no haya llegado.
    public mutating func publish(_ state: WatchSessionState) -> Bool {
        guard state != latest || isPending else { return false }
        if state != latest { attempts = 0 }
        latest = state
        isPending = false
        return true
    }

    /// Todavía es lo que el reloj debe saber. Uno viejo que falla no se manda por otro camino: llegaría después del nuevo.
    public func isCurrent(_ state: WatchSessionState) -> Bool { state == latest }

    /// `state` no llegó. Devuelve en cuántos segundos volver a intentar; nil si ya hay otro más nuevo o ya se está esperando.
    public mutating func failed(_ state: WatchSessionState) -> TimeInterval? {
        guard isCurrent(state), !isPending else { return nil }
        isPending = true
        attempts += 1
        return min(Self.longestWait, Self.firstWait * pow(2, Double(min(attempts, 10) - 1)))
    }

    /// Llegó la hora de insistir (o el reloj volvió a estar al alcance): lo que hay que mandar, si algo falta.
    public mutating func retry() -> WatchSessionState? {
        guard isPending else { return nil }
        isPending = false
        return latest
    }

    /// Empieza o termina una sesión, o se conecta otro espejo: lo de antes ya no cuenta.
    public mutating func reset() { self = WatchStateDelivery() }

    static let firstWait: TimeInterval = 2
    static let longestWait: TimeInterval = 15
}
