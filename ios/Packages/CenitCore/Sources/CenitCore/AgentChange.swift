import Foundation

/// Valor JSON genérico, para guardar el antes y el después de cualquier campo sin atar el registro a un modelo.
public enum JSONValue: Codable, Hashable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([JSONValue].self) { self = .array(value) }
        else { self = .object(try container.decode([String: JSONValue].self)) }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

/// Quién hizo el cambio.
public enum AgentActor: Codable, Hashable, Sendable {
    case user
    /// Foundation Models en el teléfono.
    case localModel(name: String)
    /// Un modelo externo con la clave del usuario.
    case externalModel(provider: String, model: String)

    public var isAgent: Bool { self != .user }
}

/// Qué se tocó: tipo de entidad (rutina, ejercicio de rutina, día del programa, sesión…) e id.
public struct EntityRef: Codable, Hashable, Sendable {
    public var kind: String
    public var id: String

    public init(kind: String, id: String) {
        self.kind = kind
        self.id = id
    }
}

/// Una edición atómica y su inverso. Todo se puede deshacer aplicando `inverse`.
public enum AgentEdit: Codable, Hashable, Sendable {
    /// Cambia un campo (por ejemplo, `targetWeight` de 32 a 34, o la fecha de un día del plan).
    case update(entity: EntityRef, field: String, from: JSONValue, to: JSONValue)
    /// Crea una entidad con este contenido.
    case create(entity: EntityRef, snapshot: JSONValue)
    /// Borra una entidad; el contenido se guarda para poder restaurarla.
    case delete(entity: EntityRef, snapshot: JSONValue)

    public var inverse: AgentEdit {
        switch self {
        case .update(let entity, let field, let from, let to): .update(entity: entity, field: field, from: to, to: from)
        case .create(let entity, let snapshot): .delete(entity: entity, snapshot: snapshot)
        case .delete(let entity, let snapshot): .create(entity: entity, snapshot: snapshot)
        }
    }

    public var entity: EntityRef {
        switch self {
        case .update(let entity, _, _, _), .create(let entity, _), .delete(let entity, _): entity
        }
    }
}

public enum AgentChangeMagnitude: String, Codable, Sendable {
    /// Se aplica y queda en el registro ("Esto cambió tu asistente").
    case small
    /// Pide confirmación antes de aplicarse.
    case large
}

public enum AgentChangeStatus: String, Codable, Sendable {
    /// Grande y esperando confirmación.
    case proposed
    case applied
    case rejected
    case undone
}

/// Un cambio en el registro de agentes. Solo el tipo; la UI y la persistencia van después.
public struct AgentChange: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var date: Date
    public var actor: AgentActor
    /// Nombre estable de la herramienta que lo hizo (por ejemplo, `routine.updateSet`).
    public var tool: String
    /// Frase corta del agente, tal cual, para el registro. La UI arma su propio texto con `edits`.
    public var note: String?
    public var edits: [AgentEdit]
    public var magnitude: AgentChangeMagnitude
    public var status: AgentChangeStatus

    public init(id: UUID = UUID(), date: Date, actor: AgentActor, tool: String, note: String? = nil, edits: [AgentEdit],
                magnitude: AgentChangeMagnitude? = nil) {
        self.id = id
        self.date = date
        self.actor = actor
        self.tool = tool
        self.note = note
        self.edits = edits
        let magnitude = magnitude ?? Self.classify(edits)
        self.magnitude = magnitude
        self.status = magnitude == .large && actor.isAgent ? .proposed : .applied
    }

    /// Requiere confirmación: es grande y lo hizo un agente.
    public var requiresConfirmation: Bool { magnitude == .large && actor.isAgent }

    /// Ediciones para deshacerlo, en orden inverso.
    public var undo: [AgentEdit] { edits.reversed().map(\.inverse) }

    /// Más de este número de ediciones es un cambio grande.
    public static let smallEditLimit = 3

    /// Regla: es grande si borra algo, si crea una rutina o un programa, o si toca más de 3 cosas.
    public static func classify(_ edits: [AgentEdit]) -> AgentChangeMagnitude {
        if edits.count > smallEditLimit { return .large }
        for edit in edits {
            switch edit {
            case .delete: return .large
            case .create(let entity, _) where ["routine", "program"].contains(entity.kind): return .large
            default: continue
            }
        }
        return .small
    }
}
