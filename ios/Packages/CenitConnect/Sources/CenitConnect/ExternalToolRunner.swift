import Foundation
import CenitCore
import CenitTools

/// Una llamada a una herramienta durante el bucle.
public struct ToolRunCall: Hashable, Sendable {
    public var id: String
    public var tool: String
    public var arguments: String
    /// Se ejecutó y contestó `ok: true`.
    public var ok: Bool
    /// No tenía permiso: no se ejecutó.
    public var denied: Bool
    /// El cambio que dejó en el registro, si escribió.
    public var changeID: UUID?
    /// `applied`, `proposed`, `undone`…
    public var changeStatus: String?
}

/// Lo que pasó en el bucle.
public struct ToolRunResult: Hashable, Sendable {
    /// Lo último que dijo el modelo.
    public var text: String?
    /// La conversación completa, sin las instrucciones (para seguirla: cada mensaje conserva los datos que lleva, así
    /// si la persona quita un permiso, la conversación ya no puede volver a salir).
    public var messages: [OutboundMessage]
    /// Cuántas veces se llamó al modelo.
    public var steps: Int
    public var calls: [ToolRunCall]
    /// Se llegó al tope de pasos: la última vuelta se pidió sin herramientas.
    public var reachedStepLimit: Bool

    /// Los cambios que quedaron aplicados y los que esperan a la persona.
    public var appliedChanges: [UUID] { calls.filter { $0.changeStatus == "applied" }.compactMap(\.changeID) }
    public var proposedChanges: [UUID] { calls.filter { $0.changeStatus == "proposed" }.compactMap(\.changeID) }
}

/// Deja a un modelo externo usar las herramientas de Cénit, en un bucle con tope de pasos.
///
/// - Se ofrecen solo las herramientas con permiso (`DataRedactor.offeredTools`); si el modelo llama otra, recibe
///   `sin_permiso` y no se ejecuta nada.
/// - Cada respuesta se filtra (`DataRedactor.redact`) antes de volver al modelo.
/// - Las escrituras pasan por la caja de herramientas con el actor `externalModel`: quedan en el registro, se pueden
///   deshacer y lo grande queda `proposed` hasta que la persona lo confirme (confirmar no es herramienta).
/// - Tope: `maxSteps` llamadas al modelo; la última se pide sin herramientas (`tool_choice: none`) para que conteste.
@MainActor
public final class ExternalToolRunner {
    public let chat: ConsentedChat
    public let toolbox: CenitToolbox
    public var maxSteps: Int
    public var english: Bool

    public init(chat: ConsentedChat, toolbox: CenitToolbox, maxSteps: Int = 6, english: Bool = false) {
        self.chat = chat
        self.toolbox = toolbox
        self.maxSteps = max(1, maxSteps)
        self.english = english
    }

    /// Las instrucciones fijas del asistente.
    public static func instructions(english: Bool) -> String {
        english
            ? "You are the assistant inside Curlift, a gym app. Use the tools to read and change the person's routines, plan and history. Weights are in kilograms (the `unidad` field says how the person sees them). Big changes (creating a routine, removing an exercise, more than 3 edits) stay proposed until the person confirms them in Curlift: tell them so. Never invent data the tools didn't return. Answer briefly, in English."
            : "Eres el asistente dentro de Curlift, una app de gimnasio. Usa las herramientas para leer y cambiar las rutinas, el plan y el historial de la persona. Los pesos van en kilos (el campo `unidad` dice cómo los ve la persona). Los cambios grandes (crear una rutina, quitar un ejercicio, más de 3 ediciones) quedan propuestos hasta que la persona los confirme en Curlift: díselo. Nunca inventes datos que las herramientas no devolvieron. Contesta corto, en español."
    }

    /// Corre el bucle con lo que escribió la persona. `history`: la conversación anterior (sin las instrucciones).
    public func run(_ prompt: String, history: [OutboundMessage] = []) async throws(ConnectError) -> ToolRunResult {
        var outbound: [OutboundMessage] = [.instructions(Self.instructions(english: english))]
        outbound += history.filter { $0.message.role != .system }
        outbound.append(.userText(prompt))
        var calls: [ToolRunCall] = []
        var steps = 0
        while true {
            let redactor = chat.redactor
            let tools = redactor.offeredTools
            let last = steps + 1 >= maxSteps
            steps += 1
            let response = try await chat.send(outbound, tools: tools, toolChoice: last ? ToolChoice.none : .auto, temperature: 0.2,
                                               english: english)
            let requested = response.toolCalls
            guard !requested.isEmpty, !last else {
                outbound.append(.assistant(ChatMessage(role: .assistant, content: response.message.content)))
                return ToolRunResult(text: response.text, messages: Array(outbound.dropFirst()), steps: steps, calls: calls,
                                     reachedStepLimit: last)
            }
            outbound.append(.assistant(response.message))
            for call in requested {
                let (message, record) = execute(call, redactor: redactor)
                outbound.append(message)
                calls.append(record)
            }
        }
    }

