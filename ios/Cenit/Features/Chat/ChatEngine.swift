import Foundation
import CenitCore
import CenitTools
import CenitConnect

// El motor del Chat con tu asistente v1: un solo protocolo, `ChatEngine`, con tres motores.
//
// - `OnDeviceChatEngine` (`ChatEngines.swift`): el modelo del iPhone, `LanguageModelSession` con
//   `CenitFoundationModelsTools`. Nada sale del teléfono.
// - `ExternalChatEngine` (`ChatEngines.swift`): el modelo externo, `ExternalToolRunner` sobre `ConsentedChat`:
//   solo se ofrecen las herramientas con permiso y lo que sale se filtra.
// - `ScriptedChatEngine` (aquí): contesta con un guion; para las demos (`-cenitScreen chat-…`) y las pruebas.
//
// Las herramientas son las mismas de `CenitToolbox`: toda escritura queda en el registro de agentes, y lo
// grande queda `proposed` hasta que la persona toque Aplicar.

/// Quién contesta, para el encabezado y el estado vacío.
enum ChatSource: Equatable {
    /// El modelo del iPhone.
    case onDevice
    /// Un modelo externo: el proveedor y qué puede ver.
    case external(name: String, allowed: Set<DataCategory>)
    /// Ninguno: el del iPhone no está (o está apagado) y no hay uno externo.
    case unavailable
}

/// Una herramienta que el modelo usó y que corrió (con permiso y sin error).
struct ChatToolUse: Hashable, Sendable {
    /// El nombre estable (`leer_historial`…).
    var tool: String
    /// Los argumentos en JSON, como los mandó el modelo.
    var arguments: String
    /// El cambio que dejó en el registro, si escribió.
    var changeID: UUID?
    /// `applied`, `proposed`…
    var changeStatus: String?

    var isProposal: Bool { changeStatus == AgentChangeStatus.proposed.rawValue }
}

/// Lo que llega mientras el modelo contesta.
enum ChatEngineEvent: Hashable, Sendable {
    /// Un pedazo de texto nuevo.
    case text(String)
    /// Una herramienta que corrió.
    case tool(ChatToolUse)
}

/// Por qué no contestó, para la persona.
struct ChatEngineError: Error, Equatable {
    var message: String
}

/// Un motor del chat. La conversación vive en el motor (en memoria, mientras dura la app).
@MainActor
protocol ChatEngine: AnyObject {
    var source: ChatSource { get }
    /// Manda lo que escribió la persona. Los eventos llegan en orden por `onEvent`; regresa cuando el modelo terminó.
    func send(_ prompt: String, onEvent: @escaping @MainActor (ChatEngineEvent) -> Void) async throws(ChatEngineError)
}

extension ChatToolUse {
    /// Lee la respuesta de `CenitToolbox.call`: si salió bien y qué cambio dejó. Nil si falló (no se muestra como usada).
    static func from(tool: String, arguments: String, response: String) -> ChatToolUse? {
        guard let object = try? JSONSerialization.jsonObject(with: Data(response.utf8)) as? [String: Any],
              object["ok"] as? Bool == true else { return nil }
        let change = (object["resultado"] as? [String: Any])?["cambio"] as? [String: Any]
        return ChatToolUse(tool: tool, arguments: arguments, changeID: (change?["id"] as? String).flatMap(UUID.init(uuidString:)),
                           changeStatus: change?["estado"] as? String)
    }
}

// MARK: - Con guion

/// Contesta con un guion: cada turno llama sus herramientas de verdad (sobre `CenitToolbox`, así quedan en el registro) y
/// luego escribe su respuesta en pedazos, como un modelo con streaming.
@MainActor
final class ScriptedChatEngine: ChatEngine {
    enum Step {
        /// Llama la herramienta tal cual.
        case call(CenitToolName, arguments: String)
        /// Llama la herramienta y deja lo que escriba como propuesta, aunque sea chico (para la tarjeta de "Por revisar").
        case propose(CenitToolName, arguments: String)
    }

    struct Turn {
        var steps: [Step]
        var reply: String
    }

