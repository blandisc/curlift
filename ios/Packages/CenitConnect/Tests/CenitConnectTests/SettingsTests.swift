import Testing
import Foundation
@testable import CenitConnect
import CenitConnectTesting

final class TickClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current = Date(timeIntervalSince1970: 1_800_000_000)
    func now() -> Date { lock.withLock { current = current.addingTimeInterval(0.4); return current } }
}

@MainActor
func makeSettings(_ server: FakeProviderServer, secrets: InMemorySecretStore = InMemorySecretStore(),
                  storage: InMemoryConnectorConfigStorage = InMemoryConnectorConfigStorage()) -> ConnectorSettings {
    let clock = TickClock()
    return ConnectorSettings(secrets: secrets, ledger: ConsentLedger(), storage: storage, session: server.session, clock: { clock.now() })
}

@MainActor
@Suite("ConnectorSettings: lo que necesita la pantalla")
struct ConnectorSettingsTests {
    @Test("Sin proveedor está apagado; con proveedor pide clave, luego permiso, luego está listo")
    func status() throws {
        let settings = makeSettings(FakeProviderServer())
        #expect(settings.status == .off && settings.chat() == nil)
        settings.select(.deepseek)
        #expect(settings.status == .needsKey)
        try settings.saveKey("  sk-abcdef1234567890  ")
        #expect(settings.status == .needsConsent)
        #expect(settings.maskedKey() == "sk-••••••••••7890")
        try settings.setAllowed(.routines, true)
        #expect(settings.status == .ready)
        #expect(settings.providerName == "DeepSeek")
        #expect(settings.actor == .externalModel(provider: "DeepSeek", model: "deepseek-chat"))
    }

