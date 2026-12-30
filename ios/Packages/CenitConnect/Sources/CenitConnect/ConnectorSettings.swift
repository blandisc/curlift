import Foundation
import Observation
import CenitCore
import CenitImport
import CenitTools

/// Dónde se guarda lo que no es secreto del conector: qué proveedor, qué modelo, la URL del personalizado y si los textos
/// de ayuda pueden usarlo. **La clave no va aquí** (va en `SecretStore`).
public protocol ConnectorConfigStorage: Sendable {
    func load() -> ConnectorConfig?
    func save(_ config: ConnectorConfig)
}

public struct ConnectorConfig: Codable, Hashable, Sendable {
    /// Nil: sin modelo externo.
    public var selected: ConnectorProvider.Kind?
    /// El modelo elegido de cada preconfigurado (si la persona cambió el de omisión).
    public var models: [String: String] = [:]
    public var customBaseURL: String = ""
    public var customModel: String = ""
    /// Los textos de ayuda (por qué sube, el resumen…) usan el modelo externo cuando el del iPhone no está.
    public var useForInsights: Bool = false

    public init(selected: ConnectorProvider.Kind? = nil) {
        self.selected = selected
    }
}

public final class InMemoryConnectorConfigStorage: ConnectorConfigStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var config: ConnectorConfig?
    public init(_ config: ConnectorConfig? = nil) { self.config = config }
    public func load() -> ConnectorConfig? { lock.withLock { config } }
    public func save(_ config: ConnectorConfig) { lock.withLock { self.config = config } }
}

public struct UserDefaultsConnectorConfigStorage: ConnectorConfigStorage, @unchecked Sendable {
    public static let defaultKey = "cenitConectores.config"
    let defaults: UserDefaults
    let key: String

    public init(defaults: UserDefaults = .standard, key: String = UserDefaultsConnectorConfigStorage.defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> ConnectorConfig? { defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(ConnectorConfig.self, from: $0) } }
    public func save(_ config: ConnectorConfig) { defaults.set(try? JSONEncoder().encode(config), forKey: key) }
}

/// Todo lo que la pantalla de Tu asistente → "Un modelo externo" necesita, sin la pantalla.
///
/// - **Proveedor:** `selectedKind` (DeepSeek, OpenAI u Otro), el modelo (`model`), la URL y el modelo del personalizado.
/// - **Clave:** `saveKey`, `deleteKey`, `hasKey`, `maskedKey` ("sk-••••4f2a") y `test()` (con `testState`: funciona y en
///   cuánto respondió, o el error claro). La clave vive en el Llavero; aquí nunca se guarda.
/// - **Qué puede ver:** `isAllowed(_:)`, `setAllowed(_:_:)` para rutinas e historial; salud aparte con `allowHealth()`
///   (después de mostrar `healthStatement`). Salud empieza apagada.
/// - **Quitar la conexión:** `disconnect()` borra la clave, quita los permisos de ese proveedor y lo apaga.
/// - **Estado:** `status` para la fila ("DeepSeek", "Sin clave", "Sin conectar").
/// - **Para usarlo:** `chat()`, `planReader()`, `insights()` y `toolRunner(toolbox:)`; nil si no está listo.
@Observable
@MainActor
public final class ConnectorSettings {
    public enum TestState: Hashable, Sendable {
        case idle
        case testing
        /// Funciona: el modelo que contestó y cuánto tardó.
        case succeeded(model: String, seconds: Double)
        case failed(ConnectError)
    }

    public enum Status: Hashable, Sendable {
        /// Sin modelo externo.
        case off
        /// Eligió proveedor pero no hay clave.
        case needsKey
        /// Hay clave pero no dio permiso para nada.
        case needsConsent
        case ready
    }

    public enum SettingsError: Error, Hashable, Sendable {
        case emptyKey
        case invalidURL
        case keychain
    }

    @ObservationIgnored public let secrets: any SecretStore
    @ObservationIgnored public let ledger: ConsentLedger
    @ObservationIgnored private let storage: any ConnectorConfigStorage
    @ObservationIgnored public let session: URLSession
    @ObservationIgnored private let clock: @Sendable () -> Date

    public private(set) var config: ConnectorConfig
    public private(set) var testState: TestState = .idle
    /// Cambia cada vez que se guarda, borra una clave o cambia un permiso (para que la vista se vuelva a pintar).
    public private(set) var revision = 0
    /// El último error del Llavero (para avisar).
    public private(set) var keychainError: SecretStoreError?

