import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitCore
import CenitDesign
import CenitTools
import CenitConnect
import CenitConnectTesting
@testable import Cenit

/// Chat con tu asistente v1: el motor de guion (mensajes, herramientas, propuesta aplicada o descartada y que queda en el
/// registro), el estado sin modelo, el modelo externo con una herramienta sin permiso (no se muestra como usada), los textos
/// en los dos idiomas y la pantalla a 820, en AX3 y en oscuro.
@MainActor
@Suite("Chat con tu asistente", .serialized)
struct ChatTests {
    @MainActor
    private final class ReentrantEngine: ChatEngine {
        var source: ChatSource { ChatDemo.deepSeek }
        var duringSend: (() async -> Void)?
        var prompts: [String] = []

        func send(_ prompt: String, onEvent: @escaping @MainActor (ChatEngineEvent) -> Void) async throws(ChatEngineError) {
            prompts.append(prompt)
            if prompts.count == 1 { await duringSend?() }
        }
    }

    @Test func secondTapPreservesDraft() async throws {
        let engine = ReentrantEngine()
        let model = ChatModel(engine: engine, context: try makeContext())
        model.draft = "Siguiente pregunta"
        engine.duringSend = { [weak model] in await model?.send() }
        await model.send(ChatDemo.question)
        #expect(engine.prompts == [ChatDemo.question])
        #expect(model.draft == "Siguiente pregunta")
        #expect(model.canSend)
    }

    private func scripted(_ context: ModelContext) -> ChatModel {
        let engine = ScriptedChatEngine(source: ChatDemo.deepSeek, backend: SwiftDataToolBackend(context: context),
                                        actor: AssistantDemo.deepSeek, turns: [ChatDemo.turn])
        return ChatModel(engine: engine, context: context, now: { canvasToday })
    }

    private func pressBancaSets(_ context: ModelContext) throws -> [Int] {
        let push = try pushRoutine(context)
        let item = try #require(push.sortedItems.first { $0.exercise?.key == "bench-press" })
        return item.specs.filter { $0.kind != .warmup }.compactMap(\.reps)
    }

    private func changeID(_ model: ChatModel) throws -> UUID {
        for item in model.items { if case .change(_, let id) = item { return id } }
        throw ChatEngineError(message: "sin tarjeta")
    }

    @Test("El guion: la pregunta, lo que leyó, la respuesta y el cambio propuesto (en el registro)")
    func scriptedConversation() async throws {
        let context = try makeContext()
        let model = scripted(context)
        #expect(model.isEmpty)
        #expect(model.source == .external(name: "DeepSeek", allowed: [.routines, .history]))
        await model.send(ChatDemo.question)
        #expect(!model.isResponding)
        #expect(model.items.count == 4)
        guard model.items.count == 4,
              case .user(_, let question) = model.items[0],
              case .tools(_, let uses) = model.items[1],
              case .reply(_, let reply) = model.items[2],
              case .change(_, let id) = model.items[3] else {
            Issue.record("El orden debía ser pregunta, herramientas, respuesta y tarjeta: \(model.items)")
            return
        }
        #expect(question == "No paso de 100 en banca. ¿Qué hago?")
        #expect(uses.map(\.tool) == ["leer_historial", "leer_records"])
        #expect(ChatText.lines(uses) == ["Leyó tu historial de press banca y tus récords"])
        #expect(reply == ChatDemo.answer)
        let card = try #require(model.card(id))
        #expect(card.byline == "Cambio en Empuje B · por revisar")
        #expect(card.title == "Press banca: 4 × 5 con 102.5 kg")
        #expect(card.detail == "Solo este jueves; luego vuelves a 6 a 8 reps")
        let record = try #require(PersistentAgentChangeLog(context: context).record(id: id))
        #expect(record.status == .proposed)
        #expect(record.change?.actor == AssistantDemo.deepSeek)
        // Nada cambió todavía.
        #expect(try !pressBancaSets(context).allSatisfy { $0 == 5 })
    }

