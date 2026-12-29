import Foundation
import CenitCore
import CenitTools

/// Un mensaje por salir, con los tipos de dato que lleva. Las instrucciones de Cénit, lo que escribió la persona y lo
/// que contestó el modelo no llevan datos de Cénit; lo que sale de una herramienta o de los textos de ayuda, sí.
public struct OutboundMessage: Hashable, Sendable {
    public var message: ChatMessage
    public var categories: Set<DataCategory>

    public init(_ message: ChatMessage, categories: Set<DataCategory> = []) {
        self.message = message
        self.categories = categories
    }

    /// Instrucciones fijas de Cénit.
    public static func instructions(_ text: String) -> OutboundMessage { OutboundMessage(.system(text)) }
    /// Lo que la persona escribió para mandar.
    public static func userText(_ text: String) -> OutboundMessage { OutboundMessage(.user(text)) }
    /// Datos de Cénit en un mensaje del usuario.
    public static func data(_ text: String, _ categories: Set<DataCategory>) -> OutboundMessage {
        OutboundMessage(.user(text), categories: categories)
    }
    /// Lo que contestó el modelo (vuelve en la conversación).
    public static func assistant(_ message: ChatMessage) -> OutboundMessage { OutboundMessage(message) }
    /// La respuesta de una herramienta.
    public static func toolResult(_ id: String, _ content: String, _ categories: Set<DataCategory>) -> OutboundMessage {
        OutboundMessage(.tool(id, content), categories: categories)
    }
}

/// La única puerta de salida al proveedor. Antes de mandar, revisa que cada mensaje y cada herramienta
/// ofrecida tengan permiso; si falta uno, lanza `consentRequired` **sin mandar nada**.
public struct ConsentedChat: Sendable {
    public let client: any ChatCompleting
    public let ledger: ConsentLedger
    public let provider: ConnectorProvider

    public init(client: any ChatCompleting, ledger: ConsentLedger, provider: ConnectorProvider) {
        self.client = client
        self.ledger = ledger
        self.provider = provider
    }

    public var allowed: Set<DataCategory> { ledger.allowed(for: provider.consentKey) }
    public var redactor: DataRedactor { DataRedactor(allowed: allowed) }

    /// El actor del registro de agentes para lo que haga este modelo.
    public var actor: AgentActor { .externalModel(provider: provider.actorProvider, model: provider.model) }

    /// Lo que falta para mandar estos mensajes y ofrecer estas herramientas (vacío: se puede).
    public func missing(_ messages: [OutboundMessage], tools: [CenitToolName] = []) -> Set<DataCategory> {
        let needed = messages.reduce(into: Set<DataCategory>()) { $0.formUnion($1.categories) }
            .union(tools.reduce(into: Set<DataCategory>()) { $0.formUnion(DataRedactor.categories(for: $1)) })
        return needed.subtracting(allowed)
    }

    public func request(_ messages: [OutboundMessage], tools: [CenitToolName] = [], toolChoice: ToolChoice? = nil,
                        temperature: Double? = nil, maxTokens: Int? = nil, jsonObject: Bool = false,
                        english: Bool = false) throws(ConnectError) -> ChatRequest {
        let missing = missing(messages, tools: tools)
        guard missing.isEmpty else { throw .consentRequired(missing) }
        return ChatRequest(messages: messages.map(\.message),
                           tools: tools.isEmpty ? nil : OpenAITools.tools(english: english, only: tools),
                           toolChoice: tools.isEmpty ? nil : (toolChoice ?? .auto), temperature: temperature, maxTokens: maxTokens,
                           jsonObject: jsonObject && provider.supportsJSONMode)
    }

    public func send(_ messages: [OutboundMessage], tools: [CenitToolName] = [], toolChoice: ToolChoice? = nil,
                     temperature: Double? = nil, maxTokens: Int? = nil, jsonObject: Bool = false,
                     english: Bool = false) async throws(ConnectError) -> ChatResponse {
        let request = try request(messages, tools: tools, toolChoice: toolChoice, temperature: temperature, maxTokens: maxTokens,
                                  jsonObject: jsonObject, english: english)
        return try await client.complete(request)
    }

    /// Lo mismo, mientras el modelo escribe. El permiso se revisa antes de abrir el flujo.
    public func stream(_ messages: [OutboundMessage], tools: [CenitToolName] = [], toolChoice: ToolChoice? = nil,
                       temperature: Double? = nil, maxTokens: Int? = nil,
                       english: Bool = false) throws(ConnectError) -> AsyncThrowingStream<ChatStreamEvent, any Error> {
        let request = try request(messages, tools: tools, toolChoice: toolChoice, temperature: temperature, maxTokens: maxTokens,
                                  english: english)
        return client.stream(request)
    }
}

