import Testing
import Foundation
import SwiftData
import Security
import CenitCore
import CenitImport
import CenitTools
import CenitInsights
import CenitConnect
import CenitConnectTesting
@testable import Cenit

// El conector a modelos externos dentro de la app: el Llavero de verdad del simulador, el bucle de herramientas
// sobre SwiftData con el registro de agentes, Importar con el proveedor y quién redacta los textos de ayuda. Todo con el
// proveedor falso: ninguna prueba sale a la red.

@MainActor
private func connected(_ server: FakeProviderServer, allow: [DataCategory] = [.routines, .history],
                       useForInsights: Bool = false) throws -> ConnectorSettings {
    let settings = ConnectorSettings(secrets: InMemorySecretStore(), ledger: ConsentLedger(), storage: InMemoryConnectorConfigStorage(),
                                     session: server.session)
    settings.select(.deepseek)
    try settings.saveKey("sk-prueba-0000abcd")
    for category in allow where category != .health { try settings.setAllowed(category, true) }
    if allow.contains(.health) { settings.allowHealth() }
    settings.useForInsights = useForInsights
    return settings
}

/// El Llavero necesita la app firmada (en el simulador basta "Sign to Run Locally"): con `CODE_SIGNING_ALLOWED=NO`
/// responde -34018 (sin el permiso del Llavero) y estas pruebas se saltan. Para correrlas, sin `CODE_SIGNING_ALLOWED=NO`.
let keychainIsAvailable: Bool = {
    let store = KeychainStore(service: "com.cenit.app.conectores.sonda")
    defer { try? store.delete("sonda") }
    return (try? store.save("x", for: "sonda")) != nil
}()

@Suite("El Llavero de verdad (simulador)", .serialized, .enabled(if: keychainIsAvailable, "El Llavero pide la app firmada"))
struct KeychainTests {
    let store = KeychainStore(service: "com.cenit.app.conectores.pruebas")

    @Test("Guarda, reemplaza, lee y borra; solo en este dispositivo, después del primer desbloqueo y sin sincronizar")
    func roundTrip() throws {
        let account = "deepseek-\(UUID().uuidString)"
        defer { try? store.delete(account) }
        #expect(try store.read(account) == nil)
        try store.save("sk-uno", for: account)
        try store.save("sk-dos", for: account)
        #expect(try store.read(account) == "sk-dos")
        let attributes = try #require(try store.attributes(account))
        #expect(attributes[kSecAttrAccessible as String] as? String == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        let sync = attributes[kSecAttrSynchronizable as String]
        #expect((sync as? Bool) != true && (sync as? NSNumber)?.boolValue != true)
        try store.delete(account)
        #expect(try store.read(account) == nil)
        // Borrar lo que no existe no falla.
        try store.delete(account)
    }

    @Test("ConnectorSettings con el Llavero: la clave no queda en UserDefaults")
    @MainActor
    func settingsUseKeychain() throws {
        let suite = "cenit.pruebas.conector.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = ConnectorSettings(secrets: store, ledger: ConsentLedger(storage: UserDefaultsConsentStorage(defaults: defaults)),
                                         storage: UserDefaultsConnectorConfigStorage(defaults: defaults))
        settings.select(.deepseek)
        defer { settings.deleteKey() }
        try settings.saveKey("sk-secreta-llavero-9f3a")
        #expect(settings.maskedKey() == "sk-••••••••••9f3a")
        let everything = defaults.dictionaryRepresentation().values.map { value -> String in
            if let data = value as? Data { return String(data: data, encoding: .utf8) ?? "" }
            return "\(value)"
        }.joined()
        #expect(!everything.contains("secreta"))
        #expect(try store.read("deepseek") == "sk-secreta-llavero-9f3a")
    }
}