    @Test("Aplicar confirma el cambio en el registro y en la rutina")
    func applyProposal() async throws {
        let context = try makeContext()
        let model = scripted(context)
        await model.send(ChatDemo.question)
        let id = try changeID(model)
        model.apply(id)
        model.apply(id)
        model.discard(id)
        #expect(PersistentAgentChangeLog(context: context).record(id: id)?.status == .applied)
        #expect(model.card(id)?.byline == "Aplicado")
        #expect(try pressBancaSets(context) == [5, 5, 5, 5])
        #expect(model.problems.isEmpty)
    }

    @Test("Descartar lo deja rechazado en el registro y no toca la rutina")
    func discardProposal() async throws {
        let context = try makeContext()
        let before = try pressBancaSets(context)
        let model = scripted(context)
        await model.send(ChatDemo.question)
        let id = try changeID(model)
        model.discard(id)
        model.discard(id)
        model.apply(id)
        #expect(model.problems.isEmpty)
        #expect(PersistentAgentChangeLog(context: context).record(id: id)?.status == .rejected)
        #expect(model.card(id)?.byline == "Descartado")
        #expect(try pressBancaSets(context) == before)
        // Tu asistente lo ve en "Cambios recientes".
        let assistant = AssistantModel(context: context, now: canvasToday, connector: ConnectorServices.memorySettings())
        #expect(assistant.recent.contains { $0.id == id && $0.byline.hasSuffix("descartado") })
    }

    @Test("Sin modelo: el estado vacío lo dice, no se puede mandar y lleva a Tu asistente")
    func noModel() async throws {
        let context = try makeContext()
        let model = ChatModel(engine: nil, context: context)
        #expect(model.source == .unavailable)
        model.draft = "¿Qué me toca hoy?"
        #expect(!model.canSend)
        await model.send()
        #expect(model.items.isEmpty)
        #expect(ChatText.model(.unavailable) == "Sin modelo")
        // El modelo externo está apagado por ahora: el estado vacío solo habla del iPhone.
        #expect(ChatText.emptySubtitle(.unavailable) == "Prende el modelo del iPhone en Tu asistente.")

        // La fábrica: el del iPhone apagado y sin modelo externo, nadie contesta.
        let suite = "cenit.pruebas.chat.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let previousDefaults = ConnectorServices.defaults
        let previousSettings = ConnectorServices.settings
        ConnectorServices.defaults = defaults
        ConnectorServices.use(ConnectorServices.memorySettings())
        defer {
            ConnectorServices.defaults = previousDefaults
            ConnectorServices.use(previousSettings)
        }
        ConnectorServices.usesOnDeviceModel = false
        #expect(ChatServices.engine(context: context, app: nil) == nil)
        // Con un proveedor elegido pero sin clave, tampoco.
        let settings = ConnectorServices.memorySettings()
        settings.select(.deepseek)
        #expect(ChatServices.externalEngine(backend: SwiftDataToolBackend(context: context), settings: settings) == nil)
    }

    @Test("Con el modelo externo: una herramienta sin permiso no se ofrece, no corre y no se muestra como usada")
    func externalDeniedTool() async throws {
        let server = FakeProviderServer()
        server.enqueue(FakeProviderServer.streamToolCall(id: "c1", name: "leer_historial", argumentPieces: ["{\"limite\"", ": 3}"]),
                       FakeProviderServer.streamToolCall(id: "c2", name: "leer_rutinas", argumentPieces: ["{}"]),
                       FakeProviderServer.streamText(["Tienes ", "5 rutinas", "."]))
        let settings = ConnectorSettings(secrets: InMemorySecretStore(), ledger: ConsentLedger(), storage: InMemoryConnectorConfigStorage(),
                                         session: server.session)
        settings.select(.deepseek)
        try settings.saveKey("sk-prueba-0000abcd")
        try settings.setAllowed(.routines, true)
        let context = try makeContext()
        let engine = try #require(ChatServices.externalEngine(backend: SwiftDataToolBackend(context: context), settings: settings))
        let model = ChatModel(engine: engine, context: context, now: { canvasToday })
        #expect(model.source == .external(name: "DeepSeek", allowed: [.routines]))
        #expect(ChatText.model(model.source) == "DeepSeek · ve rutinas")
        await model.send("¿Cuántas rutinas tengo?")
        #expect(server.requestCount == 3)
        #expect(!server.requests[0].toolNames.contains("leer_historial"))
        #expect(server.requests[0].toolNames.contains("leer_rutinas"))
        let uses = model.items.compactMap { item -> [ChatToolUse]? in if case .tools(_, let uses) = item { uses } else { nil } }.flatMap { $0 }
        #expect(uses.map(\.tool) == ["leer_rutinas"])
        #expect(ChatText.lines(uses) == ["Leyó tus rutinas"])
        if case .reply(_, let text)? = model.items.last {
            #expect(text == "Tienes 5 rutinas.")
        } else {
            Issue.record("Debía terminar con la respuesta: \(model.items)")
        }
        // Lo que volvió al modelo por la herramienta sin permiso fue el error, sin datos.
        #expect(server.requests[1].bodyText.contains("sin_permiso"))
    }