    @Test("La clave va al Llavero, nunca a la configuración guardada")
    func keyNeverInConfig() throws {
        let secrets = InMemorySecretStore()
        let storage = InMemoryConnectorConfigStorage()
        let settings = makeSettings(FakeProviderServer(), secrets: secrets, storage: storage)
        settings.select(.openai)
        try settings.saveKey("sk-secreta-0000")
        #expect(try secrets.read("openai") == "sk-secreta-0000")
        let saved = try JSONEncoder().encode(try #require(storage.load()))
        #expect(String(data: saved, encoding: .utf8)?.contains("secreta") == false)
        #expect(throws: ConnectorSettings.SettingsError.emptyKey) { try settings.saveKey("   ") }
        settings.deleteKey()
        #expect(!settings.hasKey())
    }

    @Test("Probar: manda una petición sin datos y dice en cuánto respondió")
    func testSucceeds() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text("ok"))
        let settings = makeSettings(server)
        settings.select(.deepseek)
        try settings.saveKey("sk-abcdef1234567890")
        let state = await settings.test()
        #expect(state == .succeeded(model: "deepseek-chat", seconds: 0.4))
        let request = try #require(server.requests.first)
        #expect(request.messages.map { $0["content"] } == ["Contesta solo: ok", "ok"])
    }

    @Test("Probar con una clave mala lo dice claro")
    func testFails() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.invalidKey)
        let settings = makeSettings(server)
        settings.select(.deepseek)
        try settings.saveKey("sk-mala")
        #expect(await settings.test() == .failed(.invalidKey))
        #expect(ConnectError.invalidKey.message().contains("clave"))
    }

    @Test("Salud: el interruptor no basta; hace falta aceptar el texto")
    func healthIsSeparate() throws {
        let settings = makeSettings(FakeProviderServer())
        settings.select(.deepseek)
        #expect(throws: ConsentError.healthNeedsExplicitConsent) { try settings.setAllowed(.health, true) }
        #expect(!settings.isAllowed(.health))
        settings.allowHealth()
        #expect(settings.isAllowed(.health))
        try settings.setAllowed(.health, false)
        #expect(!settings.isAllowed(.health))
    }

    @Test("Quitar la conexión borra la clave y los permisos y apaga el modelo externo")
    func disconnect() throws {
        let secrets = InMemorySecretStore()
        let settings = makeSettings(FakeProviderServer(), secrets: secrets)
        settings.select(.deepseek)
        try settings.saveKey("sk-abcdef1234567890")
        try settings.setAllowed(.history, true)
        settings.useForInsights = true
        #expect(settings.disconnect())
        #expect(settings.status == .off)
        #expect(secrets.accounts.isEmpty)
        #expect(settings.ledger.allowed(for: "deepseek").isEmpty)
        #expect(!settings.useForInsights)
    }

    @Test("Si falla el borrado, revoca los permisos y permite reintentar con el mismo proveedor")
    func retryDisconnect() throws {
        let secrets = InMemorySecretStore()
        let storage = InMemoryConnectorConfigStorage()
        let settings = makeSettings(FakeProviderServer(), secrets: secrets, storage: storage)
        settings.select(.deepseek)
        try settings.saveKey("ejemplo")
        try settings.setAllowed(.history, true)
        settings.allowHealth()
        settings.useForInsights = true
        secrets.failAll(with: .keychain(-1))
        #expect(!settings.disconnect())
        #expect(settings.keychainError == .keychain(-1))
        #expect(settings.ledger.allowed(for: "deepseek").isEmpty)
        #expect(storage.load()?.selected == .deepseek)
        #expect(storage.load()?.useForInsights == false)
        secrets.failAll(with: nil)
        #expect(settings.hasKey())
        #expect(settings.status == .needsConsent)
        #expect(settings.disconnect())
        #expect(settings.keychainError == nil)
        #expect(secrets.accounts.isEmpty)
        #expect(settings.status == .off)
    }

    @Test("Otro: URL y modelo propios; solo HTTPS; su clave y permisos aparte")
    func custom() throws {
        let settings = makeSettings(FakeProviderServer())
        settings.select(.custom)
        #expect(settings.provider == nil)
        #expect(throws: ConnectorSettings.SettingsError.invalidURL) { try settings.setCustomURL("http://ejemplo.com/v1") }
        try settings.setCustomURL("openrouter.ai/api/v1")
        settings.setModel("deepseek/deepseek-chat", for: .custom)
        #expect(settings.provider?.chatURL.absoluteString == "https://openrouter.ai/api/v1/chat/completions")
        #expect(settings.provider?.keychainAccount == "custom:openrouter.ai")
        settings.setModel("deepseek-reasoner", for: .deepseek)
        #expect(settings.provider(.deepseek)?.model == "deepseek-reasoner")
    }

    @Test("Los textos de ayuda solo si se pidieron y hay permiso de historial")
    func insightsNeedOptIn() throws {
        let settings = makeSettings(FakeProviderServer())
        settings.select(.deepseek)
        try settings.saveKey("sk-abcdef1234567890")
        try settings.setAllowed(.history, true)
        #expect(settings.insights() == nil)
        settings.useForInsights = true
        #expect(settings.insights() != nil)
        #expect(settings.planReader()?.hasConsent == false)
        try settings.setAllowed(.routines, true)
        #expect(settings.planReader()?.hasConsent == true)
    }

    @Test("Usarlo también para explicar: solo con permiso de historial; quitar el historial lo apaga")
    func explainNeedsHistory() throws {
        let settings = makeSettings(FakeProviderServer())
        #expect(!settings.canUseForInsights, "Sin proveedor no se puede")
        settings.select(.deepseek)
        try settings.saveKey("sk-abcdef1234567890")
        try settings.setAllowed(.routines, true)
        #expect(!settings.canUseForInsights, "Sin historial no se puede")
        settings.useForInsights = true
        #expect(!settings.usesForInsights && settings.insights() == nil)
        try settings.setAllowed(.history, true)
        #expect(settings.canUseForInsights && settings.usesForInsights && settings.insights() != nil)
        try settings.setAllowed(.history, false)
        #expect(!settings.useForInsights && !settings.usesForInsights, "Quitar el historial lo apaga")
        try settings.setAllowed(.history, true)
        #expect(!settings.usesForInsights, "Volver a dar el historial no lo enciende solo")
    }

    @Test("Cada tipo de dato dice qué sale")
    func descriptions() {
        for category in DataCategory.allCases {
            #expect(!category.whatIsSent().isEmpty && !category.whatIsSent(english: true).isEmpty)
        }
        #expect(HealthConsentStatement.current.text(english: false).contains("pulso"))
    }
}
