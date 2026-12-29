import Testing
import Foundation
import CenitCore
import CenitTools
import CenitInsights
@testable import CenitConnect
import CenitConnectTesting

/// Marcas que solo existen en el historial (97.5 kg × 6) y en los datos de salud (pulso 137, 413 kcal, esfuerzo muy duro,
/// RPE 8.5): si aparecen en algo que salió, salió sin permiso.
enum Marks {
    static let history = "97.5"
    static let health = ["pulso_medio", "413", "veryHard", "8.5", "\"rpe\"", "esfuerzo", "kcal"]
}

@MainActor
func backendWithHealth() -> FakeBackend {
    let backend = FakeBackend(now: today)
    let date = today.addingTimeInterval(-7 * 86_400)
    backend.storedSessions.append(SesionOut(
        id: SesionOut.id(startedAt: date), rutinaId: "empuje-b", rutina: "Empuje B", tipo: "empuje", inicio: date,
        fin: date.addingTimeInterval(3600), minutos: 60, terminadaAntes: false, esfuerzo: "veryHard", kcal: 413, pulsoMedio: 137,
        nota: nil, origen: "app",
        ejercicios: [.init(ejercicioId: "bench-press", nombre: "Press banca", nombreEn: "Bench press",
                           series: [SerieHechaOut(tipo: "normal", lado: "both", pesoKg: 97.5, reps: 6, rpe: 8.5, origen: "manual")])]))
    return backend
}

let today: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
    return calendar.date(from: DateComponents(year: 2026, month: 10, day: 22, hour: 9, minute: 41))!
}()


/// Un resumen del Fin (WorkoutSummary no tiene init público: se arma desde JSON).
func makeSummary(done: Int = 19, duration: Double = 3360) -> WorkoutSummary {
    let start = today.timeIntervalSinceReferenceDate
    let json = """
    {"routineName": "Empuje B", "startedAt": \(start), "endedAt": \(start + duration), "duration": \(duration),
     "workingSetsDone": \(done), "workingSetsPlanned": 19, "volume": 8400, "records": [], "highlights": [], "exercises": [],
     "endedEarly": false, "countsAsCompleted": true, "effort": "veryHard",
     "health": {"activeKilocalories": 413, "averageHeartRate": 137}}
    """
    return try! JSONDecoder().decode(WorkoutSummary.self, from: Data(json.utf8))
}

func ledger(_ categories: Set<DataCategory>, provider: ConnectorProvider = .deepSeek) -> ConsentLedger {
    let ledger = ConsentLedger()
    for category in categories {
        if category == .health { try? ledger.allowHealth(for: provider.consentKey, accepting: .current) }
        else { try? ledger.allow(category, for: provider.consentKey) }
    }
    return ledger
}

@Suite("Permisos")
struct ConsentLedgerTests {
    @Test("Por proveedor y por tipo; salud aparte y explícita")
    func perProviderAndCategory() throws {
        let ledger = ConsentLedger()
        #expect(ledger.allowed(for: "deepseek").isEmpty)
        try ledger.allow(.routines, for: "deepseek")
        #expect(ledger.allowed(for: "deepseek") == [.routines])
        #expect(ledger.allowed(for: "openai").isEmpty)
        #expect(throws: ConsentError.healthNeedsExplicitConsent) { try ledger.allow(.health, for: "deepseek") }
        #expect(!ledger.isAllowed(.health, for: "deepseek"))
        let outdated = HealthConsentStatement(version: 0, spanish: "viejo", english: "old")
        #expect(throws: ConsentError.outdatedStatement) { try ledger.allowHealth(for: "deepseek", accepting: outdated) }
        try ledger.allowHealth(for: "deepseek", accepting: .current)
        #expect(ledger.isAllowed(.health, for: "deepseek"))
        #expect(ledger.history.last?.statementVersion == HealthConsentStatement.current.version)
    }

    @Test("Quitar y quitar todo; queda el historial de lo que aceptó")
    func revoke() throws {
        let ledger = ConsentLedger()
        try ledger.allow(.routines, for: "deepseek")
        try ledger.allow(.history, for: "deepseek")
        try ledger.allowHealth(for: "deepseek", accepting: .current)
        ledger.revoke(.history, for: "deepseek")
        #expect(ledger.allowed(for: "deepseek") == [.routines, .health])
        ledger.revokeAll(for: "deepseek")
        #expect(ledger.allowed(for: "deepseek").isEmpty)
        #expect(ledger.history.count == 6)
    }

    @Test("Se guarda y se vuelve a leer")
    func persists() throws {
        let storage = InMemoryConsentStorage()
        try ConsentLedger(storage: storage).allow(.history, for: "openai")
        #expect(ConsentLedger(storage: storage).allowed(for: "openai") == [.history])
    }
}

@Suite("El filtro (DataRedactor)")
struct RedactorTests {
    @Test("Solo se ofrecen las herramientas con permiso")
    func offeredTools() {
        #expect(DataRedactor(allowed: []).offeredTools.isEmpty)
        let routines = DataRedactor(allowed: [.routines]).offeredTools
        #expect(routines.contains(.leerRutinas) && routines.contains(.modificarRutina))
        #expect(!routines.contains(.leerHistorial) && !routines.contains(.leerSemana) && !routines.contains(.registrarSesion))
        let history = DataRedactor(allowed: [.history]).offeredTools
        #expect(Set(history) == [.leerHistorial, .leerRecords, .registrarSesion])
        #expect(DataRedactor(allowed: [.routines, .history]).offeredTools.count == CenitToolName.allCases.count)
        // Salud sola no abre ninguna herramienta.
        #expect(DataRedactor(allowed: [.health]).offeredTools.isEmpty)
    }