    let source: ChatSource
    private let backend: (any CenitToolBackend)?
    private let actor: AgentActor
    private(set) var turns: [Turn]
    /// Lo que le escribieron, en orden.
    private(set) var prompts: [String] = []
    /// Espera entre pedazos de texto (cero en pruebas y capturas).
    var pause: Duration = .zero

    init(source: ChatSource, backend: (any CenitToolBackend)?, actor: AgentActor, turns: [Turn]) {
        self.source = source
        self.backend = backend
        self.actor = actor
        self.turns = turns
    }

    func send(_ prompt: String, onEvent: @escaping @MainActor (ChatEngineEvent) -> Void) async throws(ChatEngineError) {
        prompts.append(prompt)
        guard !turns.isEmpty else {
            throw ChatEngineError(message: String(localized: "El guion de esta demo ya no tiene más respuestas."))
        }
        let turn = turns.removeFirst()
        for step in turn.steps {
            if let use = run(step) { onEvent(.tool(use)) }
        }
        for piece in Self.pieces(turn.reply) {
            onEvent(.text(piece))
            if pause > .zero { try? await Task.sleep(for: pause) }
        }
    }

    private func run(_ step: Step) -> ChatToolUse? {
        guard let backend else { return nil }
        switch step {
        case .call(let tool, let arguments):
            let response = CenitToolbox(backend: backend, actor: actor).call(tool.rawValue, arguments: arguments)
            return ChatToolUse.from(tool: tool.rawValue, arguments: arguments, response: response)
        case .propose(let tool, let arguments):
            let proposing = ProposingToolBackend(backend)
            let response = CenitToolbox(backend: proposing, actor: actor).call(tool.rawValue, arguments: arguments)
            guard var use = ChatToolUse.from(tool: tool.rawValue, arguments: arguments, response: response) else { return nil }
            use.changeID = proposing.committed?.id ?? use.changeID
            use.changeStatus = proposing.committed?.status.rawValue ?? use.changeStatus
            return use
        }
    }

    /// El texto en pedazos de una palabra (con su espacio), como llega con streaming.
    static func pieces(_ text: String) -> [String] {
        var pieces: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if character == " " {
                pieces.append(current)
                current = ""
            }
        }
        if !current.isEmpty { pieces.append(current) }
        return pieces
    }
}

/// Envuelve un backend y deja como propuesta todo cambio que se guarde (aunque sea chico). Solo para los guiones.
@MainActor
final class ProposingToolBackend: CenitToolBackend {
    let base: any CenitToolBackend
    /// El último cambio que se guardó.
    private(set) var committed: AgentChange?

    init(_ base: any CenitToolBackend) { self.base = base }

    var now: Date { base.now }
    var calendar: Calendar { base.calendar }
    var unit: ToolUnit { base.unit }
    func exercises() -> [ToolExercise] { base.exercises() }
    func exerciseAliases() -> [String: [String]] { base.exerciseAliases() }
    func routines() -> [ToolRoutine] { base.routines() }
    func sessions() -> [SesionOut] { base.sessions() }
    func openSession() -> SesionAbiertaOut? { base.openSession() }
    func program() -> ProgramaOut? { base.program() }
    func week(containing date: Date) -> LeerSemanaOutput { base.week(containing: date) }

    func commit(_ change: AgentChange) throws(ToolError) {
        let proposal = AgentChange(id: change.id, date: change.date, actor: change.actor, tool: change.tool, note: change.note,
                                   edits: change.edits, magnitude: .large)
        try base.commit(proposal)
        committed = proposal
    }

    func recordApplied(_ change: AgentChange) { base.recordApplied(change) }
    func changes() -> [AgentChange] { base.changes() }
    func undo(_ id: UUID) throws(ToolError) { try base.undo(id) }
    func confirm(_ id: UUID) throws(ToolError) { try base.confirm(id) }
    func reject(_ id: UUID) { base.reject(id) }
    func startSession(routineID: String) throws(ToolError) -> SesionAbiertaOut { try base.startSession(routineID: routineID) }
}
