import Foundation
import SwiftData
import Observation
import CenitCore

/// La conversación del Chat con tu asistente v1. Vive en memoria mientras dura la app (`ChatStore`); guardarla no está
/// diseñado.
@MainActor
@Observable
final class ChatModel {
    /// Un renglón de la conversación, en orden.
    enum Item: Identifiable, Equatable {
        /// Lo que escribió la persona.
        case user(id: UUID, text: String)
        /// Lo que consultó o hizo el modelo en un turno (sin las propuestas).
        case tools(id: UUID, uses: [ChatToolUse])
        /// La respuesta, en texto limpio.
        case reply(id: UUID, text: String)
        /// Un cambio propuesto: la tarjeta con Descartar y Aplicar.
        case change(id: UUID, changeID: UUID)
        /// Lo que salió mal.
        case problem(id: UUID, text: String)

        var id: UUID {
            switch self {
            case .user(let id, _), .tools(let id, _), .reply(let id, _), .change(let id, _), .problem(let id, _): id
            }
        }
    }

    let engine: (any ChatEngine)?
    let context: ModelContext
    private let now: () -> Date
    private(set) var items: [Item] = []
    var draft = ""
    private(set) var isResponding = false
    /// Cambia al aplicar o descartar (para volver a leer las tarjetas).
    private(set) var revision = 0
    /// Lo que no se pudo aplicar (conflicto), para el aviso de la tarjeta.
    private(set) var problems: [UUID: String] = [:]
    /// Las propuestas del turno en curso (sus tarjetas van al final).
    @ObservationIgnored private var turnProposals: [UUID] = []

    init(engine: (any ChatEngine)?, context: ModelContext, now: @escaping () -> Date = { .now }) {
        self.engine = engine
        self.context = context
        self.now = now
    }

    var source: ChatSource { engine?.source ?? .unavailable }
    var isEmpty: Bool { items.isEmpty }
    var canSend: Bool { engine != nil && !isResponding && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    // MARK: Mandar

    /// Manda lo escrito (o una sugerencia) y espera la respuesta.
    func send(_ text: String? = nil) async {
        let prompt = (text ?? draft).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let engine, !isResponding, !prompt.isEmpty else { return }
        if text == nil { draft = "" }
        items.append(.user(id: UUID(), text: prompt))
        isResponding = true
        turnProposals = []
        do throws(ChatEngineError) {
            try await engine.send(prompt) { [weak self] event in
                guard let self else { return }
                switch event {
                case .text(let piece): appendReply(piece)
                case .tool(let use):
                    if use.isProposal, let id = use.changeID {
                        if !turnProposals.contains(id) { turnProposals.append(id) }
                    } else {
                        appendTool(use)
                    }
                }
            }
        } catch {
            if text == nil, draft.isEmpty { draft = prompt }
            items.append(.problem(id: UUID(), text: error.message))
        }
        // Las tarjetas van al final del turno, después de la respuesta (como en el diseño).
        for id in turnProposals { items.append(.change(id: UUID(), changeID: id)) }
        isResponding = false
    }

    private func appendReply(_ piece: String) {
        if case .reply(let id, let text)? = items.last {
            items[items.count - 1] = .reply(id: id, text: text + piece)
        } else {
            let trimmed = piece.drop { $0.isWhitespace || $0.isNewline }
            guard !trimmed.isEmpty else { return }
            items.append(.reply(id: UUID(), text: String(trimmed)))
        }
    }

    private func appendTool(_ use: ChatToolUse) {
        if case .tools(let id, let uses)? = items.last {
            items[items.count - 1] = .tools(id: id, uses: uses + [use])
        } else {
            items.append(.tools(id: UUID(), uses: [use]))
        }
    }

    // MARK: La tarjeta

    private var log: PersistentAgentChangeLog { PersistentAgentChangeLog(context: context) }

    /// El cambio como está ahora en el registro.
    func change(_ id: UUID) -> AgentChange? {
        _ = revision
        return log.record(id: id)?.change
    }

    func attribution(_ id: UUID) -> String? {
        change(id).map { AssistantChangeText(context: context, now: now()).row($0).byline }
    }

    func card(_ id: UUID) -> ChatText.Card? {
        change(id).map { ChatText.card($0, context: context, now: now()) }
    }

    /// "Aplicar": la persona confirma la propuesta (`PersistentAgentChangeLog.confirm`).
    func apply(_ id: UUID) {
        guard change(id)?.status == .proposed else { revision += 1; return }
        do throws(AgentUndoError) {
            try log.confirm(id, now: now())
            problems[id] = nil
        } catch {
            problems[id] = AssistantModel.message(error, verb: .apply)
        }
        revision += 1
    }

    /// "Descartar": no se toca nada (`PersistentAgentChangeLog.reject`).
    func discard(_ id: UUID) {
        guard change(id)?.status == .proposed else { revision += 1; return }
        log.reject(id, now: now())
        problems[id] = nil
        revision += 1
    }
}

/// La conversación de esta sesión de la app: se queda al salir del chat y volver, mientras contesta el mismo modelo.
@MainActor
enum ChatStore {
    private static var current: ChatModel?

    /// La conversación de ahora, o una nueva si cambió quién contesta (o el almacén).
    static func model(context: ModelContext, app: AppModel?) -> ChatModel {
        #if DEBUG || MUESTRA || VACIA
        if let demo = DemoScreen.fromLaunchArguments(), demo.isChat {
            if let current, current.context === context { return current }
            let model = ChatDemo.model(demo, context: context, app: app)
            current = model
            return model
        }
        #endif
        let engine = ChatServices.engine(context: context, app: app)
        if let current, current.context === context, current.source == (engine?.source ?? .unavailable) { return current }
        let model = ChatModel(engine: engine, context: context, now: { [weak app] in app?.now ?? .now })
        current = model
        return model
    }

    /// Al cambiar de modelo, clave o permisos, la conversación anterior ya no se reutiliza.
    static func reset() { current = nil }
}
