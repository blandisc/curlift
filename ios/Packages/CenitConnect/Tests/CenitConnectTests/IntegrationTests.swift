import Testing
import Foundation
import CenitCore
import CenitImport
import CenitTools
import CenitInsights
@testable import CenitConnect
import CenitConnectTesting

let externalActor = AgentActor.externalModel(provider: "DeepSeek", model: "deepseek-chat")

@MainActor
func runner(_ server: FakeProviderServer, _ backend: FakeBackend, allowed: Set<DataCategory>, maxSteps: Int = 6) -> ExternalToolRunner {
    let chat = ConsentedChat(client: makeClient(server), ledger: ledger(allowed), provider: .deepSeek)
    return ExternalToolRunner(chat: chat, toolbox: CenitToolbox(backend: backend, actor: chat.actor), maxSteps: maxSteps)
}

@MainActor
@Suite("El bucle de herramientas con un modelo externo")
struct ToolLoopTests {
    @Test("Lee, cambia algo chico (aplicado), propone algo grande y contesta; todo con el actor externalModel")
    func readWriteAndPropose() async throws {
        let server = FakeProviderServer()
        let backend = FakeBackend(now: today)
        server.enqueue(
            FakeProviderServer.toolCalls([("c1", "leer_rutinas", #"{"rutina": "Empuje B"}"#)]),
            FakeProviderServer.toolCalls([
                ("c2", "modificar_rutina", #"{"rutina": "Empuje B", "cambios": [{"accion": "nota", "ejercicio": "press banca", "nota": "Pausa abajo"}]}"#),
                ("c3", "crear_rutina", #"{"nombre": "Brazos", "tipo": "full", "ejercicios": [{"ejercicio": "remo con mancuerna", "series": [{"peso_kg": 20, "reps": 12, "veces": 3}]}]}"#),
            ]),
            FakeProviderServer.text("Listo: puse la nota y te propuse Brazos; confírmala en Curlift."))
        let result = try await runner(server, backend, allowed: [.routines]).run("Ajusta mi empuje y créame brazos")
        #expect(result.text == "Listo: puse la nota y te propuse Brazos; confírmala en Curlift.")
        #expect(result.steps == 3)
        #expect(result.calls.map(\.tool) == ["leer_rutinas", "modificar_rutina", "crear_rutina"])
        #expect(result.appliedChanges.count == 1)
        #expect(result.proposedChanges.count == 1)
        // En el registro, con el actor externo.
        #expect(backend.log.allSatisfy { $0.actor == externalActor })
        #expect(!backend.storedRoutines.contains { $0.nombre == "Brazos" })
        // Las respuestas de las herramientas volvieron al modelo.
        let third = try #require(server.requests.last)
        #expect(third.messages.filter { $0["role"] == "tool" }.count == 3)
        // Solo se ofrecieron las herramientas de rutinas.
        #expect(!third.toolNames.contains("leer_historial"))

        // La persona confirma la propuesta; el agente puede deshacer lo chico.
        let proposed = try #require(result.proposedChanges.first)
        try backend.confirm(proposed)
        #expect(backend.storedRoutines.contains { $0.nombre == "Brazos" })
        let applied = try #require(result.appliedChanges.first)
        let undo = runner(server, backend, allowed: [.routines])
        server.enqueue(FakeProviderServer.toolCalls([("c4", "deshacer_cambio", "{\"cambio_id\": \"\(applied.uuidString)\"}")]),
                       FakeProviderServer.text("Deshecho."))
        let undone = try await undo.run("Deshaz la nota")
        #expect(undone.calls.first?.changeStatus == "undone")
        #expect(backend.log.first { $0.id == applied }?.status == .undone)
    }

    @Test("Una herramienta sin permiso no se ejecuta: el modelo recibe sin_permiso y nada cambia")
    func deniedToolIsNotRun() async throws {
        let server = FakeProviderServer()
        let backend = FakeBackend(now: today)
        server.enqueue(
            FakeProviderServer.toolCalls([("c1", "registrar_sesion", #"{"rutina": "Pierna", "inicio": "2026-10-21"}"#)]),
            FakeProviderServer.text("No tengo permiso."))
        let result = try await runner(server, backend, allowed: [.routines]).run("Registra pierna de ayer")
        #expect(result.calls.first?.denied == true)
        #expect(backend.log.isEmpty && backend.storedSessions.isEmpty)
        let toolMessage = try #require(server.requests.last?.messages.first { $0["role"] == "tool" })
        #expect(toolMessage["content"]?.contains("sin_permiso") == true)
    }

    @Test("Tope de pasos: la última vuelta va sin herramientas y el bucle termina")
    func stepLimit() async throws {
        let server = FakeProviderServer()
        server.respond { request in
            request.json?["tool_choice"] as? String == "none"
                ? FakeProviderServer.text("Me detengo aquí.")
                : FakeProviderServer.toolCalls([("c\(UUID().uuidString.prefix(4))", "leer_rutinas", "{}")])
        }
        let result = try await runner(server, FakeBackend(now: today), allowed: [.routines], maxSteps: 3).run("Lee todo")
        #expect(result.steps == 3)
        #expect(result.reachedStepLimit)
        #expect(result.text == "Me detengo aquí.")
        #expect(server.requestCount == 3)
    }

    @Test("Si la persona quita un permiso, la conversación con esos datos ya no sale")
    func revokedConsentStopsTheConversation() async throws {
        let server = FakeProviderServer()
        let backend = backendWithHealth()
        let ledger = ledger([.routines, .history])
        let chat = ConsentedChat(client: makeClient(server), ledger: ledger, provider: .deepSeek)
        let runner = ExternalToolRunner(chat: chat, toolbox: CenitToolbox(backend: backend, actor: chat.actor))
        server.enqueue(FakeProviderServer.toolCalls([("c1", "leer_historial", "{}")]), FakeProviderServer.text("Llevas 1 sesión."))
        let first = try await runner.run("¿Cómo voy?")
        ledger.revoke(.history, for: "deepseek")
        let before = server.requestCount
        await #expect(throws: ConnectError.consentRequired([.history])) { try await runner.run("¿Y la semana?", history: first.messages) }
        #expect(server.requestCount == before)
    }

    /// Para cada combinación de permisos, el modelo pide **todas** las herramientas: se revisa todo lo que llegó al
    /// servidor y lo que cambió en Cénit.
    @Test("Exhaustiva: con cada combinación de permisos, nada sale ni se ejecuta sin permiso", arguments: [
        Set<DataCategory>(), [.routines], [.history], [.health], [.routines, .history], [.routines, .health], [.history, .health],
        [.routines, .history, .health],
    ])
    func nothingLeaksWithoutConsent(_ allowed: Set<DataCategory>) async throws {
        let server = FakeProviderServer()
        let backend = backendWithHealth()
        let all: [(String, String, String)] = [
            ("h1", "leer_historial", "{}"), ("h2", "leer_records", "{}"), ("h3", "leer_semana", "{}"),
            ("h4", "registrar_sesion", #"{"rutina": "Pierna", "inicio": "2026-10-21"}"#),
            ("r1", "leer_rutinas", "{}"), ("r2", "leer_programa", "{}"), ("r3", "leer_cambios", "{}"),
            ("r4", "mover_plan", #"{"desde": 4, "hasta": 5}"#),
        ]
        server.enqueue(FakeProviderServer.toolCalls(all), FakeProviderServer.text("fin"))
        let result = try await runner(server, backend, allowed: allowed).run("Todo")
        let redactor = DataRedactor(allowed: allowed)
        // Lo que se ejecutó es exactamente lo permitido.
        for call in result.calls {
            let tool = try #require(CenitToolName(rawValue: call.tool))
            #expect(call.denied == !redactor.permits(tool), "\(call.tool) con \(allowed)")
        }
        #expect(backend.storedSessions.count == (allowed.contains(.history) ? 2 : 1))
        #expect(backend.storedRoutines.first { $0.id == "empuje-b" }?.dias == (allowed.contains(.routines) ? [5] : [4]))
        // Lo que llegó al servidor.
        let bodies = server.requests.map(\.bodyText).joined(separator: "\n")
        let toolText = server.requests.flatMap(\.messages).filter { $0["role"] == "tool" }.compactMap { $0["content"] }.joined()
        if !allowed.contains(.history) { #expect(!toolText.contains(Marks.history), "salió historial con \(allowed)") }
        if !allowed.contains(.health) {
            for mark in ["pulso_medio", "413", "veryHard", "8.5", "\"kcal\"", "\"esfuerzo\""] {
                #expect(!toolText.contains(mark), "salió \(mark) con \(allowed)")
            }
        } else if allowed.contains(.history) {
            #expect(toolText.contains("veryHard"))
        }
        if !allowed.contains(.routines) { #expect(!toolText.contains("Pausa") && !toolText.contains("\"nombre_en\":\"Push B\"")) }
        // Las herramientas ofrecidas: solo las permitidas.
        for request in server.requests {
            #expect(Set(request.toolNames) == Set(redactor.offeredTools.map(\.rawValue)))
        }
        _ = bodies
    }
}

@Suite("Importar con el modelo externo")
struct ExternalImportTests {
    static let reply = #"{"formato": "cenit-1", "nombre": "Torso", "semanas": 1, "dias": [{"nombre": "Torso", "tipo": "empuje", "ejercicios": [{"nombre": "Press banca", "series": 4, "reps": "6"}]}]}"#

    @Test("Con permiso de rutinas: manda las instrucciones y el texto, pide JSON y lee el plan")
    func imports() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text(Self.reply))
        let chat = ConsentedChat(client: makeClient(server), ledger: ledger([.routines]), provider: .deepSeek)
        let reader = ExternalModelReader.connected(chat)
        guard case .plan(let plan) = await PlanImporter(freeText: reader).read("Lunes: press banca 4x6") else {
            Issue.record("Se esperaba el plan")
            return
        }
        #expect(plan.origin == .freeText(reader: .externalModel))
        #expect(plan.routines.first?.exercises.first?.name == "Press banca")
        let request = try #require(server.requests.first)
        #expect(request.messages.last?["content"] == "Lunes: press banca 4x6")
        #expect(request.messages.first?["content"]?.contains("cenit-1") == true)
        #expect((request.json?["response_format"] as? [String: Any])?["type"] as? String == "json_object")
        // El registro de agentes lo marca como externo.
        let change = plan.agentChange(routineKeys: ["torso"], programKey: nil, date: today, modelName: reader.modelName)
        #expect(change?.actor == .externalModel(provider: "DeepSeek/deepseek-chat", model: "DeepSeek/deepseek-chat"))
    }

    @Test("Sin permiso no sale nada; los errores del proveedor llegan claros")
    func consentAndErrors() async {
        let server = FakeProviderServer()
        let none = ExternalModelReader.connected(ConsentedChat(client: makeClient(server), ledger: ConsentLedger(), provider: .deepSeek))
        guard case .failed(.consentRequired) = await PlanImporter(freeText: none).read("Lunes: sentadilla") else {
            Issue.record("Se esperaba pedir permiso")
            return
        }
        #expect(server.requestCount == 0)
        server.enqueue(FakeProviderServer.insufficientBalance)
        let reader = ExternalModelReader.connected(ConsentedChat(client: makeClient(server), ledger: ledger([.routines]), provider: .deepSeek))
        guard case .failed(.provider(.noCredit)) = await PlanImporter(freeText: reader).read("Lunes: sentadilla") else {
            Issue.record("Se esperaba sin saldo")
            return
        }
    }
}

@Suite("Textos de ayuda con el modelo externo")
struct ExternalInsightsTests {
    static let summary = makeSummary()

    @Test("El resumen del Fin pasa por la revisión de Insights y no lleva datos de salud sin permiso")
    @MainActor
    func summary() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text("\"Hiciste las 19 series en 56 min.\""))
        let chat = ConsentedChat(client: makeClient(server), ledger: ledger([.history]), provider: .deepSeek)
        let insights = Insights(writer: ExternalInsights(chat: chat), context: .spanish)
        let text = await insights.workoutSummary(WorkoutInsightInput(summary: Self.summary))
        #expect(text.source == .externalModel)
        #expect(text.text == "Hiciste las 19 series en 56 min.")
        let body = try #require(server.requests.first?.bodyText)
        #expect(!body.contains("137") && !body.contains("413"))
    }

    @Test("Un número inventado tumba el texto y queda la plantilla")
    @MainActor
    func guardKeepsTemplate() async {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text("Levantaste 9999 kg."))
        let chat = ConsentedChat(client: makeClient(server), ledger: ledger([.history]), provider: .deepSeek)
        let text = await Insights(writer: ExternalInsights(chat: chat), context: .spanish).workoutSummary(WorkoutInsightInput(summary: Self.summary))
        #expect(text.source == .template)
    }

    @Test("Sin permiso de historial no se pide nada")
    func noHistoryNoRequest() async {
        let server = FakeProviderServer()
        let provider = ExternalInsights(chat: ConsentedChat(client: makeClient(server), ledger: ledger([.routines]), provider: .deepSeek))
        #expect(await provider.workoutSummary(WorkoutInsightInput(summary: Self.summary), context: .spanish) == nil)
        #expect(await provider.quickNotes(NotesInsightInput(exercise: "Press banca"), context: .spanish) == nil)
        #expect(server.requestCount == 0)
    }

    @Test("Sustitutos y notas: JSON con nombres de la lista")
    func alternativesAndNotes() async {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text(#"{"ejercicios": ["Press con mancuernas", "Inventado"]}"#),
                       FakeProviderServer.text(#"{"notas": ["Me faltaron reps", "Bajar lento", "Más descanso"]}"#))
        let provider = ExternalInsights(chat: ConsentedChat(client: makeClient(server), ledger: ledger([.routines, .history]), provider: .deepSeek))
        let input = AlternativesInsightInput(original: "Press banca", reason: .busy,
                                             candidates: [AlternativeCandidate(key: "db-press", name: "Press con mancuernas"),
                                                          AlternativeCandidate(key: "dips", name: "Fondos")])
        #expect(await provider.alternatives(input, context: .spanish) == ["db-press"])
        let notes = await provider.quickNotes(NotesInsightInput(exercise: "Press banca", lastSet: NoteSetFacts(weight: 100, reps: 5, targetReps: 6, rpe: 9.5)),
                                              context: .spanish)
        #expect(notes?.count == 3)
        // Sin salud, el RPE de la serie no salió.
        #expect(server.requests.last?.bodyText.contains("RPE") == false)
    }
}
