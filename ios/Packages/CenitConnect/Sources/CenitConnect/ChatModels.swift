import Foundation
import CenitTools

/// Un mensaje de Chat Completions (OpenAI, DeepSeek y compatibles).
public struct ChatMessage: Codable, Hashable, Sendable {
    public enum Role: String, Codable, Hashable, Sendable {
        case system, user, assistant, tool
    }

    public var role: Role
    /// Nil en una respuesta que solo llama herramientas.
    public var content: String?
    public var toolCalls: [OpenAITools.ToolCall]?
    /// En un mensaje `tool`: a qué llamada responde.
    public var toolCallId: String?

    public init(role: Role, content: String?, toolCalls: [OpenAITools.ToolCall]? = nil, toolCallId: String? = nil) {
        self.role = role
        self.content = content
        self.toolCalls = toolCalls
        self.toolCallId = toolCallId
    }

    public static func system(_ text: String) -> ChatMessage { ChatMessage(role: .system, content: text) }
    public static func user(_ text: String) -> ChatMessage { ChatMessage(role: .user, content: text) }
    public static func assistant(_ text: String) -> ChatMessage { ChatMessage(role: .assistant, content: text) }
    public static func tool(_ id: String, _ content: String) -> ChatMessage { ChatMessage(role: .tool, content: content, toolCallId: id) }

    enum CodingKeys: String, CodingKey {
        case role, content
        case toolCalls = "tool_calls"
        case toolCallId = "tool_call_id"
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        role = try c.decode(Role.self, forKey: .role)
        content = try c.decodeIfPresent(String.self, forKey: .content)
        toolCalls = try c.decodeIfPresent([OpenAITools.ToolCall].self, forKey: .toolCalls)
        toolCallId = try c.decodeIfPresent(String.self, forKey: .toolCallId)
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(role, forKey: .role)
        // OpenAI acepta `content: null` junto a `tool_calls`; DeepSeek también.
        if let content { try c.encode(content, forKey: .content) } else { try c.encodeNil(forKey: .content) }
        if let toolCalls, !toolCalls.isEmpty { try c.encode(toolCalls, forKey: .toolCalls) }
        try c.encodeIfPresent(toolCallId, forKey: .toolCallId)
    }
}

/// `tool_choice`: si el modelo puede, debe o no debe llamar herramientas.
public enum ToolChoice: Hashable, Sendable {
    case auto, none, required
    case function(String)

    var json: JSONSchemaValue {
        switch self {
        case .auto: "auto"
        case .none: "none"
        case .required: "required"
        case .function(let name): .object(["type": "function", "function": .object(["name": .string(name)])])
        }
    }
}

/// Una petición a `/chat/completions`.
public struct ChatRequest: Hashable, Sendable {
    /// Nil: el modelo del proveedor.
    public var model: String?
    public var messages: [ChatMessage]
    /// El arreglo `tools` (de `OpenAITools.tools`).
    public var tools: JSONSchemaValue?
    public var toolChoice: ToolChoice?
    public var temperature: Double?
    public var maxTokens: Int?
    /// `response_format: {"type": "json_object"}`.
    public var jsonObject: Bool
    public var stream: Bool

    public init(model: String? = nil, messages: [ChatMessage], tools: JSONSchemaValue? = nil, toolChoice: ToolChoice? = nil,
                temperature: Double? = nil, maxTokens: Int? = nil, jsonObject: Bool = false, stream: Bool = false) {
        self.model = model
        self.messages = messages
        self.tools = tools
        self.toolChoice = toolChoice
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.jsonObject = jsonObject
        self.stream = stream
    }

    /// El cuerpo JSON, con el modelo del proveedor si la petición no trae uno.
    func body(defaultModel: String) throws -> Data {
        struct Body: Encodable {
            var model: String
            var messages: [ChatMessage]
            var tools: JSONSchemaValue?
            var toolChoice: JSONSchemaValue?
            var temperature: Double?
            var maxTokens: Int?
            var responseFormat: JSONSchemaValue?
            var stream: Bool?

            enum CodingKeys: String, CodingKey {
                case model, messages, tools, temperature, stream
                case toolChoice = "tool_choice"
                case maxTokens = "max_tokens"
                case responseFormat = "response_format"
            }
        }
        let hasTools: Bool = if case .array(let items)? = tools { !items.isEmpty } else { false }
        let body = Body(model: model ?? defaultModel, messages: messages, tools: hasTools ? tools : nil,
                        toolChoice: hasTools ? toolChoice?.json : nil, temperature: temperature, maxTokens: maxTokens,
                        responseFormat: jsonObject ? .object(["type": "json_object"]) : nil, stream: stream ? true : nil)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(body)
    }
}

/// La respuesta de `/chat/completions` (lo que se usa).
public struct ChatResponse: Hashable, Sendable {
    public var id: String?
    public var model: String?
    public var message: ChatMessage
    /// `stop`, `tool_calls`, `length`…
    public var finishReason: String?
    public var usage: Usage?

    public struct Usage: Codable, Hashable, Sendable {
        public var promptTokens: Int?
        public var completionTokens: Int?

        enum CodingKeys: String, CodingKey {
            case promptTokens = "prompt_tokens"
            case completionTokens = "completion_tokens"
        }
    }

    public init(id: String? = nil, model: String? = nil, message: ChatMessage, finishReason: String? = nil, usage: Usage? = nil) {
        self.id = id
        self.model = model
        self.message = message
        self.finishReason = finishReason
        self.usage = usage
    }

    /// Las llamadas a herramientas de la respuesta.
    public var toolCalls: [OpenAITools.ToolCall] { message.toolCalls ?? [] }
    /// El texto, sin espacios de más. Nil si no trae.
    public var text: String? {
        let trimmed = message.content?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    static func decode(_ data: Data) throws -> ChatResponse {
        struct Raw: Decodable {
            struct Choice: Decodable {
                var message: ChatMessage
                var finishReason: String?
                enum CodingKeys: String, CodingKey {
                    case message
                    case finishReason = "finish_reason"
                }
            }
            var id: String?
            var model: String?
            var choices: [Choice]
            var usage: Usage?
        }
        let raw = try JSONDecoder().decode(Raw.self, from: data)
        guard let choice = raw.choices.first else { throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "sin choices")) }
        return ChatResponse(id: raw.id, model: raw.model, message: choice.message, finishReason: choice.finishReason, usage: raw.usage)
    }
}

/// Lo que llega mientras el modelo escribe (streaming).
public enum ChatStreamEvent: Hashable, Sendable {
    /// Un pedazo de texto nuevo.
    case text(String)
    /// La respuesta completa, armada con todos los pedazos (también las llamadas a herramientas).
    case finished(ChatResponse)
}
