import Foundation
import CenitCore

/// Un peso o unas reps que la persona aceptó de Claude o ChatGPT en «Por revisar». La progresión calcula la próxima sesión
/// desde lo último que se hizo, así que sin esto lo aceptado se perdía: la tarjeta decía «Quedaría 102.5» y el jueves salían
/// 100. Manda hasta que se entrene ese ejercicio; de ahí la progresión sigue desde lo aceptado.
///
/// Se cancela sola: si la rutina ya no tiene justo esas series (se deshizo o se editó) deja de contar.
struct AcceptedLoad: Codable, Hashable, Sendable {
    var routineKey: String
    var exerciseKey: String
    /// Las series de la rutina como quedaron, con su calentamiento.
    var sets: [SetSpec]
    var date: Date

    static let defaultsKey = "cenit.pesoAceptado"

    /// La rutina sigue como se aceptó y ese ejercicio no se ha entrenado desde entonces.
    func holds(routine: String, exercise: String, specs: [SetSpec], lastTrained: Date?) -> Bool {
        routineKey == routine && exerciseKey == exercise && Self.same(sets, specs) && (lastTrained.map { $0 < date } ?? true)
    }

    /// Las mismas series: el peso, a medio gramo (lo guardado pasa por texto).
    static func same(_ a: [SetSpec], _ b: [SetSpec]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy {
            $0.kind == $1.kind && $0.side == $1.side && $0.reps == $1.reps && $0.seconds == $1.seconds && abs($0.weight - $1.weight) < 0.0006
        }
    }

    static func stored(_ defaults: UserDefaults = .standard) -> [AcceptedLoad] {
        defaults.data(forKey: defaultsKey).flatMap { try? JSONDecoder().decode([AcceptedLoad].self, from: $0) } ?? []
    }

    static func add(_ load: AcceptedLoad, defaults: UserDefaults = .standard) {
        store(stored(defaults).filter { $0.routineKey != load.routineKey || $0.exerciseKey != load.exerciseKey || !same($0.sets, load.sets) } + [load],
              defaults)
    }

    static func remove(_ load: AcceptedLoad, defaults: UserDefaults = .standard) {
        store(stored(defaults).filter { $0 != load }, defaults)
    }

    /// Borrar todo y restaurar un respaldo.
    static func removeAll(_ defaults: UserDefaults = .standard) { defaults.removeObject(forKey: defaultsKey) }

    /// Con diez propuestas a la semana como tope, cincuenta sobran; lo más viejo ya se entrenó.
    private static func store(_ loads: [AcceptedLoad], _ defaults: UserDefaults) {
        guard !loads.isEmpty else { return removeAll(defaults) }
        if let data = try? JSONEncoder().encode(Array(loads.suffix(50))) { defaults.set(data, forKey: defaultsKey) }
    }
}
