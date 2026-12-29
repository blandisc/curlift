import Foundation

/// "Calentamiento sugerido" (Plan de hoy): series de aproximación para los ejercicios pesados que no traen calentamiento.
///
/// Regla determinista (se pide una "calculadora de calentamiento que escala al primer set de trabajo" y no fija
/// porcentajes; estos son los de la práctica común)
/// - Pesado = con barra, no es peso corporal y la primera serie de trabajo pesa al menos el doble de la barra.
/// - Con barra, el peso que se anota son los discos: los porcentajes se sacan del total (discos + barra) y se regresan a
/// discos; 0 es la barra sola.
/// - El primer ejercicio pesado de la sesión: 40 % × 8, 60 % × 5 y 80 % × 3 del peso de trabajo.
/// - Los siguientes (el cuerpo ya está caliente): 60 % × 5 y 80 % × 3.
/// - Cada peso se redondea a lo que existe; nunca baja de la barra sola ni llega al peso de trabajo, y dos series con el
///   mismo peso se quedan en una (la primera).
/// Las series salen como `SetKind.warmup`: no cuentan como series de trabajo, ni para volumen, progreso o récords.
public enum WarmupPlanner {
    /// Una serie de aproximación: fracción del peso de trabajo y reps.
    public struct Step: Hashable, Sendable {
        public var fraction: Double
        public var reps: Int

        public init(_ fraction: Double, reps: Int) {
            self.fraction = fraction
            self.reps = reps
        }
    }

    public static let firstLift: [Step] = [Step(0.4, reps: 8), Step(0.6, reps: 5), Step(0.8, reps: 3)]
    public static let laterLift: [Step] = [Step(0.6, reps: 5), Step(0.8, reps: 3)]

    /// Un ejercicio de la sesión, con lo que la regla necesita saber.
    public struct Candidate: Hashable, Sendable {
        public var id: String
        public var sets: [SetSpec]
        public var equipment: LoadEquipment
        public var isBodyweight: Bool

        public init(id: String, sets: [SetSpec], equipment: LoadEquipment, isBodyweight: Bool = false) {
            self.id = id
            self.sets = sets
            self.equipment = equipment
            self.isBodyweight = isBodyweight
        }
    }

    /// La barra del equipo, si es una barra.
    static func bar(_ equipment: LoadEquipment) -> Double? {
        if let bar = equipment.barWeight { return bar }
        return nil
    }

    /// Es pesado: con barra, sin peso corporal y la primera serie de trabajo pesa el doble de la barra o más.
    public static func isHeavy(_ candidate: Candidate) -> Bool {
        guard !candidate.isBodyweight, let bar = bar(candidate.equipment),
              let first = candidate.sets.first(where: { $0.kind.isWorking && !$0.kind.isTimed }) else { return false }
        return first.weight + bar >= bar * 2 - 1e-9
    }

    /// Las series de aproximación de un ejercicio, en orden. Vacío si ya trae calentamiento o no es pesado.
    public static func warmups(for candidate: Candidate, isFirstHeavy: Bool) -> [SetSpec] {
        guard !candidate.sets.contains(where: { $0.kind == .warmup }), isHeavy(candidate), let bar = bar(candidate.equipment),
              let work = candidate.sets.first(where: { $0.kind.isWorking && !$0.kind.isTimed }) else { return [] }
        var result: [SetSpec] = []
        for step in isFirstHeavy ? firstLift : laterLift {
            let weight = max(0, candidate.equipment.rounded((work.weight + bar) * step.fraction - bar))
            guard weight < work.weight - 1e-9, !result.contains(where: { abs($0.weight - weight) < 1e-9 }) else { continue }
            result.append(SetSpec(kind: .warmup, weight: weight, reps: step.reps, side: work.side))
        }
        return result
    }

    /// Para toda la sesión, en orden: el primer ejercicio pesado lleva la aproximación completa (aunque traiga su propio
    /// calentamiento, cuenta como el primero); los demás, la corta. Solo aparecen los que hay que agregar.
    public static func suggest(_ candidates: [Candidate]) -> [String: [SetSpec]] {
        var result: [String: [SetSpec]] = [:]
        var seenHeavy = false
        for candidate in candidates where isHeavy(candidate) {
            let sets = warmups(for: candidate, isFirstHeavy: !seenHeavy)
            seenHeavy = true
            if !sets.isEmpty { result[candidate.id] = sets }
        }
        return result
    }
}
