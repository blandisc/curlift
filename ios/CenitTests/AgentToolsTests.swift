import Testing
import Foundation
import SwiftData
import AppIntents
import CenitCore
import CenitTools
@testable import Cenit
#if canImport(FoundationModels)
import FoundationModels
#endif

// La capa de herramientas sobre SwiftData: lectura, escritura con su registro, deshacer, lo grande que queda
// propuesto, los errores, un modelo falso que llama herramientas en secuencia, el modelo del teléfono y los App Intents.

private let agent = AgentActor.externalModel(provider: "deepseek", model: "deepseek-chat")

@MainActor
private func tools(_ context: ModelContext, actor: AgentActor = agent, app: AppModel? = nil) -> (CenitToolbox, SwiftDataToolBackend) {
    let backend = SwiftDataToolBackend(context: context, app: app, clock: FixedClock(now: canvasToday))
    return (CenitToolbox(backend: backend, actor: actor), backend)
}

@MainActor
private func routine(_ key: String, _ context: ModelContext) throws -> Routine {
    try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
}

@MainActor
private func records(_ context: ModelContext) throws -> [AgentChangeRecord] {
    try context.fetch(FetchDescriptor<AgentChangeRecord>())
}

@MainActor
@Suite("Herramientas sobre SwiftData: lectura")
struct AgentToolsReadTests {
    @Test("leer_rutinas trae las cinco rutinas con días, ejercicios y series en kilos")
    func routines() throws {
        let (toolbox, _) = tools(try makeContext())
        let out = try toolbox.leerRutinas(LeerRutinasInput())
        #expect(out.unidad == "kg")
        #expect(out.rutinas.count == 5)
        let push = try #require(out.rutinas.first { $0.id == Seed.pushKey })
        #expect(push.dias == [4])
        #expect(push.nombreEn == "Push B")
        let bench = try #require(push.ejercicios.first)
        #expect(bench.ejercicioId == "bench-press")
        #expect(bench.series.filter { $0.tipo == "warmup" }.count == 2)
        #expect(bench.series.last?.pesoKg == 100)
        #expect(try toolbox.leerRutinas(LeerRutinasInput(rutina: "push")).rutinas.map(\.id) == [Seed.pushKey])
    }

    @Test("leer_historial y leer_records salen de lo guardado")
    func historyAndRecords() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let history = try toolbox.leerHistorial(LeerHistorialInput(ejercicio: "press banca", limite: 200))
        let workouts = try context.fetch(FetchDescriptor<Workout>()).filter { workout in
            workout.endedAt != nil && workout.sortedSets.contains { $0.exercise?.key == "bench-press" }
        }
        #expect(history.total == workouts.count)
        #expect(history.sesiones.first.map { $0.inicio >= $0.fin ?? $0.inicio } == false)
        let heaviest = workouts.flatMap(\.sortedSets).filter { $0.exercise?.key == "bench-press" && $0.kind.countsForRecords }
            .map(\.weight).max()
        let bench = try #require(try toolbox.leerRecords(LeerRecordsInput(ejercicio: "Bench press")).records.first)
        #expect(bench.pesoMaximo?.pesoKg == heaviest)
        #expect(bench.unoRm != nil)
    }

    @Test("leer_semana dice lo mismo que Hoy: lo hecho y lo que toca hoy")
    func week() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let week = try toolbox.leerSemana(LeerSemanaInput())
        #expect(week.inicio == "2026-10-19")
        #expect(week.hoy == "2026-10-22")
        let hoy = HoyData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
                          workouts: try context.fetch(FetchDescriptor<Workout>()), program: ProgramStore.active(in: context))
        for (day, data) in zip(week.dias, hoy.days) {
            if data.kind == .done { #expect(day.estado == "hecho") }
        }
        let today = try #require(week.dias.first { $0.fecha == week.hoy })
        #expect(today.estado == "hoy")
        #expect(today.toca?.rutinaId == Seed.pushKey)
        #expect(week.resumen.entrenamientos == week.dias.flatMap(\.hechas).count)
    }
}

@MainActor
@Suite("Herramientas sobre SwiftData: escritura, registro y deshacer")
struct AgentToolsWriteTests {
    let sets = [SerieIn(pesoKg: 20, reps: 12, veces: 3)]

