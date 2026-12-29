import Foundation
import CenitImport
import CenitInsights
import CenitConnect

/// La única fábrica del conector a modelos externos y de los modelos que usa la app.
///
/// - La app real: la clave en el Llavero (`KeychainStore`), los permisos y la configuración (sin secretos) en UserDefaults.
/// - Las demos y las pruebas: todo en memoria; nada sale a la red (las pruebas pasan su propio servidor falso).
/// - "El del iPhone" (Tu asistente → Modelos): apagado, los textos de ayuda se quedan en las plantillas e Importar no
///   usa Apple Intelligence.
@MainActor
enum ConnectorServices {
    private(set) static var settings = memorySettings()

    static let onDeviceKey = "cenitModelos.delIPhone"
    /// Dónde vive el interruptor del modelo del iPhone (las pruebas ponen otro).
    static var defaults: UserDefaults = .standard

    static func configure(demo: Bool, testing: Bool) {
        if demo || testing {
            settings = memorySettings()
        } else {
            settings = ConnectorSettings(secrets: KeychainStore(), ledger: ConsentLedger(storage: UserDefaultsConsentStorage()),
                                         storage: UserDefaultsConnectorConfigStorage())
        }
    }

    /// Para las pruebas y las demos: otro conector.
    static func use(_ settings: ConnectorSettings) { self.settings = settings }

    static func memorySettings(config: ConnectorConfig? = nil) -> ConnectorSettings {
        ConnectorSettings(secrets: InMemorySecretStore(), ledger: ConsentLedger(), storage: InMemoryConnectorConfigStorage(config))
    }

    /// El modelo externo, apagado por ahora: Tu asistente no muestra su fila y nada lo usa (chat, Importar, frases), aunque
    /// haya una clave guardada.
    nonisolated static let externalEnabled = false

    /// El interruptor "El del iPhone" (encendido por omisión).
    static var usesOnDeviceModel: Bool {
        get { defaults.object(forKey: onDeviceKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: onDeviceKey) }
    }

    /// Quién lee el texto libre en Importar: el modelo del iPhone si está y está encendido; si no, el externo si la persona
    /// lo conectó (con su permiso de rutinas y planes); si no, el del iPhone (que dice por qué no puede).
    static func freeTextReader() -> any PlanReader {
        let local = FoundationModelsReader()
        if usesOnDeviceModel, local.availability().isAvailable { return local }
        if externalEnabled, settings.status != .off, let external = settings.planReader(english: AppLanguage.isEnglish) { return external }
        return local
    }

    static func importer() -> PlanImporter { PlanImporter(freeText: freeTextReader()) }
}