    @Test("El modelo externo sin streaming: si el proveedor no lo da, se pide la respuesta completa")
    func externalWithoutStreaming() async throws {
        let server = FakeProviderServer()
        server.enqueue(.http(status: 200, body: "esto no es un flujo"), FakeProviderServer.text("Hoy toca Empuje B."))
        let settings = ConnectorSettings(secrets: InMemorySecretStore(), ledger: ConsentLedger(), storage: InMemoryConnectorConfigStorage(),
                                         session: server.session)
        settings.select(.deepseek)
        try settings.saveKey("sk-prueba-0000abcd")
        try settings.setAllowed(.routines, true)
        let context = try makeContext()
        let engine = try #require(ChatServices.externalEngine(backend: SwiftDataToolBackend(context: context), settings: settings))
        let model = ChatModel(engine: engine, context: context, now: { canvasToday })
        await model.send("¿Qué me toca hoy?")
        guard case .reply(_, let text)? = model.items.last else {
            Issue.record("Debía contestar: \(model.items)")
            return
        }
        #expect(text == "Hoy toca Empuje B.")
    }

    @Test("Quién contesta, lo que ve y VoiceOver con su rol")
    func texts() {
        #expect(ChatText.model(.onDevice) == "Modelo del iPhone · nada sale del teléfono")
        #expect(ChatText.model(ChatDemo.deepSeek) == "DeepSeek · ve rutinas e historial")
        #expect(ChatText.model(.external(name: "OpenAI", allowed: [])) == "OpenAI · recibe tus mensajes")
        #expect(ChatText.emptySubtitle(.onDevice) == "Ve tus rutinas, tu historial y tus récords. Lo que cambie espera tu sí y se puede deshacer.")
        #expect(ChatText.suggestions.count == 4)
        #expect(ChatText.yourMessage("Hola") == "Tú: Hola")
        #expect(ChatText.reply("Hola") == "Curlift: Hola")
        #expect(ChatText.toolLine("Leyó tu semana") == "Curlift consultó: Leyó tu semana")
        let week = ChatToolUse(tool: "leer_semana", arguments: "{}")
        let moved = ChatToolUse(tool: "mover_plan", arguments: #"{"rutina": "Pierna", "hasta": 6}"#, changeID: UUID(), changeStatus: "applied")
        let proposed = ChatToolUse(tool: "crear_rutina", arguments: #"{"nombre": "Brazos"}"#, changeID: UUID(), changeStatus: "proposed")
        #expect(ChatText.lines([week, moved, proposed, week]) == ["Leyó tu semana", "Movió Pierna en tu semana", "Leyó tu semana"])
        #expect(ScriptedChatEngine.pieces("Hola a todos").joined() == "Hola a todos")
    }

    @Test("Las claves nuevas del chat y de la bienvenida tienen inglés")
    func englishKeys() throws {
        let en = Locale(identifier: "en_US")
        let english = try #require(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        #expect(String(localized: "Pregúntale a Curlift", bundle: english, locale: en) == "Ask Curlift")
        #expect(String(localized: "Leyó \("your week")", bundle: english, locale: en) == "Read your week")
        #expect(String(localized: "Modelo del iPhone · nada sale del teléfono", bundle: english, locale: en) == "iPhone model · nothing leaves your phone")
        #expect(String(localized: "Te dice qué toca, cuánto subir y cuándo descansar.", bundle: english, locale: en)
                != "Te dice qué toca, cuánto subir y cuándo descansar.")
        #expect(String(localized: "Hoy toca \("Push B") · serie \(1) de \(4)", bundle: english, locale: en) == "Today is Push B · set 1 of 4")

        // Cada clave que usan el chat y la bienvenida está en el catálogo con su inglés (el catálogo no se llena solo
        // al compilar con xcodebuild).
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Resources/Localizable.xcstrings")
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let strings = try #require(json["strings"] as? [String: [String: Any]])
        let keys = ["%@ · recibe tus mensajes", "%@ · ve %@", "%@: %lld × %lld con %@", "Aplicado", "Cambio en %@ · por revisar",
                    "Curlift consultó: %@", "Curlift: %@", "Descartado", "Deshecho", "Leyó %@", "Pensando…", "Pregúntale",
                    "Pregúntale a Curlift", "Sin modelo", "Tú: %@", "tu historial de %@", "tus récords de %@", "tus récords",
                    "tu semana", "¿Qué quieres saber o cambiar?", "Ir a Tu asistente", "Todavía nadie puede contestarte",
                    "Empuje B", "Press banca", "Hoy toca %@ · serie %lld de %lld", "Tú solo levantas.", "Te dice ", "qué toca.",
                    "cuánto subir.", "cuándo descansar.", "Te dice qué toca, cuánto subir y cuándo descansar.",
                    "%@ y %lld ejercicios más · %lld min", "Descansa · después, la serie %lld", "¿Ya entrenabas? ",
                    "Trae tu historial o tu plan",
                    "Ejemplo: hoy toca %@. %@, %@ por %lld repeticiones; la vez pasada %@, sube %@.",
                    "La vez pasada %@ · **sube %@**"]
        for key in keys {
            let en = ((strings[key]?["localizations"] as? [String: Any])?["en"] as? [String: Any])?["stringUnit"] as? [String: Any]
            #expect((en?["value"] as? String)?.isEmpty == false, "Sin inglés: \(key)")
        }
    }

    // MARK: Tamaños

    private func render<V: View>(_ view: V, name: String, size: CGSize, regular: Bool, dark: Bool = false,
                                 typeSize: UIContentSizeCategory = .large) throws {
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.userInterfaceStyle = dark ? .dark : .light
        host.traitOverrides.preferredContentSizeCategory = typeSize
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.isHidden = false
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        #expect(image.size == size)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"], let data = image.pngData() {
            try data.write(to: URL(fileURLWithPath: dir).appending(path: "chat-\(name).png"))
        }
    }