    @Test("crear_rutina queda propuesta; confirmar la crea con sus series; deshacer la borra")
    func createConfirmUndo() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let out = try toolbox.crearRutina(CrearRutinaInput(nombre: "Hotel", tipo: "full", dias: [1], ejercicios: [
            EjercicioIn(ejercicio: "sentadilla", series: sets),
            EjercicioIn(ejercicio: "plank", series: [SerieIn(tipo: "timed", segundos: 45, veces: 2)]),
        ], nota: "Para el viaje"))
        #expect(out.cambio.estado == "proposed")
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 5)
        let record = try #require(try records(context).first)
        #expect(record.statusRaw == "proposed")
        #expect(record.actorKind == "externalModel")
        #expect(record.tool == "crear_rutina")
        #expect(PersistentAgentChangeLog(context: context).pending().count == 1)

        _ = try toolbox.confirmar(UUID(uuidString: out.cambio.id)!)
        let made = try routine(out.rutina.id, context)
        #expect(made.name == "Hotel")
        #expect(made.weekdays == [1])
        #expect(made.sortedItems.map { $0.exercise?.key } == ["squat", "plank"])
        #expect(made.sortedItems[1].sortedSets.allSatisfy { $0.kind == .timed && $0.seconds == 45 })
        #expect(try routine(Seed.legsKey, context).weekdays.isEmpty)

        _ = try toolbox.deshacerCambio(DeshacerCambioInput(cambioId: out.cambio.id))
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 5)
        #expect(try routine(Seed.legsKey, context).weekdays == [1])
    }

    @Test("Rechazar no toca nada")
    func reject() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let out = try toolbox.crearRutina(CrearRutinaInput(nombre: "X", tipo: "full", ejercicios: [EjercicioIn(ejercicio: "squat", series: sets)]))
        let rejected = try toolbox.rechazar(UUID(uuidString: out.cambio.id)!)
        #expect(rejected.estado == "rejected")
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 5)
    }

    @Test("modificar_rutina: series se aplica, conserva la regla y se deshace; quitar queda propuesto")
    func modify() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let push = try routine(Seed.pushKey, context)
        let rule = push.sortedItems[0].progression
        push.sortedItems[0].trainingMax = 110
        let out = try toolbox.modificarRutina(ModificarRutinaInput(rutina: "Empuje B", cambios: [
            CambioEjercicioIn(accion: "series", ejercicio: "press banca",
                              series: [SerieIn(tipo: "warmup", pesoKg: 60, reps: 10), SerieIn(pesoKg: 102.5, reps: 5, veces: 4)]),
        ]))
        #expect(out.cambio.estado == "applied")
        let bench = push.sortedItems[0]
        #expect(bench.sortedSets.map(\.weight) == [60, 102.5, 102.5, 102.5, 102.5])
        #expect(rule != nil && bench.progression == rule)
        #expect(bench.trainingMax == 110, "Cambiar las series no borra el Training Max")
        #expect(bench.pinnedNote == "agarre a un puño del anillo")

        _ = try toolbox.deshacerCambio(DeshacerCambioInput(cambioId: out.cambio.id))
        #expect(push.sortedItems[0].sortedSets.map(\.weight) == [60, 80, 100, 100, 100, 100])

        let large = try toolbox.modificarRutina(ModificarRutinaInput(rutina: Seed.pushKey, cambios: [
            CambioEjercicioIn(accion: "quitar", ejercicio: "fondos"),
        ]))
        #expect(large.cambio.estado == "proposed")
        #expect(push.sortedItems.contains { $0.exercise?.key == "dips" })
        _ = try toolbox.confirmar(UUID(uuidString: large.cambio.id)!)
        #expect(!push.sortedItems.contains { $0.exercise?.key == "dips" })
    }

    @Test("Deshacer no pisa lo que la persona cambió después")
    func undoConflict() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let out = try toolbox.modificarRutina(ModificarRutinaInput(rutina: "Pierna", nombre: "Pierna pesada"))
        try routine(Seed.legsKey, context).name = "Mi pierna"
        let response = toolbox.call("deshacer_cambio", arguments: "{\"cambio_id\": \"\(out.cambio.id)\"}")
        #expect(response.contains("\"codigo\":\"conflicto\""))
        #expect(try routine(Seed.legsKey, context).name == "Mi pierna")
    }

    @Test("mover_plan mueve el jueves al viernes; con día ocupado intercambia; se deshace")
    func move() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let out = try toolbox.moverPlan(MoverPlanInput(desde: 4, hasta: 5))
        #expect(out.cambio.estado == "applied")
        #expect(try routine(Seed.pushKey, context).weekdays == [5])
        let friday = try toolbox.leerSemana(LeerSemanaInput()).dias[4]
        #expect(friday.toca?.rutinaId == Seed.pushKey)
        _ = try toolbox.deshacerCambio(DeshacerCambioInput(cambioId: out.cambio.id))
        #expect(try routine(Seed.pushKey, context).weekdays == [4])

        _ = try toolbox.moverPlan(MoverPlanInput(hasta: 6, rutina: "Empuje B"))
        #expect(try routine(Seed.pushKey, context).weekdays == [6])
        #expect(try routine(Seed.pullKey, context).weekdays == [2, 4])
    }

    @Test("registrar_sesion guarda la sesión con origen agent, cuenta para récords y se deshace")
    func logSession() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        let out = try toolbox.registrarSesion(RegistrarSesionInput(rutina: "Pierna", inicio: "2026-10-21T18:30:00-06:00", minutos: 50,
                                                                   esfuerzo: "hard", ejercicios: [
            EjercicioHechoIn(ejercicio: "squat", series: [SerieIn(pesoKg: 140, reps: 5, veces: 3)]),
        ]))
        #expect(out.cambio.estado == "applied")
        let start = try #require(SesionOut.start(of: out.sesion.id))
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start })).first)
        #expect(workout.routineKey == Seed.legsKey)
        #expect(workout.effort == .hard)
        #expect(workout.sortedSets.count == 3)
        #expect(workout.sortedSets.allSatisfy { $0.repSource == .agent && $0.exercise?.key == "squat" })
        let logged = try toolbox.leerHistorial(LeerHistorialInput(desde: "2026-10-21", hasta: "2026-10-21", rutina: "Pierna"))
        #expect(logged.sesiones.first?.origen == "agente")
        #expect(try toolbox.leerRecords(LeerRecordsInput(ejercicio: "squat")).records.first?.pesoMaximo?.pesoKg == 140)

        _ = try toolbox.deshacerCambio(DeshacerCambioInput(cambioId: out.cambio.id))
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before)
    }

    @Test("registrar_sesion sin ejercicios registra la rutina como estaba planeada")
    func logAsPlanned() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let out = try toolbox.registrarSesion(RegistrarSesionInput(rutina: "Tirón A", inicio: "2026-10-20"))
        let planned = try routine(Seed.pullKey, context).sortedItems.flatMap(\.sortedSets).count
        #expect(out.sesion.ejercicios.flatMap(\.series).count == planned)
        #expect(Calendar(identifier: .gregorian).component(.hour, from: out.sesion.inicio) >= 0)
    }

    @Test("empezar_sesion abre la de hoy, no abre dos y deshacer la descarta")
    func startSession() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let (toolbox, _) = tools(context, app: app)
        let out = try toolbox.empezarSesion(EmpezarSesionInput())
        #expect(out.sesion.rutinaId == Seed.pushKey)
        #expect(app.session?.routineKey == Seed.pushKey)
        #expect(app.isSessionPresented)
        #expect(toolbox.call("empezar_sesion", arguments: "{}").contains("sesion_abierta"))
        _ = try toolbox.deshacerCambio(DeshacerCambioInput(cambioId: out.cambio.id))
        #expect(app.session == nil)
        #expect(try context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })) == 0)
        app.close()
    }

    @Test("Errores claros: ejercicio desconocido con opciones, día fuera de rango y fecha futura")
    func errors() throws {
        let (toolbox, _) = tools(try makeContext())
        let unknown = toolbox.call("crear_rutina", arguments: #"{"nombre": "X", "tipo": "full", "ejercicios": [{"ejercicio": "press de troncos", "series": [{"reps": 5}]}]}"#)
        #expect(unknown.contains("ejercicio_desconocido"))
        #expect(toolbox.call("mover_plan", arguments: #"{"desde": 4, "hasta": 9}"#).contains("\"campo\":\"hasta\""))
        #expect(toolbox.call("registrar_sesion", arguments: #"{"rutina": "Pierna", "inicio": "2030-01-01"}"#).contains("\"campo\":\"inicio\""))
    }
}

