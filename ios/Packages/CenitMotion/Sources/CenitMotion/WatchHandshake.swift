import Foundation

/// Al empezar en el iPhone, el reloj es su espejo: pide el estado hasta tener qué dibujar. Una sola petición se perdía si el
/// iPhone todavía no tenía lista la sesión reflejada; ahora se repite seguido al principio y, si el iPhone no contesta en un
/// rato, el reloj lo dice sin fingir.
public enum WatchHandshake {
    /// Cada cuánto se vuelve a pedir el estado al principio.
    public static let fastInterval: TimeInterval = 2
    /// Cuánto se espera antes de decir «Sin conexión al iPhone» y ofrecer «Seguir en el reloj». «Conectando» no tiene botones:
    /// con 30 s parecía trabada.
    public static let patience: TimeInterval = 5
    /// Hasta cuándo se pide seguido.
    public static let fastPeriod: TimeInterval = 30
    /// Después se sigue pidiendo, más despacio, por si el iPhone vuelve.
    public static let slowInterval: TimeInterval = 10
    /// Un estado que llegó antes de que el reloj abriera su entrenamiento sirve si es de hace menos de esto.
    public static let earlyStateMaxAge: TimeInterval = 60

    /// Cuánto esperar para volver a pedir el estado. Nil: ya hay pantalla, no se pide más.
    public static func nextRequest(elapsed: TimeInterval, hasDisplay: Bool) -> TimeInterval? {
        guard !hasDisplay else { return nil }
        return elapsed < fastPeriod ? fastInterval : slowInterval
    }

    /// El iPhone no contestó a tiempo: el reloj dice que no hay conexión en lugar de «Conectando».
    public static func isSilent(elapsed: TimeInterval, hasDisplay: Bool) -> Bool {
        !hasDisplay && elapsed >= patience
    }

    /// Un estado que llegó con el reloj todavía sin entrenamiento se usa al empezar si es reciente.
    public static func usesEarlyState(receivedAt: Date, startedAt: Date) -> Bool {
        let age = startedAt.timeIntervalSince(receivedAt)
        return age >= 0 && age <= earlyStateMaxAge
    }
}
