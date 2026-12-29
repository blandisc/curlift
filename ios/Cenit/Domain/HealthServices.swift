import Foundation
import SwiftData
import HealthKit
import CenitCore

/// La única fábrica que decide de dónde salen el pulso y los datos de Salud.
///
/// - La app real (sin `-cenitScreen`, fuera de las pruebas) usa HealthKit: `HealthKitHeartRateSource` y
///   `HealthKitHealthSource` sobre `SystemHealthStore`.
/// - Las demos (`-cenitScreen`) y las pruebas usan lo simulado (`SimulatedHeartRate`, `SimulatedHealth`), para que las
///   capturas y los números no cambien. `-cenitSalud real` fuerza HealthKit en una demo (para probar en el simulador).
@MainActor
enum HealthServices {
    enum Mode: Hashable {
        case simulated
        case healthKit
    }

    private(set) static var mode: Mode = .simulated
    private(set) static var store: (any HealthStoring)?

    /// Al abrir la app.
    static func configure(demo: Bool, testing: Bool, arguments: [String] = ProcessInfo.processInfo.arguments) {
        let forced = LaunchFlags.argument("-cenitSalud", in: arguments) == "real"
        if (!demo && !testing) || forced, HKHealthStore.isHealthDataAvailable() {
            useHealthKit(SystemHealthStore())
        } else {
            useSimulated()
        }
    }

    static func useHealthKit(_ store: any HealthStoring) {
        mode = .healthKit
        self.store = store
    }

    static func useSimulated() {
        mode = .simulated
        store = nil
    }

    /// Una fuente de pulso para una sesión nueva (la de HealthKit escucha mientras dura la sesión). Con un Apple Watch con
    /// Cénit, manda el pulso en vivo del reloj (`WatchHeartRateSource`) y Salud queda de respaldo.
    static func makeHeartRate() -> any HeartRateSource {
        guard mode == .healthKit, let store else { return SimulatedHeartRate() }
        return heartRate(store: store, watchAvailable: WatchLink.isWatchAvailable, pulses: WatchLink.shared.pulses)
    }

    /// La regla, sin estado global (para las pruebas): con reloj, el del reloj y Salud de respaldo; sin reloj, Salud.
    static func heartRate(store: any HealthStoring, watchAvailable: Bool, pulses: WatchPulseBuffer) -> any HeartRateSource {
        let health = HealthKitHeartRateSource(store: store)
        return watchAvailable ? WatchHeartRateSource(pulses: pulses, fallback: health) : health
    }

    /// Hay de dónde sacar el pulso en vivo durante la sesión: el Apple Watch (el iPhone solo no mide el pulso). Sin él,
    /// el descanso por pulso arranca por tiempo. Las demos y las pruebas (simulado) siempre tienen pulso.
    static var hasLivePulse: Bool { mode != .healthKit || WatchLink.isWatchAvailable }

    static var health: any HealthSource {
        guard mode == .healthKit, let store else { return SimulatedHealth() }
        return HealthKitHealthSource(store: store)
    }

    static var connection: HealthConnection {
        if let demo = demoStatuses { return HealthConnection(statuses: demo, isAvailable: true) }
        return health.connection
    }

    /// El permiso de escritura de un tipo. Nil en lo simulado (las demos se ven como el diseño: se guarda).
    static func shareStatus(_ kind: HealthShareKind) -> HealthShareStatus? {
        if let demo = demoStatuses { return demo[kind] ?? .notDetermined }
        guard mode == .healthKit, let store else { return nil }
        return store.isAvailable ? store.shareStatus(kind) : .denied
    }

    /// El entrenamiento se guarda en Salud (hay permiso para entrenamientos). Las demos lo muestran como el diseño.
    static var savesWorkouts: Bool { (shareStatus(.workouts) ?? .authorized) == .authorized }

    /// El esfuerzo de la sesión ("¿Qué tan dura fue?") va a Salud con el entrenamiento: permiso para los dos.
    static var savesEffort: Bool { savesWorkouts && (shareStatus(.effort) ?? .authorized) == .authorized }

