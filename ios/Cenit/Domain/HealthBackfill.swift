import Foundation
import SwiftData
import CenitCore

/// Compatibilidad con las altas manuales que guardaban la identidad fuera de la sesión.
extension Workout {
    private var manualKey: String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(persistentModelID) else { return nil }
        return "cenit.salud.manual." + data.base64EncodedString()
    }

    var legacyManualHealthID: UUID? {
        manualKey.flatMap { UserDefaults.standard.string(forKey: $0) }.flatMap(UUID.init(uuidString:))
    }

    func forgetManualHealthID() {
        if let manualKey { UserDefaults.standard.removeObject(forKey: manualKey) }
    }
}

/// Al abrir la app, lo que no llegó a Salud: si la app se cerró a la fuerza mientras el Fin leía Salud (o no había
/// permiso en ese momento), la sesión quedó terminada en Cénit pero sin `healthWorkoutID`. Aquí se vuelve a intentar.
///
/// - Solo sesiones hechas en la app (con su `WorkoutSession` guardada), terminadas en los últimos 14 días y sin el
///   entrenamiento de Salud ligado. Lo importado y lo sembrado no se manda.
/// - **Sin duplicar:** primero se lee Salud en su rango. Si Cénit ya lo había guardado (la app se cerró después de guardar
///   y antes de anotarlo), se liga ese; si el reloj u otra app lo registró, se liga a ese (`HealthDuplicates`); si no, se
///   guarda con su `HKMetadataKeySyncIdentifier`, que además hace que un segundo guardado reemplace al primero.
/// - El esfuerzo que eligió la persona va con él. Las cifras que faltaban en el entrenamiento (calorías, pulso) se completan.
@MainActor
enum HealthBackfill {
    static let window: TimeInterval = 14 * 86_400

    /// El plazo del reloj: con el Apple Watch midiendo, el iPhone no guarda su entrenamiento y espera el del reloj, que lo
    /// guarda al tocar "Guardar" (o solo, a los 10 minutos) y tarda en llegar al iPhone. Una sesión terminada hace menos de
    /// esto se deja esperando; pasado el plazo, si el del reloj nunca llegó (se apagó, se descartó, no sincronizó), se guarda
    /// el de Cénit. Si el del reloj llega después, `reconcile` se queda con el del reloj y quita el de Cénit.
    static let watchGrace: TimeInterval = 20 * 60

