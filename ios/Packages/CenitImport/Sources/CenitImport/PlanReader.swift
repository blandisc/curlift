import Foundation
import CenitCore

/// Quién lee el texto.
public enum PlanReaderKind: String, Codable, Hashable, Sendable {
    /// El bloque cenit-1, sin modelo.
    case cenit1
    /// Foundation Models, en el teléfono.
    case localModel
    /// Un proveedor externo con la clave del usuario.
    case externalModel
    /// Pruebas y capturas.
    case fixed
}

public enum PlanReaderAvailability: Hashable, Sendable {
    case available
    case unavailable(ModelUnavailableReason)

    public var isAvailable: Bool { self == .available }
}

/// Convierte un texto pegado en un plan. Tres lectores: `Cenit1Reader` (determinista), `FoundationModelsReader`
/// (texto libre en el teléfono) y `FixedPlanReader` (pruebas). `ExternalModelReader` es el punto de extensión para
/// un modelo externo con la clave del usuario.
public protocol PlanReader: Sendable {
    var kind: PlanReaderKind { get }
    /// El texto sale del teléfono: antes de leer hace falta el permiso explícito del usuario.
    var sendsDataOffDevice: Bool { get }
    /// La persona ya dio permiso de mandar el texto (para un lector que lo manda fuera).
    var consentGranted: Bool { get }
    func availability() -> PlanReaderAvailability
    func read(_ text: String) async throws(PlanReadError) -> ImportedPlan
}

extension PlanReader {
    public var sendsDataOffDevice: Bool { false }
    public var consentGranted: Bool { false }
    public func availability() -> PlanReaderAvailability { .available }
}

/// El bloque cenit-1.
public struct Cenit1Reader: PlanReader {
    public init() {}
    public var kind: PlanReaderKind { .cenit1 }

    public func read(_ text: String) async throws(PlanReadError) -> ImportedPlan {
        try Cenit1.read(text)
    }
}

/// Lector de pruebas: regresa un plan fijo (o un error) sin modelo.
public struct FixedPlanReader: PlanReader {
    public var result: Result<ImportedPlan, PlanReadError>
    public var fixedAvailability: PlanReaderAvailability
    public var kind: PlanReaderKind

    public init(_ result: Result<ImportedPlan, PlanReadError>, availability: PlanReaderAvailability = .available,
                kind: PlanReaderKind = .fixed) {
        self.result = result
        self.fixedAvailability = availability
        self.kind = kind
    }

    public func availability() -> PlanReaderAvailability { fixedAvailability }

    public func read(_ text: String) async throws(PlanReadError) -> ImportedPlan {
        if case .unavailable(let reason) = fixedAvailability { throw .modelUnavailable(reason) }
        return try result.get()
    }
}

/// Lo que se le manda al modelo externo para leer un plan: las instrucciones (fijas, de Cénit) y el texto que pegó la
/// persona. Nada más: ni historial ni datos de salud.
public struct ExternalPlanPrompt: Hashable, Sendable {
    public var instructions: String
    public var text: String

    public init(instructions: String, text: String) {
        self.instructions = instructions
        self.text = text
    }
}

/// Un modelo externo (DeepSeek, OpenAI u otro con API tipo OpenAI) con la clave de la persona.
///
/// - La llamada va del teléfono al proveedor, sin servidor propio: la hace `transport`, que pone el conector
///   (`CenitConnect`). Sin `transport`, el proveedor no está conectado y lanza `.notConfigured`.
/// - Solo con permiso (`hasConsent`: el de "rutinas y planes" de ese proveedor). Sin permiso lanza `.consentRequired`
///   antes de mandar nada.
/// - Le pide al modelo el bloque cenit-1 y lo pasa por el mismo validador que un bloque pegado
///   (`Cenit1.plan(from:origin:)`): las reglas siguen siendo deterministas y todo se revisa antes de guardar.
public struct ExternalModelReader: PlanReader {
    /// Manda las instrucciones y el texto al proveedor y devuelve lo que contestó el modelo.
    public typealias Transport = @Sendable (ExternalPlanPrompt) async throws(PlanReadError) -> String

    public var provider: String
    public var model: String
    public var hasConsent: Bool
    public var transport: Transport?

    public init(provider: String, model: String, hasConsent: Bool = false, transport: Transport? = nil) {
        self.provider = provider
        self.model = model
        self.hasConsent = hasConsent
        self.transport = transport
    }

    public var kind: PlanReaderKind { .externalModel }
    public var sendsDataOffDevice: Bool { true }
    public var consentGranted: Bool { hasConsent }
    public func availability() -> PlanReaderAvailability { transport == nil ? .unavailable(.unsupported) : .available }

    /// El nombre que queda en el registro de agentes ("deepseek/deepseek-chat").
    public var modelName: String { "\(provider)/\(model)" }

    public func read(_ text: String) async throws(PlanReadError) -> ImportedPlan {
        guard hasConsent else { throw .consentRequired }
        guard let transport else { throw .notConfigured }
        let reply = try await transport(Self.prompt(for: text))
        return try Self.plan(fromReply: reply)
    }