// MARK: - Modelos

/// Un modelo falso con el formato de OpenAI: en cada turno mira lo que respondieron las herramientas y pide las siguientes.
@MainActor
private struct ScriptedModel {
    typealias Turn = ([OpenAITools.ToolMessage]) throws -> [OpenAITools.ToolCall]
    let turns: [Turn]

    func run(on toolbox: CenitToolbox) throws -> [[OpenAITools.ToolMessage]] {
        var replies: [[OpenAITools.ToolMessage]] = []
        var last: [OpenAITools.ToolMessage] = []
        for turn in turns {
            last = OpenAITools.run(try turn(last), on: toolbox)
            replies.append(last)
        }
        return replies
    }
}

private func result(_ message: OpenAITools.ToolMessage) throws -> [String: Any] {
    let object = try #require(try JSONSerialization.jsonObject(with: Data(message.content.utf8)) as? [String: Any])
    #expect(object["ok"] as? Bool == true, "\(message.content)")
    return try #require(object["resultado"] as? [String: Any])
}

@MainActor
@Suite("Adaptadores para modelos")
struct AgentModelTests {
    @Test("Un modelo falso lee la semana, registra lo que hizo ayer, lo comprueba y lo deshace")
    func scriptedSequence() throws {
        let context = try makeContext()
        let (toolbox, _) = tools(context)
        let before = try context.fetchCount(FetchDescriptor<Workout>())
        var changeID = ""
        let model = ScriptedModel(turns: [
            { _ in [OpenAITools.ToolCall(id: "1", name: "leer_semana", arguments: "{}")] },
            { replies in
                // Ayer (miércoles) tocaba Full body: lo registra como estaba planeado.
                let week = try result(replies[0])
                let days = try #require(week["dias"] as? [[String: Any]])
                let wednesday = try #require(days.first { $0["dia_semana"] as? Int == 3 })
                let routine = try #require((wednesday["toca"] as? [String: Any])?["rutina_id"] as? String)
                return [OpenAITools.ToolCall(id: "2", name: "registrar_sesion",
                                             arguments: "{\"rutina\": \"\(routine)\", \"inicio\": \"2026-10-21T19:07:00-06:00\", \"minutos\": 45}")]
            },
            { replies in
                let change = try #require(try result(replies[0])["cambio"] as? [String: Any])
                changeID = try #require(change["id"] as? String)
                #expect(change["estado"] as? String == "applied")
                return [OpenAITools.ToolCall(id: "3", name: "leer_historial",
                                             arguments: "{\"desde\": \"2026-10-21\", \"hasta\": \"2026-10-21\", \"limite\": 1}")]
            },
            { replies in
                let sessions = try #require(try result(replies[0])["sesiones"] as? [[String: Any]])
                #expect(sessions.first?["origen"] as? String == "agente")
                #expect(sessions.first?["rutina_id"] as? String == Seed.fullKey)
                return [OpenAITools.ToolCall(id: "4", name: "deshacer_cambio", arguments: "{\"cambio_id\": \"\(changeID)\"}")]
            },
        ])
        let replies = try model.run(on: toolbox)
        #expect(replies.count == 4)
        #expect(try (result(replies[3][0])["cambio"] as? [String: Any])?["estado"] as? String == "undone")
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == before)
        #expect(try records(context).count == 1)
    }

    #if canImport(FoundationModels)
    nonisolated static var modelAvailable: Bool { SystemLanguageModel.default.availability == .available }

    @Test("Las herramientas de Foundation Models tienen el nombre y el esquema de cada una")
    func foundationModelsTools() throws {
        let (toolbox, _) = tools(try makeContext())
        let all = CenitFoundationModelsTools.tools(toolbox)
        #expect(all.map(\.name) == CenitToolName.allCases.map(\.rawValue))
        #expect(CenitFoundationModelsTools.tools(toolbox, only: [.leerSemana]).count == 1)
    }

    @Test("El modelo del teléfono llama herramientas de verdad", .enabled(if: modelAvailable), .timeLimit(.minutes(3)))
    func onDeviceModelCallsTools() async throws {
        let (toolbox, _) = tools(try makeContext(), actor: CenitAgents.onDevice)
        let log = ToolCallLog()
        let session = LanguageModelSession(tools: CenitFoundationModelsTools.tools(toolbox, only: [.leerSemana, .leerRecords], log: log),
                                           instructions: CenitFoundationModelsTools.instructions)
        let answer: String
        do {
            answer = try await session.respond(to: "¿Qué rutina me toca hoy? Usa la herramienta leer_semana.").content
        } catch where ["com.apple.modelcatalog", "Connection init failed"].contains(where: String(describing: error).contains) {
            // El simulador de iOS 27.0 trae el modelo para texto (Importar lo usa) pero no el recurso de tool calling: con
            // cualquier herramienta, aun una mínima, responde "Model Catalog error 5000". Adelgazado (sin la categoría
            // siri), el servicio ni siquiera existe aunque `availability` diga que sí. En un iPhone con Apple
            // Intelligence esto corre.
            #if targetEnvironment(simulator)
            try Test.cancel("No revisada: este simulador no trae el modelo de Apple Intelligence. Se revisa en un iPhone.")
            #else
            throw error
            #endif
        }
        print("Foundation Models llamó:", log.names, "y respondió:", answer)
        #expect(log.names.contains("leer_semana"))
        #expect(log.calls.allSatisfy { $0.response.contains("\"ok\":true") })
    }
    #endif
}

