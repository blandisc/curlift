import Foundation

/// Un esquema JSON (el subconjunto que entienden OpenAI, DeepSeek y MCP): tipos, descripciones, enumeraciones, rangos,
/// arreglos y objetos con sus obligatorios. Se escribe a mano para cada herramienta y se exporta siempre igual (llaves
/// ordenadas), así una prueba de snapshot detecta cualquier cambio que rompa a un agente.
public indirect enum JSONSchema: Hashable, Sendable {
    case string(description: String? = nil, values: [String]? = nil, format: String? = nil)
    case integer(description: String? = nil, minimum: Int? = nil, maximum: Int? = nil)
    case number(description: String? = nil, minimum: Double? = nil, maximum: Double? = nil)
    case boolean(description: String? = nil)
    case array(_ items: JSONSchema, description: String? = nil, minItems: Int? = nil)
    case object(_ properties: [(String, JSONSchema)], required: [String] = [], description: String? = nil)
    /// Puede faltar o ser `null` (en salidas).
    case nullable(JSONSchema)

    public static func == (lhs: JSONSchema, rhs: JSONSchema) -> Bool { lhs.json == rhs.json }
    public func hash(into hasher: inout Hasher) { hasher.combine(json) }

    /// El esquema como valor JSON.
    public var json: JSONSchemaValue {
        switch self {
        case .string(let description, let values, let format):
            var out: [String: JSONSchemaValue] = ["type": "string"]
            if let description { out["description"] = .string(description) }
            if let values { out["enum"] = .array(values.map(JSONSchemaValue.string)) }
            if let format { out["format"] = .string(format) }
            return .object(out)
        case .integer(let description, let minimum, let maximum):
            var out: [String: JSONSchemaValue] = ["type": "integer"]
            if let description { out["description"] = .string(description) }
            if let minimum { out["minimum"] = .number(Double(minimum)) }
            if let maximum { out["maximum"] = .number(Double(maximum)) }
            return .object(out)
        case .number(let description, let minimum, let maximum):
            var out: [String: JSONSchemaValue] = ["type": "number"]
            if let description { out["description"] = .string(description) }
            if let minimum { out["minimum"] = .number(minimum) }
            if let maximum { out["maximum"] = .number(maximum) }
            return .object(out)
        case .boolean(let description):
            var out: [String: JSONSchemaValue] = ["type": "boolean"]
            if let description { out["description"] = .string(description) }
            return .object(out)
        case .array(let items, let description, let minItems):
            var out: [String: JSONSchemaValue] = ["type": "array", "items": items.json]
            if let description { out["description"] = .string(description) }
            if let minItems { out["minItems"] = .number(Double(minItems)) }
            return .object(out)
        case .object(let properties, let required, let description):
            var props: [String: JSONSchemaValue] = [:]
            for (name, schema) in properties { props[name] = schema.json }
            var out: [String: JSONSchemaValue] = ["type": "object", "properties": .object(props),
                                                  "additionalProperties": .bool(false)]
            if !required.isEmpty { out["required"] = .array(required.map(JSONSchemaValue.string)) }
            if let description { out["description"] = .string(description) }
            return .object(out)
        case .nullable(let inner):
            guard case .object(var out) = inner.json, case .string(let type)? = out["type"] else { return inner.json }
            out["type"] = .array([.string(type), "null"])
            return .object(out)
        }
    }

    /// Los nombres de las propiedades de un objeto (para pruebas y para el adaptador de Foundation Models).
    public var propertyNames: [String] {
        if case .object(let properties, _, _) = self { return properties.map(\.0) }
        return []
    }
}

/// Valor JSON del esquema, con salida determinista (llaves ordenadas).
public enum JSONSchemaValue: Hashable, Sendable, Encodable, ExpressibleByStringLiteral {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([JSONSchemaValue])
    case object([String: JSONSchemaValue])

    public init(stringLiteral value: String) { self = .string(value) }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value):
            if value.rounded() == value, abs(value) < 1e15 { try container.encode(Int(value)) } else { try container.encode(value) }
        case .bool(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }

    /// JSON con llaves ordenadas y sangría: la forma del snapshot.
    public func prettyJSON() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}
