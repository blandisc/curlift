import Foundation

// Estancamiento de un ejercicio. La regla es determinista y vive aquí; el modelo del teléfono solo redacta la sugerencia
// (`CenitInsights`). Nunca cambia pesos ni reglas.

/// Un ejercicio que lleva varias sesiones sin mejorar.
public struct Stagnation: Hashable, Sendable {
    /// Sesiones seguidas sin mejora (3 o más).
    public var sessions: Int
    /// Cuándo fue la última mejora.
    public var lastImprovement: Date
    /// La mejor serie de esa última mejora (lo que hay que superar).
    public var best: SetPerformance
    /// El e1RM más alto hasta hoy (sin RPE), en kilos.
    public var oneRepMax: Double
    /// La mejor serie de la última sesión.
    public var lastTop: SetPerformance
}

/// La regla: **3 sesiones seguidas y 3 semanas sin subir el e1RM ni las reps al mismo peso, y sin que cueste menos.**
///
/// Cada sesión se compara con lo mejor de todas las anteriores:
/// - mejora si su e1RM (promedio ponderado, sin RPE, para que un RPE distinto no lo mueva) pasa el mejor de antes por más
///   de `tolerance` (0.5 %), o
/// - si en algún peso que ya se había hecho logra más reps que nunca en ese peso, o
/// - si lo mismo cuesta menos: el e1RM con esfuerzo registrado, en promedio de `effortWindow` sesiones, pasa el mejor
///   promedio de antes. Con saltos grandes de peso es el único progreso que se ve.
///
/// Si las últimas N sesiones no mejoran y ya pasaron `minimumDays` (21) desde la mejora, está estancado.
/// Tampoco lo está si la última vez sobraron 3 reps o más (`tooEasy`): el peso es ligero. Con solo 3
/// sesiones avisaba en falso 28, 19 y 57 % de las veces a quien sí progresaba (docs/motor/banco.md): los pesos van a
/// saltos y entre uno y otro pasan semanas. Hace falta al menos una sesión antes de esas N (la referencia).
/// Las sesiones sin series con peso y reps no cuentan.
public enum StagnationRule {
    public static let sessions = 3
    public static let tolerance = 0.005
    public static let minimumDays = 21
    static let effortWindow = 3
    /// Reps en reserva con las que la última sesión salió fácil: el peso es ligero, no hay estancamiento.
    static let tooEasy = 3.0

    public static func detect(_ logs: [ExerciseSessionLog], sessions required: Int = sessions,
                              minimumDays: Int = minimumDays, tolerance: Double = tolerance) -> Stagnation? {
        let ordered = logs.filter { !$0.valid.isEmpty }.sorted { $0.date < $1.date }
        guard ordered.count > required else { return nil }
        var bestOneRepMax = 0.0
        var bestRepsAt: [Double: Int] = [:]
        var lastImprovement: ExerciseSessionLog?
        var sinceImprovement = 0
        // La última mejora de cualquier tipo: una marca o que lo mismo cueste menos.
        var lastProgress = ordered[0].date
        var efforts: [Double] = []
        var bestEffort = 0.0
        for session in ordered {
            let sets = session.valid.map { EffortSet(weight: $0.weight, reps: $0.reps) }
            let oneRepMax = OneRepMax.estimate(sets: sets)?.central ?? 0
            let moreReps = sets.contains { set in
                bestRepsAt[key(set.weight)].map { set.reps > $0 } ?? false
            }
            let improved = lastImprovement == nil || oneRepMax > bestOneRepMax * (1 + tolerance) || moreReps
            var easier = false
            if let effort = effortOneRepMax(session) {
                efforts.append(effort)
                if efforts.count >= effortWindow {
                    let mean = efforts.suffix(effortWindow).reduce(0, +) / Double(effortWindow)
                    easier = bestEffort > 0 && mean > bestEffort
                    if easier || bestEffort == 0 { bestEffort = mean }
                }
            }
            if improved { lastImprovement = session }
            if improved || easier {
                lastProgress = session.date
                sinceImprovement = 0
            } else {
                sinceImprovement += 1
            }
            bestOneRepMax = max(bestOneRepMax, oneRepMax)
            for set in sets { bestRepsAt[key(set.weight)] = max(bestRepsAt[key(set.weight)] ?? 0, set.reps) }
        }
        guard sinceImprovement >= required, let latest = ordered.last?.date,
              latest.timeIntervalSince(lastProgress) >= Double(minimumDays) * 86_400, let reference = lastImprovement, let referenceTop = reference.top,
              let lastTop = ordered.last?.top else { return nil }
        // Si la última vez sobró tanto, no está estancado: el peso le queda ligero.
        let rpes = ordered.last?.valid.compactMap(\.rpe) ?? []
        if !rpes.isEmpty, rpes.reduce(0, +) / Double(rpes.count) <= 10 - tooEasy { return nil }
        return Stagnation(sessions: sinceImprovement, lastImprovement: lastProgress,
                          best: SetPerformance(weight: referenceTop.weight, reps: referenceTop.reps), oneRepMax: bestOneRepMax,
                          lastTop: SetPerformance(weight: lastTop.weight, reps: lastTop.reps))
    }

    /// e1RM de la sesión con el esfuerzo registrado, en promedio de sus series. Nil sin esfuerzo.
    private static func effortOneRepMax(_ session: ExerciseSessionLog) -> Double? {
        let values = session.valid.compactMap { set in set.rpe.map { OneRepMax.value(.rts, weight: set.weight, reps: set.reps, rpe: $0) } }
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    /// El peso como clave (centésimas de kilo, sin ruido de punto flotante: 61.23496995 y 61.235 son el mismo).
    private static func key(_ weight: Double) -> Double { (weight * 100).rounded() / 100 }
}