// MARK: - App Intents

@MainActor
@Suite("App Intents", .serialized)
struct AgentIntentTests {
    /// `AgentSessionHost.app` es débil (la app de verdad la guarda `CenitApp`): aquí la guarda la prueba.
    static var retained: AppModel?

    /// El almacén en memoria y la app para los intents.
    func host() throws -> (ModelContext, AppModel) {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        Self.retained = app
        CenitAgents.contextOverride = context
        AgentSessionHost.app = app
        IntentSupport.confirmationOverride = nil
        return (context, app)
    }

    func entity(_ key: String) async throws -> RoutineEntity {
        try #require(try await RoutineQuery().entities(for: [key]).first)
    }

    @Test("Empezar una rutina y empezar la de hoy abren la sesión real y quedan en el registro como Siri")
    func start() async throws {
        let (context, app) = try host()
        _ = try await StartRoutineIntent(routine: try await entity(Seed.legsKey)).perform()
        #expect(app.session?.routineKey == Seed.legsKey)
        let record = try #require(try records(context).first)
        #expect(record.tool == "empezar_sesion")
        #expect(record.change?.actor == CenitAgents.siri)
        app.session?.discard()
        app.close()
        _ = try await StartTodayIntent().perform()
        #expect(app.session?.routineKey == Seed.pushKey)
        app.close()
    }