    public init(secrets: any SecretStore, ledger: ConsentLedger, storage: any ConnectorConfigStorage,
                session: URLSession = OpenAICompatibleClient.makeSession(), clock: @escaping @Sendable () -> Date = { Date() }) {
        self.secrets = secrets
        self.ledger = ledger
        self.storage = storage
        self.session = session
        self.clock = clock
        self.config = storage.load() ?? ConnectorConfig()
    }

    // MARK: Proveedor

    /// Los que se ofrecen (el personalizado al final, como "Otro").
    public var kinds: [ConnectorProvider.Kind] { ConnectorProvider.Kind.allCases }

    public var selectedKind: ConnectorProvider.Kind? { config.selected }

    /// Elige el proveedor (nil: ninguno). No borra claves ni permisos de los otros.
    public func select(_ kind: ConnectorProvider.Kind?) {
        guard config.selected != kind else { return }
        config.selected = kind
        testState = .idle
        persist()
    }

    /// El proveedor de un tipo, con el modelo elegido. El personalizado es nil hasta que tenga URL.
    public func provider(_ kind: ConnectorProvider.Kind) -> ConnectorProvider? {
        switch kind {
        case .deepseek: withModel(.deepSeek)
        case .openai: withModel(.openAI)
        case .custom:
            ProviderURL.parse(config.customBaseURL).map {
                ConnectorProvider.custom(baseURL: $0, model: config.customModel.trimmingCharacters(in: .whitespaces))
            }
        }
    }

    private func withModel(_ preset: ConnectorProvider) -> ConnectorProvider {
        var provider = preset
        if let model = config.models[preset.kind.rawValue], !model.isEmpty { provider.model = model }
        return provider
    }

    /// El proveedor elegido.
    public var provider: ConnectorProvider? { config.selected.flatMap(provider) }

    public func setModel(_ model: String, for kind: ConnectorProvider.Kind) {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        if kind == .custom { config.customModel = trimmed } else { config.models[kind.rawValue] = trimmed }
        testState = .idle
        persist()
    }

    /// La URL del personalizado ("api.groq.com/openai/v1"). Lanza si no se entiende o no es HTTPS.
    public func setCustomURL(_ text: String) throws(SettingsError) {
        guard let url = ProviderURL.parse(text), ConnectorProvider.custom(baseURL: url, model: "").isSecure else { throw .invalidURL }
        config.customBaseURL = url.absoluteString
        testState = .idle
        persist()
    }

    /// "Usarlo también para explicar" se puede encender: hay proveedor y permiso de historial.
    public var canUseForInsights: Bool {
        _ = revision
        return provider != nil && isAllowed(.history)
    }

    /// Lo que dice el interruptor "Usarlo también para explicar": pedido y con permiso de historial.
    public var usesForInsights: Bool { useForInsights && canUseForInsights }

    public var useForInsights: Bool {
        get { config.useForInsights }
        set {
            config.useForInsights = newValue
            persist()
        }
    }

    // MARK: Clave

    public func hasKey(_ kind: ConnectorProvider.Kind? = nil) -> Bool { key(for: kind) != nil }

    /// "sk-••••••4f2a": el principio y los últimos cuatro.
    public func maskedKey(_ kind: ConnectorProvider.Kind? = nil) -> String? {
        guard let key = key(for: kind) else { return nil }
        return Self.mask(key)
    }

    public static func mask(_ key: String) -> String {
        let prefix = key.hasPrefix("sk-") ? "sk-" : ""
        let tail = key.count > 8 ? String(key.suffix(4)) : ""
        return prefix + String(repeating: "•", count: 10) + tail
    }

    private func key(for kind: ConnectorProvider.Kind?) -> String? {
        _ = revision
        guard let account = (kind.flatMap(provider) ?? (kind == nil ? provider : nil))?.keychainAccount else { return nil }
        do {
            return try secrets.read(account)
        } catch {
            return nil
        }
    }

