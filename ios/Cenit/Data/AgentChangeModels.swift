import Foundation
import SwiftData
import CenitCore

// El registro de cambios hechos por agentes, guardado en SwiftData.
//
// - `AgentChangeRecord`: un `AgentChange` de CenitCore en JSON, con su actor, fecha, herramienta y estado en columnas
//   propias para filtrar y ordenar. Toda propiedad tiene valor por omisión (listo para CloudKit).
// - `PersistentAgentChangeLog`: guarda, lista y deshace. Deshacer aplica el `inverse` de cada edición en orden inverso
//   (`AgentChange.undo`) con `AgentEditApplier`.
//
// La pantalla es Tu asistente v1 (`Features/Asistente`): "Por revisar" (`confirm` y `reject`) y "Cambios recientes"
// (`undo` y `redo`).

@Model
final class AgentChangeRecord {
    /// `AgentChange.id`.
    var changeID: String = ""
    var date: Date = Date.now
    /// `AgentActor` en JSON.
    var actorData: Data?
    /// "user", "localModel" o "externalModel", para filtrar sin decodificar.
    var actorKind: String = "user"
    /// La herramienta estable que lo hizo (`plan.import`, `routine.updateSet`…).
    var tool: String = ""
    var magnitudeRaw: String = AgentChangeMagnitude.small.rawValue
    var statusRaw: String = AgentChangeStatus.applied.rawValue
    /// El `AgentChange` completo en JSON (ediciones con su antes y después).
    var changeData: Data?
    /// Cuándo se deshizo, confirmó o rechazó por última vez.
    var resolvedAt: Date?

    /// Vacío, para restaurar un respaldo campo por campo (`BackupRestore`).
    init() {}

    init(_ change: AgentChange) {
        changeID = change.id.uuidString
        date = change.date
        actorData = try? JSONEncoder().encode(change.actor)
        actorKind = Self.kind(of: change.actor)
        tool = change.tool
        magnitudeRaw = change.magnitude.rawValue
        statusRaw = change.status.rawValue
        changeData = try? JSONEncoder().encode(change)
    }

    static func kind(of actor: AgentActor) -> String {
        switch actor {
        case .user: "user"
        case .localModel: "localModel"
        case .externalModel: "externalModel"
        }
    }

    var status: AgentChangeStatus {
        get { AgentChangeStatus(rawValue: statusRaw) ?? .applied }
        set { statusRaw = newValue.rawValue }
    }

    /// El cambio tal como se guardó, con el estado de ahora.
    var change: AgentChange? {
        guard var change = changeData.flatMap({ try? JSONDecoder().decode(AgentChange.self, from: $0) }) else { return nil }
        change.status = status
        return change
    }
}

enum AgentChangeSchema {
    static let models: [any PersistentModel.Type] = [AgentChangeRecord.self]
}

/// Dónde queda el registro de cambios hechos por un modelo.
@MainActor
protocol AgentChangeRecorder {
    func record(_ change: AgentChange)
}

/// Por qué no se pudo deshacer.
enum AgentUndoError: Error, Equatable {
    case notFound
    /// Solo se deshace lo aplicado.
    case notApplied(AgentChangeStatus)
    /// La app no sabe aplicar esta edición (tipo de entidad o campo desconocido).
    case unsupported(AgentEdit)
    /// Lo que hay ya no es lo que dejó el agente (la persona lo cambió después): no se pisa.
    case conflict(AgentEdit)
}

/// El registro en SwiftData.
@MainActor
struct PersistentAgentChangeLog: AgentChangeRecorder {
    let context: ModelContext

    func record(_ change: AgentChange) {
        context.insert(AgentChangeRecord(change))
        context.saveOrReport()
    }

    /// Todos, del más reciente al más viejo.
    func all() -> [AgentChange] {
        let descriptor = FetchDescriptor<AgentChangeRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        return ((try? context.fetch(descriptor)) ?? []).compactMap(\.change)
    }

    /// Los que hizo un agente (no la persona): lo que lista "Esto cambió tu asistente".
    func agentChanges() -> [AgentChange] { all().filter { $0.actor.isAgent } }

    /// Los grandes que esperan confirmación.
    func pending() -> [AgentChange] { all().filter { $0.status == .proposed } }

