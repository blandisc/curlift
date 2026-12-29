import Foundation
import SwiftData
import CenitCore
import CenitTools
import CenitConnect

/// Lo que proponen Claude y ChatGPT, en el registro de cambios como **propuesto**. De aquí nunca sale un cambio
/// aplicado: eso solo lo hace la persona en «Por revisar» (`AssistantModel.apply`).
@MainActor
struct AssistantProposals {
    let context: ModelContext
    let now: Date
    var defaults: UserDefaults = .standard

    /// Lo mismo que cuida el servicio, otra vez aquí: si él fallara, el iPhone no se llena ni acepta algo viejo.
    static let limit = 10
    static let lifetime: TimeInterval = 7 * 86_400
    private static let mark = "mcp:"

    private var log: PersistentAgentChangeLog { PersistentAgentChangeLog(context: context) }

    /// Lo propuso un asistente conectado (no Siri ni el modelo del iPhone).
    static func isAssistant(_ actor: AgentActor) -> Bool {
        if case .externalModel(_, let model) = actor { model.hasPrefix(mark) } else { false }
    }

    // MARK: Recibir

    /// Guarda lo nuevo y contesta lo que ya se decidió. Lo que el servicio ya no trae (caducó, se desconectó) se quita.
    func review(_ proposals: [AssistantProposal]) -> [String: AssistantProposal.Outcome] {
        var outcomes: [String: AssistantProposal.Outcome] = [:]
        let live = Set(proposals.compactMap(\.changeID))
        var waiting = log.pending().filter { Self.isAssistant($0.actor) }
        for change in waiting where !live.contains(change.id) { drop(change.id) }
        waiting.removeAll { !live.contains($0.id) }
        var count = waiting.count
        for proposal in proposals.sorted(by: { $0.created < $1.created }) {
            guard let id = proposal.changeID else { continue }
            if let record = log.record(id: id) {
                switch record.status {
                case .applied, .undone: outcomes[proposal.id] = .applied
                case .rejected: outcomes[proposal.id] = .discarded
                case .proposed:
                    guard change(for: proposal, id: id) == nil else { continue }
                    drop(id)
                    count -= 1
                    outcomes[proposal.id] = .doesNotFit
                }
                continue
            }
            guard count < Self.limit, !isOld(proposal.created), let change = change(for: proposal, id: id) else {
                outcomes[proposal.id] = .doesNotFit
                continue
            }
            log.record(change)
            count += 1
        }
        return outcomes
    }

    func isOld(_ date: Date) -> Bool { now.timeIntervalSince(date) >= Self.lifetime || date.timeIntervalSince(now) > 86_400 }

    /// Una propuesta que ya no sirve se quita sin decir «descartado»: la persona no la descartó.
    func drop(_ id: UUID) {
        guard let record = log.record(id: id), record.status == .proposed else { return }
        context.delete(record)
        context.saveOrReport()
    }

    private func routine(_ key: String) -> Routine? {
        try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
    }

    /// El cambio para el registro. Nil si ya no encaja con lo que hay: otra rutina, otro ejercicio en ese lugar, otras series.
    func change(for proposal: AssistantProposal, id: UUID) -> AgentChange? {
        let actor = AgentActor.externalModel(provider: proposal.client.name, model: Self.mark + proposal.connection)
        let tool: CenitToolName
        let edits: [AgentEdit]
        switch proposal.change {
        case .sets(let key, let exercise, let position, let before, let after):
            // El servicio cuenta desde 1.
            guard let routine = routine(key), let edit = setsEdit(routine, exercise: exercise, at: position - 1, before: before, after: after) else { return nil }
            (tool, edits) = (.modificarRutina, [edit])
        case .day(let key, let from, let to):
            guard let routine = routine(key), routine.weekdays.contains(from), !routine.weekdays.contains(to),
                  let moves = dayEdits(key, from: from, to: to, actor: actor) else { return nil }
            (tool, edits) = (.moverPlan, moves)
        }
        // Siempre grande: por chico que sea, espera el sí de la persona.
        return AgentChange(id: id, date: proposal.created, actor: actor, tool: tool.rawValue, edits: edits, magnitude: .large)
    }

