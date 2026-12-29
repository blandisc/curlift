import Foundation
import SwiftData
import CenitCore

/// Los entrenamientos que quedaron sin terminar (`endedAt == nil`): la app se cerró a media sesión, el iPhone se quedó sin
/// batería o la sesión cruzó la medianoche.
///
/// - Al abrir la app se retoma el más reciente si su última serie (o su inicio) fue hace menos de `resumeWindow`, aunque
///   sea de ayer: una sesión que empezó a las 23:30 sigue a las 00:10.
/// - Los que lleva el reloj sin iPhone (llegan por la cola sin la sesión) no se tocan mientras se muevan.
/// - Los demás se cierran guardando lo hecho: terminan a la hora de su última serie y quedan como "terminado antes", así
///   cuentan para el historial, la progresión y los récords, y `HealthBackfill` los sube a Salud. Los que no tienen
///   ninguna serie se borran (no cuentan para la semana, Constancia ni Salud).
@MainActor
enum OpenWorkouts {
    /// Hasta cuánto después de la última serie se retoma una sesión abierta.
    static let resumeWindow: TimeInterval = 12 * 3_600

    /// Lo último que pasó en el entrenamiento: su última serie o, sin series, su inicio.
    static func lastActivity(of workout: Workout) -> Date {
        max(workout.startedAt, (workout.sets ?? []).map(\.completedAt).max() ?? workout.startedAt)
    }

    /// Todos los entrenamientos sin terminar, del más nuevo al más viejo.
    static func all(in context: ModelContext) -> [Workout] {
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil },
                                                  sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    /// El que se puede retomar ahora (sin tocar nada): el más reciente, si es reciente.
    static func resumable(in context: ModelContext, now: Date) -> Workout? {
        guard let newest = all(in: context).first, isRecent(newest, now: now) else { return nil }
        return newest
    }

    static func isRecent(_ workout: Workout, now: Date) -> Bool {
        now.timeIntervalSince(lastActivity(of: workout)) < resumeWindow && workout.session != nil
    }

    /// Al abrir la app: cierra los viejos y devuelve el que se retoma (o nil).
    @discardableResult
    static func sweep(in context: ModelContext, now: Date) -> Workout? {
        var resume: Workout?
        for workout in all(in: context) {
            if resume == nil, isRecent(workout, now: now) {
                resume = workout
            } else if isWatchInProgress(workout, now: now) {
                // El reloj la lleva solo y sigue entrenando; su fin llega por la cola con su hora.
                continue
            } else {
                close(workout, in: context)
            }
        }
        context.saveOrReport()
        return resume
    }

    /// Un entrenamiento que el reloj lleva sin iPhone (llegó por la cola, sin la sesión del iPhone) y que se movió hace
    /// menos de `resumeWindow`. No se cierra al abrir la app: lo cierra el fin del reloj.
    static func isWatchInProgress(_ workout: Workout, now: Date) -> Bool {
        workout.sessionData == nil && !(workout.sets ?? []).isEmpty
            && now.timeIntervalSince(lastActivity(of: workout)) < resumeWindow
    }

    /// Cierra un entrenamiento abierto guardando lo hecho; sin series, lo borra.
    static func close(_ workout: Workout, in context: ModelContext) {
        // Un drop a medias vive solo en la sesión: se cierra con sus tramos y se guarda como serie, para que cuente.
        if let open = workout.session?.inProgress, var session = workout.session {
            session.finishCurrentDrop()
            if let log = session.log(open.ref) { SessionStore(context: context, resuming: workout).record(log, target: session.spec(open.ref), session: session) }
        }
        guard let sets = workout.sets, !sets.isEmpty else {
            context.delete(workout)
            return
        }
        let end = lastActivity(of: workout)
        if var session = workout.session {
            session.finish(at: end)
            workout.sessionData = try? JSONEncoder().encode(session)
        }
        workout.endedAt = end
        workout.endedEarly = true
        if workout.programTag != nil { _ = ProgramStore.closeCycles(context: context, now: end) }
    }
}
