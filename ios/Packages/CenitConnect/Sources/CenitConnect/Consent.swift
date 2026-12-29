import Foundation
import Synchronization

/// Los tipos de dato que pueden salir a un proveedor. Cada uno se acepta por separado y por proveedor.
public enum DataCategory: String, Codable, CaseIterable, Hashable, Sendable, Comparable {
    /// Rutinas y planes: las rutinas con sus ejercicios y series planeadas, los días, el programa, lo que se pega en
    /// Importar y la biblioteca de ejercicios.
    case routines
    /// Historial de entrenamiento: las sesiones hechas con sus series (peso y reps), récords, la semana y lo que
    /// se registró.
    case history
    /// Datos de salud: pulso (promedio y máximo), calorías, peso corporal y esfuerzo (el de la sesión, el RPE de cada
    /// serie y el del reloj). **Pide un permiso aparte y explícito** (`ConsentLedger.allowHealth`).
    case health

    public static func < (lhs: DataCategory, rhs: DataCategory) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }

    /// El nombre para la pantalla.
    public func title(english: Bool = false) -> String {
        switch self {
        case .routines: english ? "Routines and plans" : "Rutinas y planes"
        case .history: english ? "Training history" : "Historial de entrenamiento"
        case .health: english ? "Health data" : "Datos de salud"
        }
    }

    /// Qué sale exactamente con este permiso (para la pantalla y para el documento).
    public func whatIsSent(english: Bool = false) -> [String] {
        switch self {
        case .routines: english
            ? ["Your routines: name, type, days, exercises and planned sets (weight, reps, target RPE)",
               "Your active program and the week's plan",
               "The text you paste in Import plan",
               "Names of exercises from your library"]
            : ["Tus rutinas: nombre, tipo, días, ejercicios y series planeadas (peso, reps, RPE meta)",
               "Tu programa activo y lo que toca en la semana",
               "El texto que pegas en Importar plan",
               "Nombres de ejercicios de tu biblioteca"]
        case .history: english
            ? ["Finished sessions: date, routine, duration and each set's weight and reps",
               "Your records and estimated 1RM",
               "What you've done this week and sessions an assistant logs"]
            : ["Sesiones terminadas: fecha, rutina, duración y el peso y las reps de cada serie",
               "Tus récords y el 1RM estimado",
               "Lo que hiciste esta semana y las sesiones que registre un asistente"]
        case .health: english
            ? ["Heart rate (average and peak) and calories of each session",
               "Effort: how hard the session was, each set's RPE and the watch's estimate",
               "Body weight"]
            : ["Pulso (promedio y máximo) y calorías de cada sesión",
               "Esfuerzo: qué tan dura fue la sesión, el RPE de cada serie y el estimado del reloj",
               "Peso corporal"]
        }
    }
}

/// El texto que la persona acepta para mandar datos de salud. Si cambia lo que sale, sube la versión y el permiso viejo
/// deja de valer (hay que volver a aceptar).
public struct HealthConsentStatement: Hashable, Sendable {
    public var version: Int
    public var spanish: String
    public var english: String

    public func text(english: Bool) -> String { english ? self.english : spanish }

    public static let current = HealthConsentStatement(
        version: 1,
        spanish: "Acepto que Curlift mande a este proveedor mi pulso, calorías, peso corporal y esfuerzo junto con mi historial. El proveedor los procesa con sus propias reglas de privacidad. Puedo quitar este permiso cuando quiera.",
        english: "I agree that Curlift sends this provider my heart rate, calories, body weight and effort along with my history. The provider processes them under its own privacy rules. I can remove this permission at any time.")
}

/// Un permiso dado o quitado, con su fecha (el registro de lo que aceptó la persona).
public struct ConsentRecord: Codable, Hashable, Sendable {
    public var provider: String
    public var category: DataCategory
    public var granted: Bool
    public var date: Date
    /// En datos de salud, la versión del texto que aceptó.
    public var statementVersion: Int?

    public init(provider: String, category: DataCategory, granted: Bool, date: Date, statementVersion: Int? = nil) {
        self.provider = provider
        self.category = category
        self.granted = granted
        self.date = date
        self.statementVersion = statementVersion
    }
}