    @Test func regular820AndAX3() async throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let empty = ChatModel(engine: ScriptedChatEngine(source: .onDevice, backend: nil, actor: CenitAgents.onDevice, turns: []),
                              context: context)
        let conversation = scripted(context)
        await conversation.send(ChatDemo.question)
        let none = ChatModel(engine: nil, context: context)
        for (name, model) in [("vacio", empty), ("conversacion", conversation), ("sin-modelo", none)] {
            let view = NavigationStack { ChatScreenForTests(model: model) }.environment(app).modelContainer(context.container)
            try render(view, name: "820-\(name)", size: CGSize(width: 820, height: 1180), regular: true)
            try render(view, name: "ax3-\(name)", size: CGSize(width: 402, height: 2000), regular: false, typeSize: .accessibilityExtraLarge)
            try render(view, name: "oscuro-\(name)", size: CGSize(width: 402, height: 874), regular: false, dark: true)
        }
    }
}

/// La pantalla del chat con un modelo dado (sin pasar por `ChatStore`).
private struct ChatScreenForTests: View {
    let model: ChatModel
    var body: some View { ChatView(onBack: {}, preset: model) }
}

/// Bienvenida v2: el ejemplo en el idioma y la unidad, quieta con Reduce Motion, y a 820 y en AX3.
@MainActor
@Suite("Bienvenida v2", .serialized)
struct WelcomeTests {
    @Test("El ejemplo del canvas, en kilos")
    func sampleKilograms() {
        let sample = WelcomeSample(unit: .kilograms)
        #expect(sample.position == "Hoy toca Empuje B · serie 1 de 4")
        #expect(sample.exercise == "Press banca")
        #expect(MassText.number(sample.weight, unit: .kilograms) == "100")
        #expect(String(sample.hint.characters) == "La vez pasada 97.5 kg · 6 reps · sube 2.5 kg")
        #expect(sample.after == "Descansa · después, la serie 2")
        #expect(sample.todayDetail == "Press banca y 4 ejercicios más · 50 min")
        #expect(sample.week.map(\.initial).joined() == "LMXJVSD")
        #expect(sample.week.map(\.state) == [.done, .done, .done, .now, .rest, .planned, .rest])
        #expect(sample.litTicks == 9)
    }

