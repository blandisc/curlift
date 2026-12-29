import Testing
import Foundation
import Synchronization
@testable import CenitImport

/// El lector del modelo externo con un transporte falso: nada sale a la red.
@Suite("Importar con un modelo externo")
struct ExternalReaderTests {
    static let reply = """
    Claro, aquí está tu plan:
    ```json
    {"formato": "cenit-1", "nombre": "Torso y pierna", "semanas": 1, "dias": [
      {"nombre": "Torso", "tipo": "empuje", "ejercicios": [{"nombre": "Press banca", "series": 4, "reps": "6", "peso_kg": 80}]}
    ]}
    ```
    """

    /// Cuenta las llamadas y guarda lo que se mandó.
    final class Recorder: Sendable {
        let prompts = Mutex<[ExternalPlanPrompt]>([])
        var count: Int { prompts.withLock { $0.count } }
    }

    @Test("Con permiso, manda el texto y lee el bloque cenit-1 de la respuesta")
    func readsTheReply() async throws {
        let recorder = Recorder()
        let reader = ExternalModelReader(provider: "deepseek", model: "deepseek-chat", hasConsent: true) { prompt in
            recorder.prompts.withLock { $0.append(prompt) }
            return Self.reply
        }
        #expect(reader.availability() == .available)
        let plan = try await reader.read("Lunes: press banca 4x6 con 80")
        #expect(plan.origin == .freeText(reader: .externalModel))
        #expect(plan.routines.first?.exercises.first?.name == "Press banca")
        let sent = try #require(recorder.prompts.withLock { $0.first })
        #expect(sent.text == "Lunes: press banca 4x6 con 80")
        #expect(sent.instructions.contains("cenit-1"))
        #expect(reader.modelName == "deepseek/deepseek-chat")
    }

    @Test("Sin permiso no llama al proveedor")
    func noConsentNoCall() async {
        let recorder = Recorder()
        let reader = ExternalModelReader(provider: "deepseek", model: "deepseek-chat", hasConsent: false) { prompt in
            recorder.prompts.withLock { $0.append(prompt) }
            return Self.reply
        }
        await #expect(throws: PlanReadError.consentRequired) { try await reader.read("plan") }
        let importer = PlanImporter(freeText: reader)
        guard case .failed(.consentRequired) = await importer.read("Lunes: sentadilla 5x5") else {
            Issue.record("Se esperaba pedir permiso")
            return
        }
        #expect(recorder.count == 0)
    }

    @Test("El importador usa el permiso del lector")
    func importerUsesReaderConsent() async {
        let reader = ExternalModelReader(provider: "deepseek", model: "deepseek-chat", hasConsent: true) { _ in Self.reply }
        guard case .plan(let plan) = await PlanImporter(freeText: reader).read("Lunes: press banca") else {
            Issue.record("Con permiso, sí")
            return
        }
        #expect(plan.routines.count == 1)
    }

    @Test("Sin el bloque marcado lee el primer objeto con días; sin nada, falla")
    func unmarkedAndGarbage() throws {
        let unmarked = #"{"nombre": "X", "dias": [{"nombre": "Pierna", "tipo": "pierna", "ejercicios": [{"nombre": "Sentadilla", "series": 3, "reps": "5"}]}]}"#
        #expect(try ExternalModelReader.plan(fromReply: unmarked).routines.first?.name == "Pierna")
        #expect(throws: PlanReadError.modelFailed) { try ExternalModelReader.plan(fromReply: "No puedo ayudarte con eso.") }
    }

    @Test("Los problemas del proveedor llegan tal cual")
    func providerProblems() async {
        let reader = ExternalModelReader(provider: "deepseek", model: "deepseek-chat", hasConsent: true) { _ throws(PlanReadError) in
            throw .provider(.noCredit)
        }
        await #expect(throws: PlanReadError.provider(.noCredit)) { try await reader.read("plan") }
    }
}