    /// Qué pasa con tu peso anotado: se guarda en Salud, se pide permiso al guardar, se negó o no hay Salud.
    static var bodyMassPermission: BodyWeightHealth.Permission {
        if let status = shareStatus(.bodyMass) {
            switch status {
            case .authorized: return .saves
            case .notDetermined: return .asks
            case .denied: return mode == .healthKit && store?.isAvailable == false ? .unavailable : .denied
            }
        }
        return .saves
    }

    /// Los entrenamientos que registras a mano: igual que el peso, pero con el permiso de entrenamientos.
    static var workoutPermission: BodyWeightHealth.Permission {
        if mode == .healthKit, store?.isAvailable == false { return .unavailable }
        switch shareStatus(.workouts) {
        case .authorized, nil: return .saves
        case .notDetermined: return .asks
        case .denied: return .denied
        }
    }

    /// Se pidió el permiso y se negó todo lo que Salud deja saber (lo que se guarda). Solo con HealthKit.
    static var isDenied: Bool {
        if let demo = demoStatuses { return demo.values.allSatisfy { $0 == .denied } }
        guard mode == .healthKit, let store else { return false }
        return HealthKitHealthSource(store: store).isDenied
    }

    /// `-cenitSaludEstado conectado | faltan | sin-conectar | negado` (capturas, solo Debug): los permisos como si fueran de
    /// verdad. "faltan" es quien conectó Salud antes del 10 nov: todo menos el peso.
    static var demoStatuses: [HealthShareKind: HealthShareStatus]? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-cenitSaludEstado"), arguments.indices.contains(index + 1) else { return nil }
        let all = { (status: HealthShareStatus) in Dictionary(uniqueKeysWithValues: HealthShareKind.allCases.map { ($0, status) }) }
        switch arguments[index + 1] {
        case "conectado": return all(.authorized)
        case "faltan": return all(.authorized).merging([.bodyMass: .notDetermined]) { $1 }
        case "sin-conectar": return all(.notDetermined)
        case "negado": return all(.denied)
        default: return nil
        }
        #else
        return nil
        #endif
    }
}

extension HealthConnection {
    /// El estado de los permisos de escritura (los de lectura Salud nunca los dice).
    init(statuses: [HealthShareKind: HealthShareStatus], isAvailable: Bool) {
        guard isAvailable else { self = .unavailable; return }
        let values = HealthShareKind.allCases.map { statuses[$0] ?? .notDetermined }
        if values.allSatisfy({ $0 == .authorized }) {
            self = .connected
        } else if values.contains(.authorized) {
            self = .partial
        } else {
            self = .notConnected
        }
    }
}

/// Peso y estatura de Salud en el perfil (Tú). Salud manda mientras el usuario no los cambie a mano: se recuerda lo último
/// que vino de Salud y, si el perfil sigue igual (o está vacío), se pone lo nuevo. Si el usuario lo editó, se respeta.
@MainActor
enum HealthProfileSync {
    static let massKey = "cenit.salud.pesoImportado"
    static let heightKey = "cenit.salud.estaturaImportada"
    static let birthKey = "cenit.salud.nacimientoImportado"

    /// Borrar todo también quita el peso, la estatura y la fecha de nacimiento que se recuerdan aquí.
    static func forget(_ defaults: UserDefaults) {
        for key in [massKey, heightKey, birthKey] { defaults.removeObject(forKey: key) }
    }

    /// Con Salud de verdad, de ahí; en la muestra de tu iPhone (que simula el pulso) también se leen de tu Salud, porque
    /// son tus datos y nada se escribe. En pruebas y en el simulador sin permiso no llega nada.
    static func refresh(context: ModelContext, defaults: UserDefaults = .standard) async {
        let source: any HealthSource
        if HealthServices.mode == .healthKit {
            source = HealthServices.health
        } else if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil, HKHealthStore.isHealthDataAvailable() {
            source = HealthKitHealthSource(store: SystemHealthStore())
        } else {
            return
        }
        let measured = await source.bodyMeasurements()
        apply(measured, to: UserProfile.current(in: context), defaults: defaults)
        context.saveOrReport()
    }

