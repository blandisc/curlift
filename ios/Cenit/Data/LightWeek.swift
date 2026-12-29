import Foundation
import CenitCore

/// SL: la semana ligera de un ejercicio estancado. Siete días con 10 % menos de peso y una serie menos; al acabar, el peso
/// regresa solo. Lo hecho en esos días no cuenta para subir ni para decir que te estancaste.
///
/// Es para quien entrena con sus rutinas: un programa ya trae sus descargas.
struct LightWeek: Codable, Hashable, Sendable {
    var exerciseKey: String
    var start: Date
    var end: Date

    /// Fracción del peso y series que se quitan.
    static let weightFraction = 0.9
    static let days = 7
    static let defaultsKey = "cenit.semanaLigera"

    func contains(_ date: Date) -> Bool { date >= start && date < end }

    static func stored(_ defaults: UserDefaults = .standard) -> [LightWeek] {
        defaults.data(forKey: defaultsKey).flatMap { try? JSONDecoder().decode([LightWeek].self, from: $0) } ?? []
    }

    /// Restaurar un respaldo las reemplaza; borrar todo deja la lista vacía.
    static func replaceAll(_ weeks: [LightWeek], defaults: UserDefaults = .standard) {
        if weeks.isEmpty { defaults.removeObject(forKey: defaultsKey) } else { store(weeks, defaults) }
    }

    private static func store(_ weeks: [LightWeek], _ defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(weeks) { defaults.set(data, forKey: defaultsKey) }
    }

    /// Empieza hoy.
    static func begin(_ key: String, now: Date, defaults: UserDefaults = .standard) {
        let calendar = WeekPlan.calendar
        let start = calendar.startOfDay(for: now)
        guard active(key, now: now, defaults: defaults) == nil, let end = calendar.date(byAdding: .day, value: days, to: start) else { return }
        store(stored(defaults) + [LightWeek(exerciseKey: key, start: start, end: end)], defaults)
    }

    /// Quitarla hoy: si aún no entrenaste con ella se borra; si ya, termina aquí y lo ligero sigue sin contar.
    static func cancel(_ key: String, now: Date, trained: Bool, defaults: UserDefaults = .standard) {
        store(stored(defaults).compactMap { week in
            guard week.exerciseKey == key, week.contains(now) else { return week }
            guard trained else { return nil }
            var ended = week
            ended.end = now
            return ended
        }, defaults)
    }

    static func active(_ key: String, now: Date, defaults: UserDefaults = .standard) -> LightWeek? {
        stored(defaults).first { $0.exerciseKey == key && $0.contains(now) }
    }

    /// El peso ligero, a lo que existe en tu equipo.
    static func weight(from weight: Double, equipment: LoadEquipment) -> Double {
        equipment.rounded(Progression.lighter(weight, by: 1 - weightFraction))
    }

    /// Las series ligeras: una menos de trabajo (nunca menos de una) y menos peso; el calentamiento y el tiempo, igual.
    @MainActor
    static func lighten(_ sets: [SetSpec], equipment: LoadEquipment) -> [SetSpec] {
        let warmups = sets.filter { !$0.kind.isWorking }
        let working = sets.filter { $0.kind.isWorking }
        return warmups + working.prefix(max(1, working.count - 1)).map { spec in
            var lighter = spec
            if !spec.kind.isTimed {
                Planner.setWeight(&lighter, weight(from: spec.weight, equipment: equipment), equipment: equipment)
            }
            return lighter
        }
    }
}
