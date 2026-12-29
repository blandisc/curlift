import Foundation

/// El reloj frente a la sesión abierta. Es el único lugar que lo decide: la cajita del pulso solo lo lee.
public enum WatchLinkStatus: Hashable, Sendable, CaseIterable {
    /// Sin reloj, o contestó pero no manda pulso: no hay nada que decir.
    case none
    /// «Empezar» o «Reintentar» lo llamó y todavía no contesta.
    case calling
    /// Su entrenamiento está reflejado aquí: el pulso es suyo.
    case connected
    /// No contestó (bloqueado, sin batería, lejos). El entrenamiento sigue en el iPhone.
    case unanswered
    /// Se cortó a media rutina y sigue con su copia.
    case alone
    /// Su entrenamiento terminó sin que Cénit lo pidiera: otra app empezó el suyo, o watchOS lo cortó.
    case stopped
    /// Tocaste «Volver a medir»: Cénit se está abriendo en el reloj.
    case opening

    public enum Event: Hashable, Sendable, CaseIterable {
        /// Se le pidió al sistema abrir Cénit en el reloj.
        case called
        /// Llegó su entrenamiento reflejado.
        case mirrored
        /// Llegó un mensaje suyo sin su entrenamiento reflejado.
        case heard
        /// Se acabó la espera o el sistema no pudo abrirla.
        case gaveUp
        /// No hay a quién llamar: sin reloj, o sin Cénit en él.
        case nobody
        /// Se cortó su entrenamiento reflejado.
        case dropped
        /// Terminó su entrenamiento: ya no mide.
        case ended
        /// Se tocó «Volver a medir».
        case reopened
        /// Avisa que ya mide, aunque su entrenamiento reflejado no haya llegado.
        case measures
    }

    /// Solo entonces se ofrece «Reintentar» o «Volver a medir».
    public var canRetry: Bool { self == .unanswered || self == .stopped }

    public func after(_ event: Event) -> WatchLinkStatus {
        switch (event, self) {
        case (.mirrored, _): .connected
        // Con el entrenamiento reflejado, lo que quedaba de la llamada ya no cuenta.
        case (.called, .connected), (.gaveUp, .connected), (.nobody, .connected): .connected
        case (.called, _): .calling
        case (.gaveUp, .opening), (.gaveUp, .stopped): .stopped
        case (.gaveUp, _): .unanswered
        case (.nobody, _): .none
        // Contestó tarde: el aviso de que no contesta ya no es cierto.
        case (.heard, .calling), (.heard, .unanswered): .none
        case (.heard, _): self
        case (.dropped, .connected): .alone
        case (.dropped, _): self
        case (.ended, _): .stopped
        case (.reopened, .stopped): .opening
        case (.reopened, _): self
        case (.measures, .stopped), (.measures, .opening): .none
        case (.measures, _): self
        }
    }
}

extension WatchLaunch.Step {
    /// Lo que cada paso de la llamada le hace al estado del reloj. Esperar no lo cambia.
    public var event: WatchLinkStatus.Event? {
        switch self {
        case .wait: nil
        case .wake: .called
        case .answered: .heard
        case .unanswered: .gaveUp
        case .notInstalled, .noWatch: .nobody
        }
    }
}
