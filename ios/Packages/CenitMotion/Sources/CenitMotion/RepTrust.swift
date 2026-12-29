import Foundation

/// Lo que el reloj aprende de ti por ejercicio: cuántas veces confirmaste o corregiste sus reps.
///
/// Una sola regla (medida en `contador85/confianza_app.py`): cada ejercicio empieza callado y comparando.
/// - Se prende con `minimumToPropose` series comparadas y a lo más `maxMissesToTurnOn` falla en las últimas `window`.
/// - Ya prendido, se apaga al llegar a `missesToTurnOff` fallas en las últimas `window`; callado sigue comparando y puede
///   volver.
/// - Si en las últimas `window` no corregiste ninguna, confía más: "¿Fueron N reps?" se confirma solo en `fastConfirm`.
/// - La serie en la que el contador duda no se compara.
public struct RepTrust: Codable, Hashable, Sendable {
    /// Cuántas revisiones se miran.
    public static let window = 10
    /// Desde cuántas series comparadas se anima a decir su número.
    public static let minimumToPropose = 5
    /// Cuántas fallas se le perdonan para prenderse.
    public static let maxMissesToTurnOn = 1
    /// Con cuántas fallas se apaga.
    public static let missesToTurnOff = 4
    /// Con confianza ganada, "Sí" llega solo en estos segundos (en vez de 8).
    public static let fastConfirm: TimeInterval = 3

    /// Por ejercicio del catálogo: lo último primero, `true` si se corrigió.
    public private(set) var history: [String: [Bool]] = [:]
    /// Los ejercicios en los que ya se ganó decirlo. Se guarda porque el historial recortado no alcanza para saberlo.
    private var on: Set<String> = []

    public init() {}

    private enum CodingKeys: String, CodingKey { case history, on }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let saved = try container.decode([String: [Bool]].self, forKey: .history)
        if let on = try container.decodeIfPresent(Set<String>.self, forKey: .on) {
            history = saved
            self.on = on
        } else {
            // Lo guardado antes de esta regla: se repasa en el orden en que pasó.
            for (key, reviews) in saved {
                for corrected in reviews.reversed() { record(exerciseKey: key, corrected: corrected) }
            }
        }
    }

    public enum Level: String, Hashable, Sendable {
        /// Aún no hay suficientes revisiones, o ya se dice y a veces lo corriges.
        case learning
        /// Nunca lo corriges: confirma más rápido.
        case trusted
        /// Ya tuvo sus series y no se ha ganado decirlo: aquí se calla.
        case off
    }

    public func level(for exerciseKey: String?) -> Level {
        guard let exerciseKey, let reviews = history[exerciseKey], reviews.count >= Self.minimumToPropose else { return .learning }
        guard on.contains(exerciseKey) else { return .off }
        return reviews.count >= Self.window && !reviews.prefix(Self.window).contains(true) ? .trusted : .learning
    }

    /// Una revisión de reps que contó el reloj (las que no contó no enseñan nada).
    public mutating func record(exerciseKey: String?, corrected: Bool) {
        guard let exerciseKey else { return }
        var reviews = history[exerciseKey] ?? []
        reviews.insert(corrected, at: 0)
        reviews = Array(reviews.prefix(Self.window * 2))
        history[exerciseKey] = reviews
        let misses = reviews.prefix(Self.window).filter { $0 }.count
        if on.contains(exerciseKey) {
            if misses >= Self.missesToTurnOff { on.remove(exerciseKey) }
        } else if reviews.count >= Self.minimumToPropose, misses <= Self.maxMissesToTurnOn {
            on.insert(exerciseKey)
        }
    }

    /// Ya acertó lo suficiente en este ejercicio para enseñar lo que contó. Mientras no, compara callado.
    public func proposes(for exerciseKey: String?) -> Bool { exerciseKey.map(on.contains) ?? false }

    /// Los segundos para confirmar solo.
    public func autoConfirm(for exerciseKey: String?) -> TimeInterval {
        level(for: exerciseKey) == .trusted ? Self.fastConfirm : RepsPrompt.autoConfirm
    }

    // MARK: Guardar

    /// La confianza es de un contador: los aciertos del de antes no dicen nada del nuevo. El primero conserva su clave.
    public static func storageKey(counter version: Int = RepCounter.version) -> String {
        version <= 1 ? "cenit.reloj.confianza" : "cenit.reloj.confianza.v\(version)"
    }

    public static func load(_ defaults: UserDefaults = .standard, counter version: Int = RepCounter.version) -> RepTrust {
        guard let data = defaults.data(forKey: storageKey(counter: version)),
              let trust = try? WatchJSON.decoder().decode(RepTrust.self, from: data) else { return RepTrust() }
        return trust
    }

    public func store(_ defaults: UserDefaults = .standard, counter version: Int = RepCounter.version) {
        if let data = try? WatchJSON.encoder().encode(self) { defaults.set(data, forKey: Self.storageKey(counter: version)) }
    }
}
