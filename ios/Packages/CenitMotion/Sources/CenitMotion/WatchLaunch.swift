import Foundation

/// «Empezar» en el iPhone llama al reloj, y nunca se queda callado. Bloqueado, sin batería, lejos o sin Cénit: el
/// entrenamiento ya corre en el iPhone y la sesión dice qué pasó con el reloj.
public enum WatchLaunch {
    /// Cuánto se espera al reloj antes de decir que no contesta (abrir Cénit en frío tarda varios segundos).
    public static let patience: TimeInterval = 20
    /// Recién abierta la app, el sistema puede tardar en saber si Cénit está en el reloj.
    public static let settle: TimeInterval = 3

    public enum Step: Hashable, Sendable {
        /// Todavía no se sabe: se vuelve a preguntar en un momento.
        case wait
        /// Ya se puede llamar al reloj, y no se ha hecho.
        case wake
        case answered, unanswered, notInstalled
        /// No hay reloj emparejado: no hay nada que decir.
        case noWatch

        /// Ya no hay que seguir preguntando.
        public var isFinal: Bool { self != .wait && self != .wake }
    }

    /// Lo que se sabe del reloj en este momento.
    public struct Facts: Hashable, Sendable {
        /// El enlace con el reloj ya despertó. Antes de eso, «sin reloj» y «sin Cénit» no son de fiar.
        public var linkIsReady: Bool
        public var isPaired: Bool
        public var isInstalled: Bool
        /// Ya se le pidió al sistema abrir Cénit en el reloj.
        public var wasCalled: Bool
        /// El sistema dijo que no pudo abrirla.
        public var wasRefused: Bool
        /// Su entrenamiento ya está reflejado, o llegó un mensaje suyo.
        public var hasAnswered: Bool

        public init(linkIsReady: Bool, isPaired: Bool, isInstalled: Bool, wasCalled: Bool = false, wasRefused: Bool = false,
                    hasAnswered: Bool = false) {
            self.linkIsReady = linkIsReady
            self.isPaired = isPaired
            self.isInstalled = isInstalled
            self.wasCalled = wasCalled
            self.wasRefused = wasRefused
            self.hasAnswered = hasAnswered
        }
    }

    public static func step(_ facts: Facts, elapsed: TimeInterval) -> Step {
        if facts.hasAnswered { return .answered }
        guard facts.linkIsReady else { return elapsed < patience ? .wait : .noWatch }
        guard facts.isPaired else { return elapsed < settle ? .wait : .noWatch }
        guard facts.isInstalled else { return elapsed < settle ? .wait : .notInstalled }
        guard facts.wasCalled else { return .wake }
        return facts.wasRefused || elapsed >= patience ? .unanswered : .wait
    }
}