    @Test("En libras, números de un gimnasio en libras")
    func samplePounds() {
        let sample = WelcomeSample(unit: .pounds)
        #expect(MassText.number(sample.weight, unit: .pounds) == "225")
        #expect(String(sample.hint.characters) == "La vez pasada 220 lb · 6 reps · sube 5 lb")
    }

    @Test("Con Reduce Motion, quieta: parte del final; sin él, un protagonista a la vez y termina en el final")
    func reduceMotion() {
        let sample = WelcomeSample(unit: .kilograms)
        #expect(WelcomeMotion.initial(reduceMotion: true) == WelcomeMotion.final)
        // Sin Reduce Motion: la marca sola; el peso parte de la vez pasada (97.5) y todo lo demás escondido.
        let start = WelcomeMotion.initial(reduceMotion: false)
        #expect(start.weight == 97.5 && !start.logoUp && !start.plate && !start.showsButton && start.line == nil)
        var frame = start
        let steps = WelcomeMotion.steps
        // Los pasos van en orden y «Empezar» aparece al primer segundo.
        #expect(steps.map(\.at) == steps.map(\.at).sorted())
        #expect(steps.first?.at == .milliseconds(1000))
        for step in steps { step.apply(&frame) }
        #expect(frame == WelcomeMotion.final)
        #expect(frame.weight == sample.weight && frame.ticks == 9 && frame.doneDays == 3 && frame.line == .whole)
        #expect(WelcomeSample.remate == ["Tú", "solo", "levantas."])
    }

    @Test func regular820AndAX3() throws {
        let context = try makeFreshContext()
        let app = AppModel(clock: FixedClock(now: firstDayToday))
        let view = WelcomeView(still: true) {}.environment(app).modelContainer(context.container)
        let host = { (size: CGSize, regular: Bool, dark: Bool, type: UIContentSizeCategory, name: String) throws in
            let controller = UIHostingController(rootView: view)
            controller.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
            controller.traitOverrides.userInterfaceStyle = dark ? .dark : .light
            controller.traitOverrides.preferredContentSizeCategory = type
            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            let window = UIWindow(windowScene: scene)
            window.frame = CGRect(origin: .zero, size: size)
            window.rootViewController = controller
            window.isHidden = false
            controller.view.frame = window.bounds
            controller.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.6))
            let image = UIGraphicsImageRenderer(size: size).image { _ in
                controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true)
            }
            window.isHidden = true
            #expect(image.size == size)
            if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"], let data = image.pngData() {
                try data.write(to: URL(fileURLWithPath: dir).appending(path: "bienvenida-\(name).png"))
            }
        }
        try host(CGSize(width: 820, height: 1180), true, false, .large, "820")
        try host(CGSize(width: 820, height: 1180), true, true, .large, "820-oscuro")
        try host(CGSize(width: 402, height: 2000), false, false, .accessibilityExtraLarge, "ax3")
    }
}
