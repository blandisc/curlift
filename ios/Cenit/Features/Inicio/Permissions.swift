import SwiftUI
import HealthKit
import UserNotifications

/// Pedir acceso a Apple Salud ("Conecta Apple Salud"). La llamada real va detrás de este protocolo para que las demos y las
/// pruebas no abran la hoja del sistema.
protocol HealthAuthorizing: Sendable {
    /// Apple Salud existe en este equipo.
    var isAvailable: Bool { get }
    /// Abre la hoja del sistema. Devuelve si la petición se completó (Apple Salud no dice qué se aceptó al leer).
    func requestAuthorization() async -> Bool
    /// Si pedir abriría la hoja del sistema. iOS la muestra una sola vez por tipo: si ya se contestó, pedir de nuevo no
    /// hace nada y lo que queda es cambiarlo en Salud.
    func needsRequest() async -> Bool
}

extension HealthAuthorizing {
    func needsRequest() async -> Bool { true }
}

/// Apple Salud de verdad: lee pulso, peso y composición corporal, estatura, calorías, entrenamientos y el esfuerzo del
/// reloj; guarda entrenamientos con sus calorías y su esfuerzo, y tu peso anotado.
///
/// Quien conectó Salud antes del 10 nov no tiene el permiso de guardar el peso: no se le pide al abrir la app, sino en
/// contexto (al guardar "Tu peso de hoy", `weightShareTypes`; al registrar una sesión a mano, `workoutShareTypes`). iOS
/// solo muestra su hoja para lo que falta.
struct HealthKitAuthorizer: HealthAuthorizing {
    /// Lo que se lee: el pulso (descanso por pulso y zona), peso y estatura (calorías), entrenamientos, calorías y el
    /// esfuerzo (el que estima el reloj, "Reloj: 7", y el que se eligió). Grasa, masa magra e IMC, para Cuerpo. La fecha de
    /// nacimiento, para Perfil.
    static var readTypes: Set<HKObjectType> {
        [HKQuantityType(.heartRate), HKQuantityType(.bodyMass), HKQuantityType(.height),
         HKQuantityType(.bodyFatPercentage), HKQuantityType(.leanBodyMass), HKQuantityType(.bodyMassIndex),
         HKQuantityType(.activeEnergyBurned), HKObjectType.workoutType(),
         HKQuantityType(.estimatedWorkoutEffortScore), HKQuantityType(.workoutEffortScore),
         HKCharacteristicType(.dateOfBirth)]
    }

    /// Lo que se guarda: cada sesión como entrenamiento, con sus calorías y "¿Qué tan dura fue?", y tu peso anotado.
    static var shareTypes: Set<HKSampleType> { workoutShareTypes.union(weightShareTypes) }

    /// Lo que se guarda de una sesión (también la que registras a mano).
    static var workoutShareTypes: Set<HKSampleType> {
        [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.workoutEffortScore)]
    }

    /// Tu peso anotado en Cénit (y leerlo, para la curva de Cuerpo).
    static var weightShareTypes: Set<HKSampleType> { [HKQuantityType(.bodyMass)] }
    static var weightReadTypes: Set<HKObjectType> { [HKQuantityType(.bodyMass)] }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAuthorization() async -> Bool {
        guard isAvailable else { return false }
        do {
            try await HKHealthStore().requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
            return true
        } catch {
            return false
        }
    }

    func needsRequest() async -> Bool {
        #if DEBUG
        // `-cenitSaludNegada YES` (pruebas): el permiso ya se contestó y no llega nada.
        if LaunchFlags.bool("cenitSaludNegada") { return false }
        #endif
        guard isAvailable else { return false }
        let status = try? await HKHealthStore().statusForAuthorizationRequest(toShare: Self.shareTypes, read: Self.readTypes)
        return status != .unnecessary
    }
}

/// Para demos y pruebas: no abre nada y cuenta las veces que se pidió.
final class PreviewHealthAuthorizer: HealthAuthorizing, @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    let isAvailable: Bool

    init(isAvailable: Bool = true) { self.isAvailable = isAvailable }

    var requests: Int { lock.withLock { count } }

    func requestAuthorization() async -> Bool {
        lock.withLock { count += 1 }
        return isAvailable
    }
}

/// Pedir permiso para los avisos ("Avisos: fin del descanso y el día que toca").
protocol NotificationAuthorizing: Sendable {
    func requestAuthorization() async -> Bool
}

struct SystemNotificationAuthorizer: NotificationAuthorizing {
    func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }
}

struct PreviewNotificationAuthorizer: NotificationAuthorizing {
    func requestAuthorization() async -> Bool { true }
}

extension EnvironmentValues {
    /// Quién pide Apple Salud. En la app, `HealthKitAuthorizer`; en demos y pruebas, `PreviewHealthAuthorizer`.
    @Entry var healthAuthorizer: any HealthAuthorizing = HealthKitAuthorizer()
    @Entry var notificationAuthorizer: any NotificationAuthorizing = SystemNotificationAuthorizer()
}