    @Test("Sin salud se quitan pulso, calorías, esfuerzo y el RPE de lo hecho; el RPE meta de una rutina se queda")
    @MainActor
    func stripsHealth() throws {
        let tools = CenitToolbox(backend: backendWithHealth(), actor: .externalModel(provider: "DeepSeek", model: "deepseek-chat"))
        let raw = tools.call("leer_historial", arguments: "{}")
        for mark in ["pulso_medio", "413", "veryHard", "8.5"] { #expect(raw.contains(mark)) }
        let redacted = try #require(DataRedactor(allowed: [.history]).redact(.leerHistorial, result: raw))
        for mark in Marks.health { #expect(!redacted.contains(mark), "salió \(mark)") }
        #expect(redacted.contains(Marks.history))
        // Con salud, todo.
        let full = try #require(DataRedactor(allowed: [.history, .health]).redact(.leerHistorial, result: raw))
        for mark in ["pulso_medio", "413", "veryHard", "8.5"] { #expect(full.contains(mark)) }
        // Sin permiso, nada.
        #expect(DataRedactor(allowed: [.routines]).redact(.leerHistorial, result: raw) == nil)
        // El RPE meta de una rutina es parte del plan.
        let routine = #"{"ok": true, "resultado": {"rutinas": [{"ejercicios": [{"series": [{"peso_kg": 100, "reps": 6, "rpe": 8}]}]}]}}"#
        #expect(DataRedactor(allowed: [.routines]).redact(.leerRutinas, result: routine)?.contains("\"rpe\":8") == true)
        // La semana: sin salud, sin kcal.
        let week = tools.call("leer_semana", arguments: "{}")
        let cleanWeek = try #require(DataRedactor(allowed: [.routines, .history]).redact(.leerSemana, result: week))
        #expect(week.contains("meta_kcal") && !cleanWeek.contains("kcal"))
    }

    @Test("Las notas no salen con ningún permiso, y lo que no se entiende tampoco")
    func neverNotes() throws {
        let raw = #"{"ok":true,"resultado":{"rutinas":[{"nombre":"Empuje","ejercicios":[{"nota":"SECRETO","nota_en":"SECRETO","ejercicio_id":"press"}]}],"nota":"SECRETO"}}"#
        for allowed in [Set<DataCategory>([.routines]), [.routines, .history, .health]] {
            let clean = try #require(DataRedactor(allowed: allowed).redact(.leerRutinas, result: raw))
            #expect(!clean.contains("SECRETO") && !clean.contains("nota") && clean.contains("Empuje"))
        }
        #expect(DataRedactor(allowed: [.routines, .history, .health]).redact(.leerRutinas, result: "SECRETO, sin formato") == nil)
    }

    @Test("Los textos de ayuda: sin historial nada; sin salud sin pulso, calorías, esfuerzo ni RPE")
    func insightInputs() {
        let summary = makeSummary()
        let input = WorkoutInsightInput(summary: summary)
        #expect(DataRedactor(allowed: [.routines]).workoutSummary(input) == nil)
        let clean = DataRedactor(allowed: [.history]).workoutSummary(input)
        #expect(clean?.summary.health == nil && clean?.summary.effort == nil)
        #expect(DataRedactor(allowed: [.history, .health]).workoutSummary(input) == input)
        let notes = NotesInsightInput(exercise: "Press banca", lastSet: NoteSetFacts(weight: 100, reps: 6, rpe: 9))
        #expect(DataRedactor(allowed: [.history]).quickNotes(notes)?.lastSet?.rpe == nil)
        let alternatives = AlternativesInsightInput(original: "Press banca", reason: .busy, candidates: [AlternativeCandidate(key: "a", name: "A")])
        #expect(DataRedactor(allowed: [.routines]).alternatives(alternatives) == nil)
        #expect(DataRedactor(allowed: [.routines, .history]).alternatives(alternatives) != nil)
    }
}

@Suite("La puerta de salida (ConsentedChat)")
struct ConsentedChatTests {
    @Test("Datos sin permiso: lanza y no manda nada")
    func refusesWithoutConsent() async {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text("no debería llegar"))
        let chat = ConsentedChat(client: makeClient(server), ledger: ledger([.routines]), provider: .deepSeek)
        await #expect(throws: ConnectError.consentRequired([.history])) {
            try await chat.send([.instructions("x"), .data("historial", [.history])])
        }
        await #expect(throws: ConnectError.consentRequired([.history])) {
            try await chat.send([.userText("hola")], tools: [.leerHistorial])
        }
        #expect(server.requestCount == 0)
    }

    @Test("Instrucciones y lo que escribió la persona no piden permiso de datos")
    func plainTextNeedsNothing() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.text("ok"))
        let chat = ConsentedChat(client: makeClient(server), ledger: ConsentLedger(), provider: .deepSeek)
        #expect(try await chat.send([.instructions("x"), .userText("hola")]).text == "ok")
    }

    @Test("Otro proveedor no hereda los permisos")
    func consentIsPerProvider() async {
        let server = FakeProviderServer()
        let chat = ConsentedChat(client: makeClient(server, provider: .openAI), ledger: ledger([.routines, .history, .health]),
                                 provider: .openAI)
        await #expect(throws: ConnectError.self) { try await chat.send([.data("x", [.routines])]) }
        #expect(server.requestCount == 0)
    }
}