    /// Las sesiones que no llegaron a Salud, de la más vieja a la más nueva (las de menos de `watchGrace`, todavía no).
    static func pending(in context: ModelContext, now: Date) -> [Workout] {
        let since = now.addingTimeInterval(-window)
        let settled = now.addingTimeInterval(-watchGrace)
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil && $0.healthWorkoutID == nil },
                                                  sortBy: [SortDescriptor(\.startedAt)])
        return ((try? context.fetch(descriptor)) ?? []).filter { workout in
            guard let end = workout.endedAt, end >= since, end <= settled else { return false }
            return workout.sessionData != nil && workout.session?.recordsOnlyInCenit != true
        }
    }

    /// Cada espera a Salud deja tiempo para borrar la sesión desde el Historial.
    private static func isGone(_ workout: Workout) -> Bool { workout.isDeleted || workout.modelContext == nil }

    /// Reintenta y devuelve cuántas quedaron ligadas a Salud.
    @discardableResult
    static func run(context: ModelContext, health: any HealthSource, now: Date) async -> Int {
        switch health.connection {
        case .connected, .partial: break
        case .notConnected, .unavailable: return 0
        }
        let profileMass = (try? context.fetch(FetchDescriptor<UserProfile>()).first)?.bodyMassKilograms
        var linked = 0
        for workout in pending(in: context, now: now) {
            guard !isGone(workout), let session = workout.session, let end = workout.endedAt else { continue }
            var range = session.healthRange(end: end, bodyMassKilograms: profileMass)
            range.manualID = session.manualHealthID ?? workout.legacyManualHealthID
            let report = await health.report(for: range)
            guard !isGone(workout), workout.healthWorkoutID == nil else { continue }
            if let own = report.cenitWorkoutID, !HealthDeletionQueue.isExclusive(own, to: nil, in: context) { continue }
            let outcome: HealthSaveOutcome = if let own = report.cenitWorkoutID {
                // Cénit ya lo había guardado: se liga (y si el del reloj llegó después, se queda el del reloj).
                await health.update(after: .saved(own), range: range, report: report, effort: workout.effort)
            } else {
                await health.save(range, report: report, effort: workout.effort)
            }
            // Se borró mientras Salud guardaba: lo recién guardado tampoco se queda.
            if isGone(workout) {
                if case .saved(let id) = outcome, report.cenitWorkoutID == nil,
                   HealthDeletionQueue.isExclusive(id, to: nil, in: context) {
                    _ = await health.removeWorkout(id, range: range)
                }
                continue
            }
            switch outcome {
            case .saved(let id), .associated(let id):
                workout.healthWorkoutID = id.uuidString
                if let measured = report.health {
                    workout.activeKilocalories = workout.activeKilocalories ?? measured.activeKilocalories
                    workout.averageHeartRate = workout.averageHeartRate ?? measured.averageHeartRate
                    workout.peakHeartRate = workout.peakHeartRate ?? measured.peakHeartRate
                    workout.estimatedEffortScore = workout.estimatedEffortScore ?? measured.estimatedEffortScore
                }
                linked += 1
            case .notSaved:
                continue
            }
        }
        if linked > 0 { context.saveOrReport() }
        return linked
    }

    /// Si ya se está poniendo al día (al abrir y al volver a la app pueden coincidir): no se corre dos veces a la vez, para no
    /// guardar el mismo entrenamiento dos veces.
    private static var isCatchingUp = false

    /// Al abrir la app y cada vez que vuelve al frente: guarda lo que no llegó (pasado el plazo del reloj) y, si el del reloj
    /// llegó después del de Cénit, se queda el del reloj.
    static func catchUp(context: ModelContext, health: any HealthSource, now: Date) async {
        guard !isCatchingUp else { return }
        isCatchingUp = true
        defer { isCatchingUp = false }
        await HealthDeletionQueue.shared.retry(in: context, health: health)
        await run(context: context, health: health, now: now)
        await reconcile(context: context, health: health, now: now)
    }

    /// Lo más atrás que se revisa si el entrenamiento del reloj llegó después del de Cénit.
    static let reconcileWindow: TimeInterval = 3 * 86_400

    /// Si Cénit guardó su entrenamiento y después llegó el del reloj (que tarda en sincronizar con el iPhone), se queda el
    /// del reloj: el de Cénit se quita y la sesión se liga al del reloj. Devuelve cuántas cambiaron.
    @discardableResult
    static func reconcile(context: ModelContext, health: any HealthSource, now: Date) async -> Int {
        switch health.connection {
        case .connected, .partial: break
        case .notConnected, .unavailable: return 0
        }
        let since = now.addingTimeInterval(-reconcileWindow)
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil && $0.healthWorkoutID != nil })
        var changed = 0
        for workout in (try? context.fetch(descriptor)) ?? [] {
            guard !isGone(workout), let end = workout.endedAt, end >= since, end <= now, let session = workout.session,
                  let raw = workout.healthWorkoutID, let current = UUID(uuidString: raw) else { continue }
            let range = session.healthRange(end: end)
            // Solo se concilia la copia del iPhone. Nunca sustituir un enlace elegido por otra coincidencia.
            guard await health.owner(of: current, range: range) == .cenit(current), !isGone(workout),
                  workout.healthWorkoutID == raw, HealthDeletionQueue.isExclusive(current, to: workout, in: context) else { continue }
            let outcome = await health.update(after: .saved(current), range: range, report: nil, effort: nil)
            guard case .associated(let watch) = outcome, watch != current, !isGone(workout) else { continue }
            if let effort = workout.effort {
                _ = await health.update(after: .associated(watch), range: range, report: nil, effort: effort)
            }
            guard !isGone(workout) else { continue }
            workout.healthWorkoutID = watch.uuidString
            changed += 1
        }
        if changed > 0 { context.saveOrReport() }
        return changed
    }
}
