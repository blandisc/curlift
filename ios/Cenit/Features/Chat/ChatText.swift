import Foundation
import SwiftData
import CenitCore
import CenitTools
import CenitConnect

/// Todo el texto del chat, localizado (`Localizable.xcstrings`, español base e inglés): quién contesta, el estado vacío y
/// un texto humano por herramienta ("Leyó tu historial de press banca y tus récords").
enum ChatText {
    // MARK: Arriba

    /// "Modelo del iPhone · nada sale del teléfono", "DeepSeek · ve rutinas e historial".
    static func model(_ source: ChatSource) -> String {
        switch source {
        case .onDevice:
            return String(localized: "Modelo del iPhone · nada sale del teléfono")
        case .external(let name, let allowed):
            let seen = sees(allowed)
            return seen.isEmpty ? String(localized: "\(name) · recibe tus mensajes", comment: "Chat: qué ve el modelo externo")
                : String(localized: "\(name) · ve \(seen)", comment: "Chat: qué ve el modelo externo; la lista es «rutinas e historial»")
        case .unavailable:
            return String(localized: "Sin modelo", comment: "Chat: nadie contesta")
        }
    }

    /// "rutinas e historial" (sin salud: va dentro del historial y se nombra aparte en Tu asistente).
    static func sees(_ allowed: Set<DataCategory>) -> String {
        var names: [String] = []
        if allowed.contains(.routines) { names.append(String(localized: "rutinas", comment: "Chat: lo que ve el modelo externo")) }
        if allowed.contains(.history) { names.append(String(localized: "historial", comment: "Chat: lo que ve el modelo externo")) }
        if allowed.contains(.health) { names.append(String(localized: "salud", comment: "Chat: lo que ve el modelo externo")) }
        return names.formatted(.list(type: .and).locale(AppLanguage.locale))
    }

    // MARK: Vacío

    static var emptyTitle: String { String(localized: "¿Qué quieres saber o cambiar?") }

    /// Qué puede ver quien contesta.
    static func emptySubtitle(_ source: ChatSource) -> String {
        let tail = String(localized: "Lo que cambie espera tu sí y se puede deshacer.")
        switch source {
        case .onDevice:
            return String(localized: "Ve tus rutinas, tu historial y tus récords.") + " " + tail
        case .external(_, let allowed):
            let routines = allowed.contains(.routines), history = allowed.contains(.history)
            if routines, history { return String(localized: "Ve tus rutinas, tu historial y tus récords.") + " " + tail }
            if routines { return String(localized: "Ve tus rutinas y tu plan; tu historial no.") + " " + tail }
            if history { return String(localized: "Ve tu historial y tus récords; tus rutinas no.") }
            return String(localized: "El proveedor recibe lo que escribas. Puedes revisar sus permisos antes de enviar.")
        case .unavailable:
            return ConnectorServices.externalEnabled
                ? String(localized: "Prende el modelo del iPhone o conecta un modelo externo en Tu asistente.")
                : String(localized: "Prende el modelo del iPhone en Tu asistente.")
        }
    }

    static var unavailableTitle: String { String(localized: "Todavía nadie puede contestarte") }

    /// Las cuatro sugerencias del diseño.
    static var suggestions: [String] {
        [String(localized: "¿Qué me toca hoy?"),
         String(localized: "¿Por qué no subo en press banca?"),
         String(localized: "Arma una rutina de brazos de 40 min"),
         String(localized: "Mueve pierna al sábado")]
    }

    // MARK: Herramientas

    /// Una línea por grupo: las lecturas seguidas se juntan ("Leyó tu historial de press banca y tus récords"); cada
    /// escritura aplicada va sola. Las propuestas no llevan línea: las dice su tarjeta.
    static func lines(_ uses: [ChatToolUse]) -> [String] {
        var lines: [String] = []
        var reads: [String] = []
        // Lo que ya se nombró en el grupo no se repite ("tu historial de press banca y tus récords").
        var named: Set<String> = []
        func flush() {
            guard !reads.isEmpty else { return }
            let list = reads.formatted(.list(type: .and).locale(AppLanguage.locale))
            lines.append(String(localized: "Leyó \(list)", comment: "Chat: lo que consultó el modelo; la lista es «tu historial y tus récords»"))
            reads = []
            named = []
        }
        for use in uses where !use.isProposal {
            if let object = readObject(use, omitting: named) {
                if !reads.contains(object) { reads.append(object) }
                named.formUnion([argument("ejercicio", in: use), argument("rutina", in: use)].compactMap { $0?.lowercased() })
            } else if let line = writeLine(use) {
                flush()
                lines.append(line)
            }
        }
        flush()
        return lines
    }