    static func apply(_ measured: BodyMeasurements, to profile: UserProfile, defaults: UserDefaults) {
        if let mass = measured.bodyMassKilograms {
            let rounded = (mass * 10).rounded() / 10
            if profile.bodyMassKilograms == nil || profile.bodyMassKilograms == defaults.object(forKey: massKey) as? Double {
                profile.bodyMassKilograms = rounded
                defaults.set(rounded, forKey: massKey)
            }
        }
        if let birth = measured.birthDate {
            let stored = defaults.object(forKey: birthKey) as? Date
            if profile.birthDate == nil || profile.birthDate == stored {
                profile.birthDate = birth
                defaults.set(birth, forKey: birthKey)
            }
        }
        if let height = measured.heightCentimeters {
            let rounded = height.rounded()
            if profile.heightCentimeters == nil || profile.heightCentimeters == defaults.object(forKey: heightKey) as? Double {
                profile.heightCentimeters = rounded
                defaults.set(rounded, forKey: heightKey)
            }
        }
    }
}

#if DEBUG
/// Solo para probar en el simulador (`-cenitSaludSembrar YES`): hace de Apple Watch y escribe en Salud una muestra de pulso
/// cada 5 s mientras la sesión está abierta (138 lpm al trabajar; en el descanso, la curva de `SimulatedHeartRate`).
@MainActor
final class HealthPulseSeeder {
    static let shared = HealthPulseSeeder()
    static var isEnabled: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return LaunchFlags.argument("-cenitSaludSembrar", in: arguments) == "YES"
    }

    private let store = HKHealthStore()
    private var task: Task<Void, Never>?

    /// Pide permiso para escribir pulso, peso y estatura (además de lo de siempre) y siembra un peso y una estatura en Salud
    /// si no hay (para Tú y el estimado de calorías).
    func authorize() async {
        let extra: Set<HKSampleType> = [HKQuantityType(.heartRate), HKQuantityType(.bodyMass), HKQuantityType(.height)]
        try? await store.requestAuthorization(toShare: HealthKitAuthorizer.shareTypes.union(extra), read: HealthKitAuthorizer.readTypes)
        let now = Date.now
        for (id, unit, value) in [(HKQuantityTypeIdentifier.bodyMass, HKUnit.gramUnit(with: .kilo), 80.0),
                                  (.height, .meterUnit(with: .centi), 178.0)] {
            let existing = try? await HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(id))],
                                                              sortDescriptors: [], limit: 1).result(for: store)
            guard existing?.isEmpty != false else { continue }
            try? await store.save(HKQuantitySample(type: HKQuantityType(id), quantity: HKQuantity(unit: unit, doubleValue: value),
                                                   start: now, end: now))
        }
    }

    /// Abre Empuje B (de la demo) para recorrer una sesión con el pulso sembrado.
    func startSession(app: AppModel, context: ModelContext) {
        let key = Seed.pushKey
        guard app.session == nil,
              let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first else { return }
        app.start(routine, context: context)
    }

    func start(for model: SessionModel) {
        task?.cancel()
        task = Task { [weak model, store] in
            while !Task.isCancelled, let model, !model.isFinished {
                let now = Date.now
                let bpm = model.rest.map { SimulatedHeartRate.value(after: now.timeIntervalSince($0.startedAt)) } ?? SimulatedHeartRate.working
                let sample = HKQuantitySample(type: HKQuantityType(.heartRate),
                                              quantity: HKQuantity(unit: .count().unitDivided(by: .minute()), doubleValue: bpm),
                                              start: now, end: now)
                try? await store.save(sample)
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }
}
#endif

/// Traer tu peso de Apple Salud. iOS pide el permiso una sola vez y no dice si se negó: si después de intentarlo no llegó
/// ninguna lectura, se explica dónde encenderlo, y siempre queda anotarlo a mano.
enum HealthWeightFetch {
    static func notArrivedLine(tried: Bool) -> String {
        tried
            ? String(localized: "No llegó tu peso de Apple Salud. Enciéndelo en Ajustes › Salud › Acceso a datos y dispositivos › Curlift › Peso, o anótalo tú.")
            : String(localized: "Toca «Traer de Salud» para leer tu peso. Si no llega, enciéndelo en Ajustes › Salud › Acceso a datos y dispositivos › Curlift › Peso, o anótalo tú.")
    }
}