    func record(id: UUID) -> AgentChangeRecord? {
        let key = id.uuidString
        return try? context.fetch(FetchDescriptor<AgentChangeRecord>(predicate: #Predicate { $0.changeID == key })).first
    }

    /// Deshace un cambio aplicado: aplica el `inverse` de cada edición, de la última a la primera. Primero revisa que todas
    /// se puedan aplicar; si una no, no toca nada.
    func undo(_ id: UUID, now: Date = .now) throws(AgentUndoError) {
        guard let record = record(id: id), let change = record.change else { throw .notFound }
        guard change.status == .applied else { throw .notApplied(change.status) }
        let applier = AgentEditApplier(context: context, now: now)
        let edits = change.undo
        for edit in edits { try applier.check(edit) }
        for edit in edits { try applier.apply(edit) }
        record.status = .undone
        record.resolvedAt = now
        context.saveOrReport()
    }

    /// Un cambio grande propuesto: la persona lo confirma (se aplica) o lo rechaza (no se toca nada).
    func confirm(_ id: UUID, now: Date = .now) throws(AgentUndoError) {
        guard let record = record(id: id), let change = record.change else { throw .notFound }
        guard change.status == .proposed else { throw .notApplied(change.status) }
        let applier = AgentEditApplier(context: context, now: now)
        for edit in change.edits { try applier.check(edit) }
        for edit in change.edits { try applier.apply(edit) }
        record.status = .applied
        record.resolvedAt = now
        context.saveOrReport()
    }

    /// Rehace un cambio deshecho: vuelve a aplicar sus ediciones, en orden. Igual que deshacer, primero revisa que todas
    /// se puedan aplicar (que lo de ahora siga siendo lo de antes del cambio); si una no, no toca nada (`conflict`).
    func redo(_ id: UUID, now: Date = .now) throws(AgentUndoError) {
        guard let record = record(id: id), let change = record.change else { throw .notFound }
        guard change.status == .undone else { throw .notApplied(change.status) }
        let applier = AgentEditApplier(context: context, now: now)
        for edit in change.edits { try applier.check(edit) }
        for edit in change.edits { try applier.apply(edit) }
        record.status = .applied
        record.resolvedAt = now
        context.saveOrReport()
    }

    func reject(_ id: UUID, now: Date = .now) {
        guard let record = record(id: id), record.status == .proposed else { return }
        record.status = .rejected
        record.resolvedAt = now
        context.saveOrReport()
    }
}

/// Aplica una edición de agente a SwiftData. Entiende lo que producen Importar plan (borrar una rutina con
/// `RoutineDeletion`, terminar un programa creado) y las herramientas de agentes (`Agents/AgentToolEdits.swift`: crear y
/// cambiar rutinas completas, registrar y descartar sesiones, el día preferido del programa), además de cambiar el nombre,
/// los minutos o los días de una rutina. Importar guarda la foto completa de cada rutina (`ImportSaver.fullSnapshots`):
/// deshacer la borra y rehacer la recrea con sus series.
@MainActor
struct AgentEditApplier {
    let context: ModelContext
    var now: Date = .now

    private func routine(_ key: String) -> Routine? {
        try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
    }

    private func program(_ runID: String) -> EnrolledProgram? {
        try? context.fetch(FetchDescriptor<EnrolledProgram>(predicate: #Predicate { $0.runID == runID })).first
    }

    /// El valor de un campo de rutina como JSON (para comparar con el `from` de la edición).
    private func value(of field: String, in routine: Routine) -> JSONValue? {
        switch field {
        case "name": .string(routine.name)
        case "estimatedMinutes": .number(Double(routine.estimatedMinutes))
        case "weekdays": .array(routine.weekdays.sorted().map { .number(Double($0)) })
        default: nil
        }
    }

    /// Revisa que la edición se pueda aplicar, sin aplicarla.
    func check(_ edit: AgentEdit) throws(AgentUndoError) {
        // Lo que producen las herramientas de agentes (`Agents/AgentToolEdits.swift`): rutinas completas, sesiones, días
        // del programa.
        if try checkToolEdit(edit) { return }
        switch edit {
        case .delete(let entity, _) where entity.kind == "routine":
            // Si ya no existe, deshacer no tiene nada que quitar.
            return
        case .delete(let entity, _) where entity.kind == "program":
            return
        case .update(let entity, let field, let from, _) where entity.kind == "routine":
            guard let routine = routine(entity.id) else { throw .conflict(edit) }
            guard let current = value(of: field, in: routine) else { throw .unsupported(edit) }
            guard current == from else { throw .conflict(edit) }
        default:
            throw .unsupported(edit)
        }
    }

    func apply(_ edit: AgentEdit) throws(AgentUndoError) {
        if try applyToolEdit(edit) { return }
        switch edit {
        case .delete(let entity, _) where entity.kind == "routine":
            if let routine = routine(entity.id) { RoutineDeletion.delete(routine, context: context) }
        case .delete(let entity, _) where entity.kind == "program":
            if let enrolled = program(entity.id) { ProgramStore.end(enrolled, context: context, now: now) }
        case .update(let entity, let field, _, let to) where entity.kind == "routine":
            guard let routine = routine(entity.id) else { throw .conflict(edit) }
            switch (field, to) {
            case ("name", .string(let name)):
                routine.name = name
            case ("estimatedMinutes", .number(let minutes)):
                routine.estimatedMinutes = Int(minutes)
            case ("weekdays", .array(let days)):
                routine.weekdays = Set(days.compactMap { if case .number(let n) = $0 { Int(n) } else { nil } })
            default:
                throw .unsupported(edit)
            }
            context.saveOrReport()
        default:
            throw .unsupported(edit)
        }
    }
}