    private static func argument(_ key: String, in use: ChatToolUse) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: Data(use.arguments.utf8)) as? [String: Any],
              let value = object[key] as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Lo que leyó, para "Leyó …": "tu historial de press banca", "tus récords", "tu semana".
    static func readObject(_ use: ChatToolUse, omitting named: Set<String> = []) -> String? {
        guard let tool = CenitToolName(rawValue: use.tool) else { return nil }
        let exercise = argument("ejercicio", in: use).flatMap { named.contains($0.lowercased()) ? nil : $0 }?
            .lowercased(with: AppLanguage.locale)
        let routine = argument("rutina", in: use).flatMap { named.contains($0.lowercased()) ? nil : $0 }
        switch tool {
        case .leerHistorial:
            if let exercise { return String(localized: "tu historial de \(exercise)", comment: "Chat: lo que leyó") }
            if let routine { return String(localized: "tu historial de \(routine)", comment: "Chat: lo que leyó") }
            return String(localized: "tu historial", comment: "Chat: lo que leyó")
        case .leerRecords:
            if let exercise { return String(localized: "tus récords de \(exercise)", comment: "Chat: lo que leyó") }
            return String(localized: "tus récords", comment: "Chat: lo que leyó")
        case .leerRutinas:
            if let routine { return String(localized: "la rutina \(routine)", comment: "Chat: lo que leyó") }
            return String(localized: "tus rutinas", comment: "Chat: lo que leyó")
        case .leerPrograma: return String(localized: "tu programa", comment: "Chat: lo que leyó")
        case .leerSemana: return String(localized: "tu semana", comment: "Chat: lo que leyó")
        case .leerCambios: return String(localized: "los cambios recientes", comment: "Chat: lo que leyó")
        default: return nil
        }
    }

    /// Lo que cambió (aplicado): "Cambió Empuje B", "Movió Pierna en tu semana", "Registró una sesión".
    static func writeLine(_ use: ChatToolUse) -> String? {
        guard let tool = CenitToolName(rawValue: use.tool) else { return nil }
        let routine = argument("rutina", in: use)
        switch tool {
        case .crearRutina:
            let name = argument("nombre", in: use) ?? ""
            return String(localized: "Creó la rutina \(name)", comment: "Chat: lo que hizo el modelo")
        case .modificarRutina:
            return String(localized: "Cambió \(routine ?? "")", comment: "Chat: lo que hizo el modelo")
        case .moverPlan:
            if let routine { return String(localized: "Movió \(routine) en tu semana", comment: "Chat: lo que hizo el modelo") }
            return String(localized: "Movió un día de tu semana", comment: "Chat: lo que hizo el modelo")
        case .registrarSesion:
            return String(localized: "Registró una sesión", comment: "Chat: lo que hizo el modelo")
        case .empezarSesion:
            if let routine { return String(localized: "Empezó \(routine)", comment: "Chat: lo que hizo el modelo") }
            return String(localized: "Empezó la sesión de hoy", comment: "Chat: lo que hizo el modelo")
        case .deshacerCambio:
            return String(localized: "Deshizo un cambio", comment: "Chat: lo que hizo el modelo")
        default:
            return nil
        }
    }

    // MARK: La tarjeta del cambio

    /// La tarjeta de un cambio propuesto ("Cambio en Empuje B · por revisar", "Press banca: 4 × 5 con 102.5 kg", la nota).
    struct Card: Equatable {
        var byline: String
        var title: String
        var detail: String?
    }

    @MainActor
    static func card(_ change: AgentChange, context: ModelContext, now: Date) -> Card {
        let text = AssistantChangeText(context: context, now: now)
        let routine = change.edits.first(where: { $0.entity.kind == "routine" }).flatMap { routineName($0.entity.id, context) }
        let byline: String = switch change.status {
        case .proposed:
            routine.map { String(localized: "Cambio en \($0) · por revisar", comment: "Chat: tarjeta del cambio") }
                ?? String(localized: "Cambio · por revisar", comment: "Chat: tarjeta del cambio")
        case .applied: String(localized: "Aplicado", comment: "Chat: tarjeta del cambio")
        case .rejected: String(localized: "Descartado", comment: "Chat: tarjeta del cambio")
        case .undone: String(localized: "Deshecho", comment: "Chat: tarjeta del cambio")
        }
        var proposed = change
        proposed.status = .proposed
        let title = setsTitle(change, context: context) ?? text.title(proposed)
        let detail = change.tool == CenitToolName.moverPlan.rawValue ? text.detail(proposed) : change.note ?? text.detail(proposed)
        return Card(byline: byline, title: title, detail: detail)
    }

    private static func routineName(_ key: String, _ context: ModelContext) -> String? {
        (try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)?.localizedName
    }

    /// "Press banca: 4 × 5 con 102.5 kg" cuando el cambio es la series de un solo ejercicio, todas iguales.
    @MainActor
    private static func setsTitle(_ change: AgentChange, context: ModelContext) -> String? {
        for edit in change.edits {
            guard case .update(let entity, "items", let fromValue, let toValue) = edit, entity.kind == "routine",
                  let from = ToolCodec.value([ToolRoutineItem].self, from: fromValue),
                  let to = ToolCodec.value([ToolRoutineItem].self, from: toValue) else { continue }
            let changed = to.filter { item in from.first { $0.ejercicioId == item.ejercicioId }?.series != item.series }
            guard changed.count == 1, let item = changed.first else { return nil }
            let work = item.series.filter { $0.tipo != SetKind.warmup.rawValue }
            guard let first = work.first, let reps = first.reps else { return nil }
            let weight = first.pesoKg
            guard work.allSatisfy({ $0.reps == reps && $0.pesoKg == weight }) else { return nil }
            let key = item.ejercicioId
            let name = (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first)?.localizedName ?? key
            return String(localized: "\(name): \(work.count) × \(reps) con \(MassText.string(weight))", comment: "Chat: tarjeta del cambio")
        }
        return nil
    }

    // MARK: VoiceOver

    static func yourMessage(_ text: String) -> String { String(localized: "Tú: \(text)", comment: "Chat, VoiceOver: tu mensaje") }
    static func reply(_ text: String) -> String { String(localized: "Curlift: \(text)", comment: "Chat, VoiceOver: la respuesta") }
    static func toolLine(_ text: String) -> String { String(localized: "Curlift consultó: \(text)", comment: "Chat, VoiceOver: lo que usó") }
}