    private func setsEdit(_ routine: Routine, exercise: String, at position: Int, before: [CopyShape.Serie], after: [CopyShape.Serie]) -> AgentEdit? {
        let rows = AssistantPlan(context: context, now: now, leavesPhone: true).rows(of: routine)
        guard rows.indices.contains(position), rows[position].exercise.key == exercise, !rows[position].isFixed else { return nil }
        let planned = rows[position].sets
        guard Self.same(before, planned.map(CopyShape.Serie.init)), let sets = Self.sets(from: planned, to: after, exercise: rows[position].exercise),
              !AcceptedLoad.same(sets, planned) else { return nil }
        let from = routine.toolItems
        var to = from
        to[position].series = sets.map(ToolSet.init(spec:))
        return Self.itemsEdit(routine.key, from: from, to: to)
    }

    private static func itemsEdit(_ routine: String, from: [ToolRoutineItem], to: [ToolRoutineItem]) -> AgentEdit {
        .update(entity: EntityRef(kind: "routine", id: routine), field: "items", from: ToolCodec.jsonValue(from), to: ToolCodec.jsonValue(to))
    }

    static func same(_ a: [CopyShape.Serie], _ b: [CopyShape.Serie]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy {
            abs($0.k - $1.k) < 0.0015 && $0.r == $1.r && $0.s == $1.s && $0.t == $1.t && $0.l == $1.l && ($0.d ?? []).count == ($1.d ?? []).count
        }
    }

    /// Las series que quedarían: las de hoy con otro peso, otras reps o más o menos series. De la propuesta solo se toman
    /// esos tres números; el tipo, el lado, las reservas y el calentamiento siguen como los puso la persona.
    static func sets(from planned: [SetSpec], to after: [CopyShape.Serie], exercise: Exercise) -> [SetSpec]? {
        let working = planned.filter(\.kind.isWorking)
        let wanted = after.filter { $0.t != SetKind.warmup.rawValue }
        guard !working.isEmpty, (1...12).contains(wanted.count) else { return nil }
        let equipment = exercise.loadKind.equipment, unit = WeightDisplay.unit
        var made: [SetSpec] = []
        for (index, serie) in wanted.enumerated() {
            var spec = index < working.count ? working[index] : working[working.count - 1]
            if abs(serie.k - spec.weight) >= 0.0015 {
                guard serie.k.isFinite, serie.k <= 500, serie.k >= (exercise.isBodyweight ? -200 : 0), spec.dropWeights.isEmpty else { return nil }
                // A lo que se puede cargar en su gimnasio: la tarjeta enseña lo que de verdad le va a tocar.
                let weight = unit.clean(serie.k)
                spec.weight = weight > 0 ? equipment.rounded(weight) : weight
            }
            if !spec.kind.isTimed, serie.r != spec.reps {
                guard let reps = serie.r, (1...100).contains(reps) else { return nil }
                spec.reps = reps
            }
            made.append(spec)
        }
        var rest = made[...]
        var out: [SetSpec] = []
        for spec in planned {
            if spec.kind.isWorking { if let next = rest.popFirst() { out.append(next) } } else { out.append(spec) }
        }
        return out + rest
    }

    /// Mover un día con la misma herramienta de siempre (si el día está ocupado, se intercambian), sin guardarlo.
    private func dayEdits(_ routine: String, from: Int, to: Int, actor: AgentActor) -> [AgentEdit]? {
        let dry = DryBackend(SwiftDataToolBackend(context: context, app: nil, clock: FixedClock(now: now)))
        _ = try? CenitToolbox(backend: dry, actor: actor).moverPlan(.init(desde: from, hasta: to, rutina: routine))
        return dry.captured?.edits
    }

    // MARK: Aceptar