@MainActor
@Suite("Modelo externo con las herramientas sobre SwiftData")
struct ConnectorToolLoopAppTests {
    @Test("Lo chico se aplica, lo grande queda propuesto, todo con el actor externo; la persona confirma y deshace")
    func proposeConfirmUndo() async throws {
        let context = try makeContext()
        let server = FakeProviderServer()
        let settings = try connected(server, allow: [.routines])
        let actor = try #require(settings.actor)
        let toolbox = CenitToolbox(backend: SwiftDataToolBackend(context: context, app: nil, clock: FixedClock(now: canvasToday)), actor: actor)
        let runner = try #require(settings.toolRunner(toolbox: toolbox))
        server.enqueue(
            FakeProviderServer.toolCalls([
                ("c1", "modificar_rutina", #"{"rutina": "Empuje B", "cambios": [{"accion": "nota", "ejercicio": "press banca", "nota": "Pausa abajo"}]}"#),
                ("c2", "crear_rutina", #"{"nombre": "Brazos", "tipo": "full", "dias": [5], "ejercicios": [{"ejercicio": "Curl con barra", "series": [{"peso_kg": 12, "reps": 12, "veces": 3}]}]}"#),
            ]),
            FakeProviderServer.text("Puse la nota y te propuse Brazos."))
        let result = try await runner.run("Ajusta empuje y crea brazos")
        #expect(result.appliedChanges.count == 1 && result.proposedChanges.count == 1)

        let log = PersistentAgentChangeLog(context: context)
        let records = try context.fetch(FetchDescriptor<AgentChangeRecord>())
        #expect(records.count == 2)
        #expect(records.allSatisfy { $0.actorKind == "externalModel" })
        #expect(log.pending().count == 1)
        #expect(try context.fetchCount(FetchDescriptor<Routine>(predicate: #Predicate { $0.name == "Brazos" })) == 0)

        // La persona confirma la propuesta.
        let proposed = try #require(result.proposedChanges.first)
        _ = try toolbox.confirmar(proposed)
        #expect(try context.fetchCount(FetchDescriptor<Routine>(predicate: #Predicate { $0.name == "Brazos" })) == 1)
        // Y deshace la nota.
        let applied = try #require(result.appliedChanges.first)
        try log.undo(applied)
        #expect(log.agentChanges().first { $0.id == applied }?.status == .undone)
    }

    @Test("Sin permiso de historial, registrar_sesion no se ejecuta")
    func deniedInApp() async throws {
        let context = try makeContext()
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        let server = FakeProviderServer()
        let settings = try connected(server, allow: [.routines])
        let toolbox = CenitToolbox(backend: SwiftDataToolBackend(context: context, app: nil, clock: FixedClock(now: canvasToday)),
                                   actor: try #require(settings.actor))
        server.enqueue(FakeProviderServer.toolCalls([("c1", "registrar_sesion", #"{"rutina": "Pierna", "inicio": "2026-10-21"}"#)]),
                       FakeProviderServer.text("No puedo."))
        let result = try await #require(settings.toolRunner(toolbox: toolbox)).run("Registra pierna")
        #expect(result.calls.first?.denied == true)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before)
        #expect(try context.fetchCount(FetchDescriptor<AgentChangeRecord>()) == 0)
    }

    @Test("Sin salud, el historial de la app sale sin pulso, calorías ni esfuerzo")
    func historyWithoutHealth() async throws {
        let context = try makeContext()
        let server = FakeProviderServer()
        let settings = try connected(server, allow: [.history])
        let toolbox = CenitToolbox(backend: SwiftDataToolBackend(context: context, app: nil, clock: FixedClock(now: canvasToday)),
                                   actor: try #require(settings.actor))
        let raw = toolbox.call("leer_historial", arguments: #"{"limite": 50}"#)
        #expect(raw.contains("pulso_medio") || raw.contains("kcal"))
        server.enqueue(FakeProviderServer.toolCalls([("c1", "leer_historial", #"{"limite": 50}"#)]), FakeProviderServer.text("ok"))
        _ = try await #require(settings.toolRunner(toolbox: toolbox)).run("¿Cómo voy?")
        let sent = try #require(server.requests.last?.messages.first { $0["role"] == "tool" }?["content"])
        for key in ["pulso_medio", "\"kcal\"", "\"esfuerzo\"", "\"rpe\""] { #expect(!sent.contains(key), "salió \(key)") }
        #expect(sent.contains("peso_kg"))
    }
}

@MainActor
@Suite("Importar y los textos de ayuda con el modelo externo")
struct ConnectorImportAppTests {
    @Test("Sin el modelo del iPhone, Importar lee con el proveedor y la pantalla lo dice")
    func importWithProvider() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text(#"{"formato": "cenit-1", "nombre": "Viaje", "semanas": 1, "dias": [{"nombre": "Hotel", "tipo": "full", "ejercicios": [{"nombre": "Sentadilla", "series": 3, "reps": "12"}]}]}"#))
        let settings = try connected(server, allow: [.routines])
        let reader = settings.planReader()
        let model = ImportModel(importer: PlanImporter(freeText: reader), library: { [] })
        await model.read("Hotel: sentadilla 3x12")
        #expect(model.step == .review)
        #expect(model.review?.plan.origin == .freeText(reader: .externalModel))
        #expect(ImportText.originTitle(.freeText(reader: .externalModel)).contains("proveedor") || AppLanguage.isEnglish)
        #expect(server.requestCount == 1)
    }

    @Test("Los errores del proveedor se dicen en la pantalla de Importar")
    func providerErrors() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.invalidKey)
        let settings = try connected(server, allow: [.routines])
        let model = ImportModel(importer: PlanImporter(freeText: settings.planReader()), library: { [] })
        await model.read("Hotel: sentadilla 3x12")
        #expect(model.readState == .failed(.provider(.invalidKey)))
        #expect(!ImportText.readError(.provider(.invalidKey)).isEmpty)
    }

    @Test("El interruptor del modelo del iPhone y quién redacta")
    func onDeviceSwitch() throws {
        let suite = "cenit.pruebas.modelos.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let previous = ConnectorServices.defaults
        ConnectorServices.defaults = defaults
        defer { ConnectorServices.defaults = previous }
        #expect(ConnectorServices.usesOnDeviceModel)
        ConnectorServices.usesOnDeviceModel = false
        #expect(!ConnectorServices.usesOnDeviceModel)
        // Sin el del iPhone y sin externo, Importar usa el lector del iPhone (que dice por qué no puede).
        #expect(ConnectorServices.freeTextReader().kind == .localModel)
    }
}