    /// Lo que se manda: las instrucciones de cenit-1 y el texto tal cual.
    public static func prompt(for text: String, english: Bool = false) -> ExternalPlanPrompt {
        ExternalPlanPrompt(instructions: instructions(english: english), text: text)
    }

    public static func instructions(english: Bool) -> String {
        let rules = english
            ? "You convert gym training plans written in any way into the cenit-1 format. Copy exercise names exactly as written. Don't invent weights or rest times: if they aren't written, leave them out. One day is one routine. If the text doesn't say weeks, use 1. Answer only with the JSON block, with \"formato\": \"cenit-1\"."
            : "Conviertes planes de entrenamiento de gimnasio escritos como sea al formato cenit-1. Copia los nombres de los ejercicios tal cual vienen escritos. No inventes pesos ni descansos: si no vienen, no los pongas. Un día es una rutina. Si el texto no dice semanas, usa 1. Contesta solo con el bloque JSON, con \"formato\": \"cenit-1\"."
        return rules + "\n\n" + Cenit1Prompt.text(english: english)
    }

    /// Lee la respuesta del modelo: el bloque cenit-1 (aunque venga entre texto o sin la marca del formato).
    public static func plan(fromReply reply: String) throws(PlanReadError) -> ImportedPlan {
        switch Cenit1.locate(in: reply) {
        case .block(let value, _):
            return Cenit1.plan(from: value, origin: .freeText(reader: .externalModel))
        case .broken(let error):
            throw .syntax(error)
        case .none:
            // Sin la marca "cenit-1": el primer objeto JSON que traiga días.
            let chars = Array(reply)
            for (index, c) in chars.enumerated() where c == "{" {
                guard let (value, _) = try? LineJSON.parse(chars, from: index, startLine: 1) else { continue }
                if value["dias", "days"] != nil { return Cenit1.plan(from: value, origin: .freeText(reader: .externalModel)) }
            }
            throw .modelFailed
        }
    }
}

/// Lo que pasó al leer lo pegado.
public enum PlanReadOutcome: Sendable {
    case plan(ImportedPlan)
    case failed(PlanReadError)
}

/// Primero el bloque cenit-1; si no hay, texto libre con el lector de modelo (Foundation Models); siempre
/// con revisión después. Nada sale del teléfono sin permiso.
public struct PlanImporter: Sendable {
    public var freeText: (any PlanReader)?
    public var cenit1: any PlanReader

    public init(freeText: (any PlanReader)?, cenit1: any PlanReader = Cenit1Reader()) {
        self.freeText = freeText
        self.cenit1 = cenit1
    }

    /// Si el texto trae un bloque cenit-1 (aunque esté roto), no se manda al modelo.
    public static func hasCenit1Block(_ text: String) -> Bool { Cenit1.locate(in: text) != nil }

    public var freeTextAvailability: PlanReaderAvailability {
        freeText?.availability() ?? .unavailable(.unsupported)
    }

    public func read(_ text: String, consent: Bool = false) async -> PlanReadOutcome {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failed(.nothingFound) }
        if Self.hasCenit1Block(trimmed) {
            do { return .plan(try await cenit1.read(trimmed)) } catch { return .failed(error) }
        }
        guard let freeText else { return .failed(.modelUnavailable(.unsupported)) }
        if case .unavailable(let reason) = freeText.availability() { return .failed(.modelUnavailable(reason)) }
        if freeText.sendsDataOffDevice, !(consent || freeText.consentGranted) { return .failed(.consentRequired) }
        do {
            let plan = try await freeText.read(trimmed)
            guard !plan.routines.isEmpty, plan.exerciseCount > 0 else { return .failed(.nothingFound) }
            return .plan(plan)
        } catch {
            return .failed(error)
        }
    }
}

// MARK: - Registro de agentes

extension ImportedPlan {
    /// El cambio para el registro de agentes cuando el plan lo leyó un modelo. Crear rutinas es grande:
    /// la revisión ya es la confirmación, así que queda aplicado.
    public func agentChange(routineKeys: [String], programKey: String?, date: Date, modelName: String) -> AgentChange? {
        guard case .freeText(let reader) = origin, reader == .localModel || reader == .externalModel else { return nil }
        let actor: AgentActor = reader == .localModel ? .localModel(name: modelName) : .externalModel(provider: modelName, model: modelName)
        var edits: [AgentEdit] = zip(routineKeys, routines).map { key, routine in
            .create(entity: EntityRef(kind: "routine", id: key),
                    snapshot: .object(["name": .string(routine.name), "exercises": .array(routine.exercises.map { .string($0.name) })]))
        }
        if let programKey, let program {
            edits.append(.create(entity: EntityRef(kind: "program", id: programKey),
                                 snapshot: .object(["name": .string(program.name), "weeks": .number(Double(program.weeks))])))
        }
        var change = AgentChange(date: date, actor: actor, tool: "plan.import", note: name.isEmpty ? nil : name, edits: edits)
        change.status = .applied
        return change
    }
}