    @Test("Marcar la serie hecha y saltar el descanso actúan sobre la sesión abierta")
    func duringSession() async throws {
        let (_, app) = try host()
        await #expect(throws: CenitIntentError.self) { _ = try await CompleteSetIntent().perform() }
        _ = try await StartTodayIntent().perform()
        let model = try #require(app.session)
        _ = try await CompleteSetIntent().perform()
        #expect(model.progress.done == 1)
        if !model.isResting { _ = try await CompleteSetIntent().perform() }
        #expect(model.isResting)
        _ = try await SkipRestIntent().perform()
        #expect(!model.isResting)
        model.discard()
        app.close()
    }

    @Test("Qué me toca hoy, mi récord y mi semana responden con los datos")
    func questions() async throws {
        let (context, _) = try host()
        let toolbox = try #require(CenitAgents.toolbox(actor: CenitAgents.siri))
        let push = try routine(Seed.pushKey, context)
        #expect(String(localized: try TodayPlanIntent.answer(toolbox))
            == "Hoy toca Empuje B: \(push.sortedItems.count) ejercicios, 55 min.")
        let bench = try #require(try await ExerciseQuery().entities(for: ["bench-press"]).first)
        let record = String(localized: try ExerciseRecordIntent.answer(bench, toolbox: toolbox))
        #expect(record.hasPrefix("Tu mejor serie de Press banca:"))
        #expect(record.contains("1RM estimado"))
        let week = try toolbox.leerSemana(LeerSemanaInput()).resumen
        #expect(String(localized: try WeekSummaryIntent.answer(toolbox))
            == "Esta semana: \(week.entrenamientos) de 5 entrenamientos y \(week.minutos) de 250 min.")
        _ = try await TodayPlanIntent().perform()
        _ = try await WeekSummaryIntent().perform()
        _ = try await ExerciseRecordIntent(exercise: bench).perform()
    }

    @Test("Registrar una sesión y mover la de hoy escriben por el registro y se deshacen")
    func writes() async throws {
        let (context, _) = try host()
        let yesterday = canvasToday.addingTimeInterval(-86_400)
        _ = try await LogSessionIntent(routine: try await entity(Seed.fullKey), date: yesterday, minutes: 45).perform()
        let logged = try #require(try records(context).first { $0.tool == "registrar_sesion" })
        #expect(logged.statusRaw == "applied")
        _ = try await MoveTodayIntent(day: .viernes).perform()
        #expect(try routine(Seed.pushKey, context).weekdays == [5])
        let moved = try #require(try records(context).first { $0.tool == "mover_plan" })
        try PersistentAgentChangeLog(context: context).undo(UUID(uuidString: moved.changeID)!, now: canvasToday)
        #expect(try routine(Seed.pushKey, context).weekdays == [4])
    }

    @Test("Un cambio grande pide confirmación: sí lo aplica, cancelar lo rechaza")
    func confirmation() async throws {
        let (context, _) = try host()
        let toolbox = try #require(CenitAgents.toolbox(actor: CenitAgents.siri))
        let proposed = try toolbox.modificarRutina(ModificarRutinaInput(rutina: "Empuje B", cambios: [
            CambioEjercicioIn(accion: "quitar", ejercicio: "fondos"),
        ])).cambio
        #expect(proposed.estado == "proposed")
        IntentSupport.confirmationOverride = { _ in true }
        let applied = try await IntentSupport.confirmIfNeeded(proposed, toolbox: toolbox, dialog: "¿?") { _ in }
        #expect(applied.estado == "applied")
        #expect(!(try routine(Seed.pushKey, context).sortedItems.contains { $0.exercise?.key == "dips" }))

        let other = try toolbox.modificarRutina(ModificarRutinaInput(rutina: "Pierna", cambios: [
            CambioEjercicioIn(accion: "quitar", ejercicio: "leg-curl"),
        ])).cambio
        IntentSupport.confirmationOverride = { _ in false }
        await #expect(throws: CenitIntentError.self) {
            _ = try await IntentSupport.confirmIfNeeded(other, toolbox: toolbox, dialog: "¿?") { _ in }
        }
        #expect(try records(context).first { $0.changeID == other.id }?.statusRaw == "rejected")
        #expect(try routine(Seed.legsKey, context).sortedItems.contains { $0.exercise?.key == "leg-curl" })
        IntentSupport.confirmationOverride = nil
    }

    @Test("Buscar por nombre en español e inglés: rutinas, ejercicios (con ExerciseMatcher) y sesiones")
    func queries() async throws {
        _ = try host()
        #expect(try await RoutineQuery().entities(matching: "Push B").map(\.id) == [Seed.pushKey])
        #expect(try await RoutineQuery().entities(matching: "pierna").map(\.id) == [Seed.legsKey])
        #expect(try await RoutineQuery().suggestedEntities().count == 5)
        #expect(try await ExerciseQuery().entities(matching: "press inc").first?.id == "incline-db-press")
        #expect(try await ExerciseQuery().entities(matching: "bench press").first?.id == "bench-press")
        #expect(try await ExerciseQuery().entities(matching: "sentadiya").first?.id == "squat")
        #expect(try await SessionQuery().suggestedEntities().count == 10)
    }
}

@MainActor
@Suite("Frases de Siri y Atajos")
struct AgentShortcutPhraseTests {
    @Test("Cada frase tiene inglés con los mismos parámetros, y hay un atajo por intent")
    func phrasesHaveEnglish() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Resources/AppShortcuts.xcstrings")
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        #expect(json["sourceLanguage"] as? String == "es")
        let strings = try #require(json["strings"] as? [String: [String: Any]])
        #expect(strings.count == 21)
        func placeholders(_ text: String) -> Set<String> {
            Set(text.matches(of: /\$\{[a-zA-Z]+\}/).map { String($0.output) })
        }
        for (phrase, entry) in strings {
            #expect(phrase.contains("${applicationName}"), "\(phrase)")
            let en = ((entry["localizations"] as? [String: Any])?["en"] as? [String: Any])?["stringSet"] as? [String: Any]
            let values = try #require(en?["values"] as? [String], "Sin inglés: \(phrase)")
            #expect(!values.isEmpty, "Sin inglés: \(phrase)")
            for value in values { #expect(placeholders(value) == placeholders(phrase), "\(phrase) → \(value)") }
        }
        #expect(CenitShortcuts.appShortcuts.count == 10, "El máximo de iOS (G10: Anotar la serie)")
    }
}