public enum ConsentError: Error, Hashable, Sendable {
    /// Los datos de salud no se aceptan con un interruptor: piden `allowHealth` con el texto vigente.
    case healthNeedsExplicitConsent
    /// El texto aceptado no es el vigente.
    case outdatedStatement
}

/// Dónde se guarda el registro de permisos (no es secreto: UserDefaults en la app, memoria en las pruebas).
public protocol ConsentStorage: Sendable {
    func load() -> Data?
    func save(_ data: Data)
}

public final class InMemoryConsentStorage: ConsentStorage {
    private let data = Mutex<Data?>(nil)
    public init() {}
    public func load() -> Data? { data.withLock { $0 } }
    public func save(_ value: Data) { data.withLock { $0 = value } }
}

public struct UserDefaultsConsentStorage: ConsentStorage, @unchecked Sendable {
    public static let defaultKey = "cenitConectores.permisos"
    let defaults: UserDefaults
    let key: String

    public init(defaults: UserDefaults = .standard, key: String = UserDefaultsConsentStorage.defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> Data? { defaults.data(forKey: key) }
    public func save(_ data: Data) { defaults.set(data, forKey: key) }
}

/// Qué aceptó la persona, por proveedor y por tipo de dato. **Nada sale sin permiso para ese tipo de dato.**
///
/// - Lo vigente es el último registro de cada proveedor y tipo. El historial completo se guarda.
/// - Los datos de salud piden un permiso aparte y explícito: `allow(.health, …)` lanza; hay que llamar `allowHealth`
///   con el texto vigente (`HealthConsentStatement.current`). Si el texto cambia de versión, el permiso viejo no vale.
/// - Quitar el historial no quita la salud, pero sin historial la salud no tiene por dónde salir (va dentro del
///   historial): `DataRedactor` lo respeta.
public final class ConsentLedger: Sendable {
    private let storage: any ConsentStorage
    private let records: Mutex<[ConsentRecord]>
    private let now: @Sendable () -> Date

    public init(storage: any ConsentStorage = InMemoryConsentStorage(), now: @escaping @Sendable () -> Date = { Date() }) {
        self.storage = storage
        self.now = now
        let loaded = storage.load().flatMap { try? JSONDecoder().decode([ConsentRecord].self, from: $0) } ?? []
        records = Mutex(loaded)
    }

    /// Todo lo que se aceptó y se quitó, del más viejo al más nuevo.
    public var history: [ConsentRecord] { records.withLock { $0 } }

    /// Lo que está permitido hoy para un proveedor (`ConnectorProvider.consentKey`).
    public func allowed(for provider: String) -> Set<DataCategory> {
        let all = records.withLock { $0 }
        var result = Set<DataCategory>()
        for category in DataCategory.allCases {
            guard let last = all.last(where: { $0.provider == provider && $0.category == category }), last.granted else { continue }
            if category == .health, last.statementVersion != HealthConsentStatement.current.version { continue }
            result.insert(category)
        }
        return result
    }

    public func isAllowed(_ category: DataCategory, for provider: String) -> Bool { allowed(for: provider).contains(category) }

    /// Da permiso para rutinas o historial. Para salud, `allowHealth`.
    public func allow(_ category: DataCategory, for provider: String) throws(ConsentError) {
        guard category != .health else { throw .healthNeedsExplicitConsent }
        append(ConsentRecord(provider: provider, category: category, granted: true, date: now()))
    }

    /// El permiso aparte de los datos de salud: la persona leyó y aceptó este texto.
    public func allowHealth(for provider: String, accepting statement: HealthConsentStatement) throws(ConsentError) {
        guard statement == .current else { throw .outdatedStatement }
        append(ConsentRecord(provider: provider, category: .health, granted: true, date: now(), statementVersion: statement.version))
    }

    public func revoke(_ category: DataCategory, for provider: String) {
        guard isAllowed(category, for: provider) else { return }
        append(ConsentRecord(provider: provider, category: category, granted: false, date: now()))
    }

    /// Quita todo lo de un proveedor (al olvidarlo).
    public func revokeAll(for provider: String) {
        for category in allowed(for: provider).sorted() { revoke(category, for: provider) }
    }

    private func append(_ record: ConsentRecord) {
        let snapshot = records.withLock { all -> [ConsentRecord] in
            all.append(record)
            return all
        }
        if let data = try? JSONEncoder().encode(snapshot) { storage.save(data) }
    }
}