    /// Guarda la clave del proveedor elegido (o de `kind`) en el Llavero.
    public func saveKey(_ key: String, for kind: ConnectorProvider.Kind? = nil) throws(SettingsError) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw .emptyKey }
        guard let account = (kind.flatMap(provider) ?? provider)?.keychainAccount else { throw .invalidURL }
        do {
            try secrets.save(trimmed, for: account)
            keychainError = nil
        } catch {
            keychainError = error
            throw .keychain
        }
        testState = .idle
        revision += 1
    }

    public func deleteKey(for kind: ConnectorProvider.Kind? = nil) {
        guard let account = (kind.flatMap(provider) ?? provider)?.keychainAccount else { return }
        try? secrets.delete(account)
        testState = .idle
        revision += 1
    }

    // MARK: Probar

    /// Manda una petición mínima, **sin ningún dato de la persona** ("Contesta solo: ok"), y mide cuánto tarda.
    @discardableResult
    public func test() async -> TestState {
        guard let client = client() else {
            testState = .failed(provider?.isSecure == false ? .insecureURL : .notConfigured)
            return testState
        }
        testState = .testing
        let start = clock()
        do {
            let response = try await client.complete(ChatRequest(messages: [.system("Contesta solo: ok"), .user("ok")], maxTokens: 5))
            let seconds = (clock().timeIntervalSince(start) * 10).rounded() / 10
            testState = .succeeded(model: response.model ?? client.provider.model, seconds: seconds)
        } catch {
            testState = .failed(error)
        }
        return testState
    }

    /// Para demos y capturas: muestra un resultado de "Probar" sin llamar al proveedor.
    public func showTestResult(_ state: TestState) { testState = state }

    // MARK: Qué puede ver

    public func isAllowed(_ category: DataCategory) -> Bool {
        _ = revision
        guard let key = provider?.consentKey else { return false }
        return ledger.isAllowed(category, for: key)
    }

    /// Rutinas e historial. Encender salud lanza: pide `allowHealth()` con el texto a la vista.
    public func setAllowed(_ category: DataCategory, _ on: Bool) throws(ConsentError) {
        guard let key = provider?.consentKey else { return }
        if on { try ledger.allow(category, for: key) } else { ledger.revoke(category, for: key) }
        // Explicar con el modelo externo lee tu historial: sin ese permiso se apaga.
        if category == .history, !on, config.useForInsights {
            config.useForInsights = false
            persist()
        }
        revision += 1
    }

    /// El texto que se muestra antes de encender los datos de salud.
    public var healthStatement: HealthConsentStatement { .current }

    /// La persona leyó `healthStatement` y aceptó.
    public func allowHealth() {
        guard let key = provider?.consentKey else { return }
        try? ledger.allowHealth(for: key, accepting: .current)
        revision += 1
    }

    // MARK: Quitar la conexión

    /// Revoca siempre. Si el Llavero falla, conserva el proveedor para reintentar el borrado.
    public func disconnect() -> Bool {
        config.useForInsights = false
        testState = .idle
        defer { persist() }
        if let provider {
            ledger.revokeAll(for: provider.consentKey)
            do {
                try secrets.delete(provider.keychainAccount)
            } catch {
                keychainError = error
                return false
            }
        }
        keychainError = nil
        config.selected = nil
        return true
    }

    // MARK: Estado

    public var status: Status {
        _ = revision
        guard provider != nil else { return .off }
        guard hasKey() else { return .needsKey }
        guard DataCategory.allCases.contains(where: isAllowed) else { return .needsConsent }
        return .ready
    }

    /// El nombre para la fila de Tu asistente ("DeepSeek"), o nil si no hay.
    public var providerName: String? { status == .off ? nil : provider?.name }

    // MARK: Para usarlo

    public func client(timeout: TimeInterval = 60) -> OpenAICompatibleClient? {
        guard let provider, provider.isSecure, let key = key(for: nil) else { return nil }
        return OpenAICompatibleClient(provider: provider, apiKey: key, session: session, timeout: timeout)
    }

    public func chat() -> ConsentedChat? {
        guard let provider, let client = client() else { return nil }
        return ConsentedChat(client: client, ledger: ledger, provider: provider)
    }

    /// Para Importar. Sin el permiso de rutinas y planes, el lector existe pero no manda nada (`consentRequired`).
    public func planReader(english: Bool = false) -> ExternalModelReader? {
        chat().map { ExternalModelReader.connected($0, english: english) }
    }

    /// Para los textos de ayuda, si la persona lo pidió (`useForInsights`) y dio permiso de historial.
    public func insights() -> ExternalInsights? {
        guard config.useForInsights, isAllowed(.history), let chat = chat() else { return nil }
        return ExternalInsights(chat: chat)
    }

    /// El actor del registro para lo que haga este modelo.
    public var actor: AgentActor? { provider.map { .externalModel(provider: $0.actorProvider, model: $0.model) } }

    /// El bucle de herramientas sobre la caja de la app (que debe usar `actor`).
    public func toolRunner(toolbox: CenitToolbox, english: Bool = false) -> ExternalToolRunner? {
        chat().map { ExternalToolRunner(chat: $0, toolbox: toolbox, english: english) }
    }

    private func persist() {
        storage.save(config)
        revision += 1
    }
}
