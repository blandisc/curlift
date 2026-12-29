import Foundation
import SwiftData
import CenitCore
import CenitTools
import CenitConnect
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - El modelo del iPhone

#if canImport(FoundationModels)
/// El modelo del iPhone: `LanguageModelSession` con las herramientas de Cénit (`CenitFoundationModelsTools`),
/// con streaming. La sesión guarda la conversación. Nada sale del teléfono.
@MainActor
final class OnDeviceChatEngine: ChatEngine {
    /// El modelo local tiene poco contexto: solo las herramientas que una pregunta del chat necesita.
    static let tools: [CenitToolName] = [.leerSemana, .leerHistorial, .leerRecords, .leerRutinas, .modificarRutina, .moverPlan,
                                         .crearRutina]

    let source = ChatSource.onDevice
    private let log = ToolCallLog()
    private let session: LanguageModelSession

    init(toolbox: CenitToolbox, english: Bool = AppLanguage.isEnglish) {
        let instructions = english
            ? ExternalToolRunner.instructions(english: true) + " Days of the week go from 1 (Monday) to 7 (Sunday)."
            : CenitFoundationModelsTools.instructions
        session = LanguageModelSession(tools: CenitFoundationModelsTools.tools(toolbox, only: Self.tools, log: log),
                                       instructions: instructions)
    }

    /// El modelo está y contesta en el idioma de la app.
    static var isAvailable: Bool {
        let model = SystemLanguageModel.default
        return model.availability == .available && model.supportsLocale(AppLanguage.locale)
    }

    func send(_ prompt: String, onEvent: @escaping @MainActor (ChatEngineEvent) -> Void) async throws(ChatEngineError) {
        var seen = log.calls.count
        var shown = ""
        func flushTools() {
            while seen < log.calls.count {
                let call = log.calls[seen]
                seen += 1
                if let use = ChatToolUse.from(tool: call.name, arguments: call.arguments, response: call.response) { onEvent(.tool(use)) }
            }
        }
        do {
            for try await snapshot in session.streamResponse(to: prompt) {
                flushTools()
                let text = snapshot.content
                // Cada pedazo trae todo lo escrito hasta ahora: se manda solo lo nuevo.
                guard text.hasPrefix(shown), text.count > shown.count else { continue }
                onEvent(.text(String(text.dropFirst(shown.count))))
                shown = text
            }
            flushTools()
        } catch {
            flushTools()
            throw ChatEngineError(message: Self.message(error))
        }
    }

    static func message(_ error: any Error) -> String {
        if let generation = error as? LanguageModelSession.GenerationError {
            switch generation {
            case .exceededContextWindowSize:
                return String(localized: "La conversación ya es muy larga para el modelo del iPhone. Sal y vuelve a entrar para empezar otra.")
            case .guardrailViolation, .refusal:
                return String(localized: "El modelo del iPhone no quiso contestar eso. Pregúntalo de otra forma.")
            case .unsupportedLanguageOrLocale:
                return String(localized: "El modelo del iPhone no habla este idioma todavía.")
            default:
                break
            }
        }
        return String(localized: "El modelo del iPhone no pudo contestar. Inténtalo otra vez.")
    }
}
#endif

// MARK: - Un modelo externo

/// Un modelo externo: `ExternalToolRunner` pasando por `ConsentedChat`. Se ofrecen solo las herramientas con
/// permiso; si el modelo llama otra, no se ejecuta y **no se muestra como usada**. Con streaming; si el proveedor no lo
/// da (falla antes del primer pedazo), se pide la respuesta completa.
@MainActor
final class ExternalChatEngine: ChatEngine {
    let runner: ExternalToolRunner
    /// La conversación hasta ahora (cada mensaje con los datos que lleva).
    private(set) var history: [OutboundMessage] = []
    var streams = true

    init(runner: ExternalToolRunner) {
        self.runner = runner
    }

    var source: ChatSource { .external(name: runner.chat.provider.name, allowed: runner.chat.allowed) }

    func send(_ prompt: String, onEvent: @escaping @MainActor (ChatEngineEvent) -> Void) async throws(ChatEngineError) {
        let emitted = EmittedFlag()
        let forward: @MainActor (ExternalToolRunner.StreamEvent) -> Void = { event in
            emitted.value = true
            switch event {
            case .text(let piece): onEvent(.text(piece))
            case .call(let call): if let use = Self.use(call) { onEvent(.tool(use)) }
            }
        }
        do throws(ConnectError) {
            let result: ToolRunResult
            if streams {
                do throws(ConnectError) {
                    result = try await runner.stream(prompt, history: history, onEvent: forward)
                } catch where !emitted.value && error == .invalidResponse {
                    streams = false
                    result = try await runner.run(prompt, history: history)
                    result.calls.forEach { forward(.call($0)) }
                    if let text = result.text { forward(.text(text)) }
                }
            } else {
                result = try await runner.run(prompt, history: history)
                result.calls.forEach { forward(.call($0)) }
                if let text = result.text { forward(.text(text)) }
            }
            history = result.messages
        } catch {
            throw ChatEngineError(message: error.message(english: AppLanguage.isEnglish))
        }
    }

    /// Si ya se mandó algo a la pantalla (entonces no se vuelve a pedir sin streaming).
    @MainActor private final class EmittedFlag { var value = false }

    /// Lo que se muestra de una llamada: solo si corrió (con permiso, que existe y que salió bien).
    static func use(_ call: ToolRunCall) -> ChatToolUse? {
        guard !call.denied, call.ok, CenitToolName(rawValue: call.tool) != nil else { return nil }
        return ChatToolUse(tool: call.tool, arguments: call.arguments, changeID: call.changeID, changeStatus: call.changeStatus)
    }
}

// MARK: - La fábrica

/// Quién contesta en el chat: el modelo del iPhone si está y está encendido (Tu asistente → "El del iPhone"); si no, el
/// externo si la persona lo conectó; si no, ninguno (el estado vacío lo dice y lleva a Tu asistente).
@MainActor
enum ChatServices {
    static func engine(context: ModelContext, app: AppModel?) -> (any ChatEngine)? {
        let backend = SwiftDataToolBackend(context: context, app: app)
        #if canImport(FoundationModels)
        if ConnectorServices.usesOnDeviceModel, OnDeviceChatEngine.isAvailable {
            return OnDeviceChatEngine(toolbox: CenitToolbox(backend: backend, actor: CenitAgents.onDevice))
        }
        #endif
        guard ConnectorServices.externalEnabled else { return nil }
        return externalEngine(backend: backend, settings: ConnectorServices.settings)
    }

    static func externalEngine(backend: any CenitToolBackend, settings: ConnectorSettings) -> ExternalChatEngine? {
        guard [.ready, .needsConsent].contains(settings.status), let actor = settings.actor,
              let runner = settings.toolRunner(toolbox: CenitToolbox(backend: backend, actor: actor), english: AppLanguage.isEnglish)
        else { return nil }
        return ExternalChatEngine(runner: runner)
    }
}