    /// Lo que pasa mientras corre el bucle con streaming (el chat lo pinta en cuanto llega).
    public enum StreamEvent: Hashable, Sendable {
        /// Un pedazo de texto nuevo de lo que escribe el modelo.
        case text(String)
        /// Una herramienta que el modelo pidió (con permiso o sin él: `denied`).
        case call(ToolRunCall)
    }

    /// El mismo bucle de `run`, pero cada vuelta se pide con streaming: el texto llega en pedazos (`onEvent(.text)`) y
    /// cada herramienta, en cuanto se ejecuta (`onEvent(.call)`). El permiso se revisa antes de cada vuelta, igual que
    /// en `run` (`ConsentedChat.stream`).
    public func stream(_ prompt: String, history: [OutboundMessage] = [],
                       onEvent: @MainActor (StreamEvent) -> Void) async throws(ConnectError) -> ToolRunResult {
        var outbound: [OutboundMessage] = [.instructions(Self.instructions(english: english))]
        outbound += history.filter { $0.message.role != .system }
        outbound.append(.userText(prompt))
        var calls: [ToolRunCall] = []
        var steps = 0
        while true {
            let redactor = chat.redactor
            let tools = redactor.offeredTools
            let last = steps + 1 >= maxSteps
            steps += 1
            let events = try chat.stream(outbound, tools: tools, toolChoice: last ? ToolChoice.none : .auto, temperature: 0.2,
                                         english: english)
            var response: ChatResponse?
            do {
                for try await event in events {
                    switch event {
                    case .text(let piece): onEvent(.text(piece))
                    case .finished(let finished): response = finished
                    }
                }
            } catch let error as ConnectError {
                throw error
            } catch {
                throw Task.isCancelled ? .cancelled : ConnectError.from(error)
            }
            // Un flujo sin nada (el proveedor no habló SSE): no es una respuesta.
            guard let response, response.text != nil || !response.toolCalls.isEmpty || response.finishReason != nil else {
                throw .invalidResponse
            }
            let requested = response.toolCalls
            guard !requested.isEmpty, !last else {
                outbound.append(.assistant(ChatMessage(role: .assistant, content: response.message.content)))
                return ToolRunResult(text: response.text, messages: Array(outbound.dropFirst()), steps: steps, calls: calls,
                                     reachedStepLimit: last)
            }
            outbound.append(.assistant(response.message))
            for call in requested {
                let (message, record) = execute(call, redactor: redactor)
                outbound.append(message)
                calls.append(record)
                onEvent(.call(record))
            }
        }
    }

    /// Ejecuta una llamada si tiene permiso y arma el mensaje `tool` filtrado.
    func execute(_ call: OpenAITools.ToolCall, redactor: DataRedactor) -> (OutboundMessage, ToolRunCall) {
        guard let tool = CenitToolName(rawValue: call.function.name) else {
            // No existe: la caja de herramientas contesta el error (sin datos).
            let content = toolbox.call(call.function.name, arguments: call.function.arguments)
            return (.toolResult(call.id, content, []),
                    ToolRunCall(id: call.id, tool: call.function.name, arguments: call.function.arguments, ok: false, denied: false))
        }
        guard redactor.permits(tool) else {
            return (.toolResult(call.id, DataRedactor.deniedResult(tool), []),
                    ToolRunCall(id: call.id, tool: tool.rawValue, arguments: call.function.arguments, ok: false, denied: true))
        }
        let raw = toolbox.call(tool.rawValue, arguments: call.function.arguments)
        let content = redactor.redact(tool, result: raw) ?? DataRedactor.deniedResult(tool)
        let parsed = Self.parse(raw)
        return (.toolResult(call.id, content, redactor.categoriesOfResult(tool)),
                ToolRunCall(id: call.id, tool: tool.rawValue, arguments: call.function.arguments, ok: parsed.ok, denied: false,
                            changeID: parsed.change, changeStatus: parsed.status))
    }

    static func parse(_ result: String) -> (ok: Bool, change: UUID?, status: String?) {
        guard let object = try? JSONSerialization.jsonObject(with: Data(result.utf8)) as? [String: Any] else { return (false, nil, nil) }
        let ok = object["ok"] as? Bool ?? false
        let change = (object["resultado"] as? [String: Any])?["cambio"] as? [String: Any]
        return (ok, (change?["id"] as? String).flatMap(UUID.init(uuidString:)), change?["estado"] as? String)
    }
}
