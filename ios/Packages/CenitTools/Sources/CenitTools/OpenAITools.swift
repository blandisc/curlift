import Foundation

/// Tool calling compatible con OpenAI (Chat Completions y lo que usan DeepSeek, OpenRouter y otros).
///
/// - `tools(english:)`: el arreglo `tools` de la petición, `[{"type": "function", "function": {name, description,
///   parameters}}]`, con el esquema JSON de cada entrada.
/// - `run(_:on:)`: ejecuta los `tool_calls` de una respuesta y arma los mensajes `role: "tool"` para mandar de vuelta.
///
/// El conector de red (la clave del usuario, del teléfono al proveedor) va aparte; esto solo es el formato.
public enum OpenAITools {
    /// Una llamada de herramienta tal como llega en `choices[0].message.tool_calls`.
    public struct ToolCall: Codable, Hashable, Sendable {
        public struct Function: Codable, Hashable, Sendable {
            public var name: String
            /// Los argumentos como texto JSON (así los manda la API).
            public var arguments: String

            public init(name: String, arguments: String) {
                self.name = name
                self.arguments = arguments
            }
        }

        public var id: String
        public var type: String
        public var function: Function

        public init(id: String, name: String, arguments: String) {
            self.id = id
            self.type = "function"
            self.function = Function(name: name, arguments: arguments)
        }
    }

    /// El mensaje con la respuesta de una herramienta.
    public struct ToolMessage: Codable, Hashable, Sendable {
        public var role: String
        public var toolCallId: String
        public var content: String

        public init(toolCallId: String, content: String) {
            role = "tool"
            self.toolCallId = toolCallId
            self.content = content
        }

        enum CodingKeys: String, CodingKey {
            case role
            case toolCallId = "tool_call_id"
            case content
        }
    }

    /// El arreglo `tools` como valor JSON (determinista, para el snapshot).
    public static func tools(english: Bool = false, only names: [CenitToolName]? = nil) -> JSONSchemaValue {
        let selected = CenitToolCatalog.all.filter { names?.contains($0.name) ?? true }
        return .array(selected.map { tool in
            .object([
                "type": "function",
                "function": .object([
                    "name": .string(tool.name.rawValue),
                    "description": .string(tool.description(english: english)),
                    "parameters": tool.input.json,
                ]),
            ])
        })
    }

    /// El arreglo `tools` como texto JSON.
    public static func toolsJSON(english: Bool = false, only names: [CenitToolName]? = nil) -> String {
        tools(english: english, only: names).prettyJSON()
    }

    /// Ejecuta las llamadas en orden y devuelve un mensaje `tool` por cada una (los errores también: el modelo los lee).
    @MainActor
    public static func run(_ calls: [ToolCall], on toolbox: CenitToolbox) -> [ToolMessage] {
        calls.map { ToolMessage(toolCallId: $0.id, content: toolbox.call($0.function.name, arguments: $0.function.arguments)) }
    }

    /// Lee los `tool_calls` del mensaje de una respuesta (`choices[0].message`).
    public static func toolCalls(fromMessage data: Data) -> [ToolCall] {
        struct Message: Decodable { var toolCalls: [ToolCall]?
            enum CodingKeys: String, CodingKey { case toolCalls = "tool_calls" }
        }
        return (try? JSONDecoder().decode(Message.self, from: data))?.toolCalls ?? []
    }
}