    /// Al aceptar otra propuesta de la misma rutina, la foto de antes de esta ya no es la de ahora. Si su ejercicio sigue
    /// igual, se vuelve a escribir sobre lo de ahora; si no, no se toca y al aplicar dirá que la rutina cambió.
    func rebase(_ id: UUID) {
        guard let record = log.record(id: id), record.status == .proposed, var change = record.change,
              case .update(let entity, "items", let old, let new)? = change.edits.first, change.edits.count == 1,
              let from = ToolCodec.value([ToolRoutineItem].self, from: old), let to = ToolCodec.value([ToolRoutineItem].self, from: new),
              let position = Self.position(from: from, to: to), let routine = routine(entity.id) else { return }
        let current = routine.toolItems
        guard current != from, current.count == from.count, current[position] == from[position] else { return }
        var next = current
        next[position].series = to[position].series
        change.edits = [Self.itemsEdit(entity.id, from: current, to: next)]
        record.changeData = try? JSONEncoder().encode(change)
        context.saveOrReport()
    }

    /// El único ejercicio al que le cambian las series.
    static func position(from: [ToolRoutineItem], to: [ToolRoutineItem]) -> Int? {
        guard from.count == to.count else { return nil }
        let changed = from.indices.filter { from[$0] != to[$0] }
        guard changed.count == 1, let position = changed.first, from[position].ejercicioId == to[position].ejercicioId else { return nil }
        return position
    }

    /// Qué ejercicio cambia y a qué series.
    struct SetsChange {
        var routine: Routine
        var position: Int
        var exercise: String
        var sets: [SetSpec]
    }

    func setsChange(_ change: AgentChange) -> SetsChange? {
        guard case .update(let entity, "items", let old, let new)? = change.edits.first,
              let from = ToolCodec.value([ToolRoutineItem].self, from: old), let to = ToolCodec.value([ToolRoutineItem].self, from: new),
              let position = Self.position(from: from, to: to), let routine = routine(entity.id) else { return nil }
        return SetsChange(routine: routine, position: position, exercise: to[position].ejercicioId, sets: to[position].series.map(\.spec))
    }

    /// Lo que hay que recordar para que la próxima sesión salga como se aceptó.
    func acceptedLoad(_ change: AgentChange) -> AcceptedLoad? {
        setsChange(change).map { AcceptedLoad(routineKey: $0.routine.key, exerciseKey: $0.exercise, sets: $0.sets, date: now) }
    }
}

/// Las herramientas sin escribir: se queda con el cambio en vez de guardarlo.
@MainActor
private final class DryBackend: CenitToolBackend {
    private let real: SwiftDataToolBackend
    private(set) var captured: AgentChange?
    init(_ real: SwiftDataToolBackend) { self.real = real }

    var now: Date { real.now }
    var calendar: Calendar { real.calendar }
    var unit: ToolUnit { real.unit }
    func exercises() -> [ToolExercise] { real.exercises() }
    func exerciseAliases() -> [String: [String]] { real.exerciseAliases() }
    func routines() -> [ToolRoutine] { real.routines() }
    func sessions() -> [SesionOut] { [] }
    func openSession() -> SesionAbiertaOut? { nil }
    func program() -> ProgramaOut? { real.program() }
    func week(containing date: Date) -> LeerSemanaOutput { real.week(containing: date) }
    func commit(_ change: AgentChange) throws(ToolError) { captured = change }
    func recordApplied(_ change: AgentChange) {}
    func changes() -> [AgentChange] { [] }
    func undo(_ id: UUID) throws(ToolError) { throw Self.never }
    func confirm(_ id: UUID) throws(ToolError) { throw Self.never }
    func reject(_ id: UUID) {}
    func startSession(routineID: String) throws(ToolError) -> SesionAbiertaOut { throw Self.never }
    private static var never: ToolError { ToolError("no_se_puede", mensaje: "Aquí no se cambia nada.", message: "Nothing changes here.") }
}
