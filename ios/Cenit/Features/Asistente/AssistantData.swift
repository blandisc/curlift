import Foundation
import SwiftData
import CenitCore
import CenitTools
import CenitConnect

/// Una fila de Tu asistente: qué cambió, quién y cuándo, y qué se puede hacer.
struct AssistantChangeRow: Identifiable, Hashable {
    enum Action: Hashable { case undo, redo, none }

    let id: UUID
    /// "Movió Pierna al viernes" (en una propuesta: "Crear la rutina "Brazos"").
    let title: String
    /// "4 ejercicios · 12 series · los viernes" (solo en propuestas que lo tienen).
    let detail: String?
    /// "Siri · ayer", "DeepSeek · 20 oct · deshecho".
    let byline: String
    let action: Action
    /// Cómo está hoy y cómo quedaría (lo que proponen Claude y ChatGPT).
    var compare: Compare?

    struct Compare: Hashable {
        let today: String
        let after: String
    }
}

/// Cómo se dice un cambio del registro para la persona. Lee las ediciones (no el texto del agente) y los
/// nombres de lo guardado.
@MainActor
struct AssistantChangeText {
    let context: ModelContext
    let now: Date
    var calendar: Calendar = .autoupdatingCurrent
    /// Lo que toca se calcula una vez por texto: con años de historial, una por propuesta se nota.
    fileprivate let memo = PlanMemo()
    var hasCalculatedPlan: Bool { memo.plan != nil }
    fileprivate var proposals: AssistantProposals { AssistantProposals(context: context, now: now) }

    @MainActor
    fileprivate final class PlanMemo {
        var plan: AssistantPlan?
        var rows: [String: [AssistantPlan.Row]] = [:]
    }

    /// El ejercicio que cambia una propuesta, como tocaría hoy.
    private func row(of change: AssistantProposals.SetsChange) -> AssistantPlan.Row? {
        let plan = memo.plan ?? AssistantPlan(context: context, now: now, leavesPhone: false)
        memo.plan = plan
        let rows = memo.rows[change.routine.key] ?? plan.rows(of: change.routine)
        memo.rows[change.routine.key] = rows
        return rows.indices.contains(change.position) ? rows[change.position] : nil
    }

    func row(_ change: AgentChange) -> AssistantChangeRow {
        let action: AssistantChangeRow.Action = switch change.status {
        case .applied: .undo
        // Un programa importado no se puede volver a crear desde el registro: sin botón, en vez de uno que siempre falla.
        case .undone: change.edits.contains { if case .create(let entity, _) = $0 { entity.kind == "program" } else { false } } ? .none : .redo
        case .proposed, .rejected: .none
        }
        var byline = [who(change.actor), when(change.date)]
        switch change.status {
        case .undone: byline.append(String(localized: "deshecho", comment: "Tu asistente: estado de un cambio"))
        case .rejected: byline.append(String(localized: "descartado", comment: "Tu asistente: estado de un cambio"))
        case .applied, .proposed: break
        }
        return AssistantChangeRow(id: change.id, title: title(change), detail: detail(change),
                                  byline: byline.joined(separator: " · "), action: action, compare: compare(change))
    }

    // MARK: Hoy y quedaría

    /// El mosaico anticipa la misma depuración que hace la lista al abrir, sin modificar el registro.
    func canReview(_ change: AgentChange) -> Bool {
        guard change.actor.isAgent, change.status == .proposed else { return false }
        guard AssistantProposals.isAssistant(change.actor) else { return true }
        guard !proposals.isOld(change.date) else { return false }
        if let sets = proposals.setsChange(change) {
            // Mismo orden que AssistantPlan.rows, sin consultar sesiones ni calcular cargas.
            let items = sets.routine.sortedItems.filter { $0.exercise != nil }
            return items.indices.contains(sets.position)
        }
        return change.edits.contains { edit in
            guard case .update(let entity, "weekdays", .array, .array) = edit else { return false }
            return entity.kind == "routine"
        }
    }

    /// «Hoy» se calcula en este momento, con la progresión: es lo que de verdad te tocaría sin el cambio.
    func compare(_ change: AgentChange) -> AssistantChangeRow.Compare? {
        guard change.status == .proposed, AssistantProposals.isAssistant(change.actor) else { return nil }
        if let sets = proposals.setsChange(change) {
            guard let row = row(of: sets) else { return nil }
            let bodyweight = row.exercise.isBodyweight
            return .init(today: Self.sets(row.sets, bodyweight: bodyweight), after: Self.sets(sets.sets, bodyweight: bodyweight))
        }
        let moves = change.edits.compactMap { edit -> (today: String, after: String)? in
            guard case .update(let entity, "weekdays", .array(let from), .array(let to)) = edit, entity.kind == "routine" else { return nil }
            let name = routineName(entity.id) ?? entity.id
            return (String(localized: "\(name): \(weekdays(from))", comment: "Claude y ChatGPT: rutina y sus días"),
                    String(localized: "\(name): \(weekdays(to))", comment: "Claude y ChatGPT: rutina y sus días"))
        }
        guard !moves.isEmpty else { return nil }
        return .init(today: moves.map(\.today).joined(separator: "\n"), after: moves.map(\.after).joined(separator: "\n"))
    }

    private func weekdays(_ values: [JSONValue]) -> String {
        let days = values.compactMap { value -> Int? in if case .number(let n) = value { Int(exactly: n) } else { nil } }.sorted()
        guard !days.isEmpty else { return String(localized: "sin días", comment: "Claude y ChatGPT: una rutina que se queda sin día") }
        return days.map { day in
            let name = RoutineDays.dayName(day, locale: AppLanguage.locale)
            return AppLanguage.isEnglish ? name : name.inSentence(locale: AppLanguage.locale)
        }
            .formatted(.list(type: .and).locale(AppLanguage.locale))
    }

    /// Las series de trabajo: «4 × 8 · 100 kg», y un renglón por cada tramo distinto.
    static func sets(_ specs: [SetSpec], bodyweight: Bool) -> String {
        var runs: [(count: Int, spec: SetSpec)] = []
        for spec in specs where spec.kind.isWorking {
            if let last = runs.last, abs(last.spec.weight - spec.weight) < 0.0006, last.spec.reps == spec.reps, last.spec.seconds == spec.seconds {
                runs[runs.count - 1].count += 1
            } else {
                runs.append((1, spec))
            }
        }
        return runs.map { run in
            let load = MassText.load(run.spec.weight, bodyweight: bodyweight)
            if run.spec.kind.isTimed {
                let seconds = run.spec.seconds ?? 0
                return load.map { String(localized: "\(run.count) × \(seconds) s · \($0)", comment: "Claude y ChatGPT: series por tiempo y su peso") }
                    ?? String(localized: "\(run.count) × \(seconds) s", comment: "Claude y ChatGPT: series por tiempo")
            }
            let reps = run.spec.reps ?? 0
            return load.map { String(localized: "\(run.count) × \(reps) · \($0)") } ?? String(localized: "\(run.count) × \(reps)")
        }.joined(separator: "\n")
    }

    /// «102.5 kg», o «4 × 10» si lo que cambia son las reps o las series.
    private func newSets(_ change: AssistantProposals.SetsChange) -> String {
        let working = change.sets.filter(\.kind.isWorking)
        let row = row(of: change)
        let today = row?.sets.filter(\.kind.isWorking) ?? []
        let bodyweight = row?.exercise.isBodyweight ?? false
        if working.map(\.reps) == today.map(\.reps), let weight = working.first?.weight, working.allSatisfy({ abs($0.weight - weight) < 0.0006 }) {
            return MassText.loadLabel(weight, bodyweight: bodyweight)
        }
        return Self.sets(change.sets, bodyweight: bodyweight).split(separator: "\n").first.map(String.init) ?? ""
    }

    /// «En Empuje B, desde el jueves».
    private func since(_ routine: Routine) -> String {
        let name = routine.localizedName, plan = WeekPlan.calendar
        let key = routine.key, start = plan.startOfDay(for: now)
        // También la que está abierta: lo aceptado a media sesión cuenta desde la siguiente.
        let trainedToday = ((try? context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate {
            $0.routineKey == key && $0.startedAt >= start
        }))) ?? 0) > 0
        let from = trainedToday ? plan.date(byAdding: .day, value: 1, to: start) ?? now : now
        guard let next = WeekPlan.nextDate(of: routine, from: from) else {
            return String(localized: "En \(name), desde la próxima vez", comment: "Claude y ChatGPT: desde cuándo cuenta el cambio")
        }
        if plan.isDate(next, inSameDayAs: now) { return String(localized: "En \(name), desde hoy", comment: "Claude y ChatGPT: desde cuándo cuenta el cambio") }
        let weekday = RoutineDays.dayName(WeekPlan.mondayBasedWeekday(next), locale: AppLanguage.locale)
        let day = AppLanguage.isEnglish ? weekday : weekday.inSentence(locale: AppLanguage.locale)
        return String(localized: "En \(name), desde el \(day)", comment: "Claude y ChatGPT: desde cuándo cuenta el cambio")
    }

    // MARK: Quién y cuándo

    func who(_ actor: AgentActor) -> String {
        switch actor {
        case .user: String(localized: "Tú", comment: "Tu asistente: quién hizo el cambio")
        case .localModel(let name):
            name == "Siri" ? "Siri" : String(localized: "El modelo del iPhone", comment: "Tu asistente: quién hizo el cambio")
        case .externalModel(let provider, _):
            String(provider.split(separator: "/").first ?? Substring(provider))
        }
    }

    /// "hace 5 min", "ayer", "lunes", "15 oct".
    func when(_ date: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        if calendar.isDate(date, inSameDayAs: now) {
            if seconds < 60 { return String(localized: "ahora", comment: "Tu asistente: hace un momento") }
            // Contra `now` (el reloj de la app), no contra la hora del sistema.
            let formatter = RelativeDateTimeFormatter()
            formatter.locale = AppLanguage.locale
            formatter.unitsStyle = .abbreviated
            formatter.dateTimeStyle = .numeric
            return formatter.localizedString(for: date, relativeTo: now)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return String(localized: "ayer", comment: "Tu asistente: cuándo")
        }
        if seconds < 6 * 86_400 {
            return date.formatted(Date.FormatStyle().weekday(.wide).locale(AppLanguage.locale))
        }
        return date.formatted(Date.FormatStyle().day().month(.abbreviated).locale(AppLanguage.locale))
            .replacingOccurrences(of: ".", with: "")
    }

    // MARK: Qué

    private func routineName(_ key: String) -> String? {
        (try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)?.localizedName
    }

    private func exerciseName(_ key: String) -> String {
        let found = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
        return found.map { $0.localizedName.inSentence(locale: AppLanguage.locale) } ?? key
    }

    /// "los viernes", "los lunes y jueves" ("Fridays", "Mondays and Thursdays").
    private func days(_ weekdays: [Int]) -> String {
        let symbols = calendarWithLocale.standaloneWeekdaySymbols
        let names = weekdays.sorted().compactMap { day -> String? in
            // 1 = lunes … 7 = domingo; el calendario gregoriano empieza en domingo.
            guard symbols.indices.contains(day % 7) else { return nil }
            let name = symbols[day % 7]
            if AppLanguage.isEnglish { return name + "s" }
            let lower = name.inSentence(locale: AppLanguage.locale)
            return lower.hasSuffix("s") ? lower : lower + "s"
        }
        let list = names.formatted(.list(type: .and).locale(AppLanguage.locale))
        return AppLanguage.isEnglish ? list : "los " + list
    }

    private var calendarWithLocale: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = AppLanguage.locale
        return calendar
    }

    func title(_ change: AgentChange) -> String {
        let proposed = change.status == .proposed
        if AssistantProposals.isAssistant(change.actor), let sets = proposals.setsChange(change) {
            let exercise = sets.routine.sortedItems.compactMap(\.exercise).first { $0.key == sets.exercise }
            let name = exercise?.localizedName ?? sets.exercise
            guard proposed else {
                let summary = Self.sets(sets.sets, bodyweight: exercise?.isBodyweight ?? false).split(separator: "\n").first.map(String.init) ?? ""
                return String(localized: "Cambió \(name.inSentence(locale: AppLanguage.locale)) a \(summary)", comment: "Tu asistente: cambio hecho; «4 × 8 · 102.5 kg»")
            }
            return String(localized: "\(name): \(newSets(sets))", comment: "Claude y ChatGPT: ejercicio y lo que proponen")
        }
        switch change.tool {
        case CenitToolName.crearRutina.rawValue:
            let name = createdRoutine(change)?.nombre ?? change.note ?? ""
            return proposed ? String(localized: "Crear la rutina «\(name)»", comment: "Tu asistente: propuesta")
                : String(localized: "Creó la rutina \(name)", comment: "Tu asistente: cambio hecho")
        case CenitToolName.moverPlan.rawValue:
            for edit in change.edits {
                if case .update(let entity, "weekdays", _, .array(let to)) = edit, entity.kind == "routine" {
                    let name = routineName(entity.id) ?? entity.id
                    let weekdays = to.compactMap { value -> Int? in if case .number(let n) = value { Int(n) } else { nil } }
                    if weekdays.count == 1, let day = weekdays.first {
                        let dayName = RoutineDays.dayName(day, locale: AppLanguage.locale).dateInSentence
                        return proposed ? String(localized: "Mover \(name) al \(dayName)", comment: "Tu asistente: propuesta")
                            : String(localized: "Movió \(name) al \(dayName)", comment: "Tu asistente: cambio hecho")
                    }
                    let target = days(weekdays)
                    return proposed ? String(localized: "Mover \(name) a \(target)", comment: "Tu asistente: propuesta")
                        : String(localized: "Movió \(name) a \(target)", comment: "Tu asistente: cambio hecho")
                }
            }
        case CenitToolName.registrarSesion.rawValue:
            if case .create(_, let snapshot)? = change.edits.first, let logged = ToolCodec.value(ToolLoggedSession.self, from: snapshot) {
                let minutes = Int((logged.fin.timeIntervalSince(logged.inicio) / 60).rounded())
                return String(localized: "Registró \(logged.rutina) · \(minutes) min", comment: "Tu asistente: cambio hecho")
            }
        case CenitToolName.modificarRutina.rawValue:
            if let text = modifiedText(change) { return text }
        case CenitToolName.empezarSesion.rawValue:
            if case .create(_, let snapshot)? = change.edits.first, case .object(let object) = snapshot,
               case .string(let name)? = object["rutina"] {
                return String(localized: "Empezó \(name)", comment: "Tu asistente: cambio hecho")
            }
        case "plan.import":
            return String(localized: "Importó \(change.note ?? "un plan")", comment: "Tu asistente: cambio hecho")
        default:
            break
        }
        return change.note ?? change.tool
    }

    private func createdRoutine(_ change: AgentChange) -> ToolRoutine? {
        for edit in change.edits {
            if case .create(let entity, let snapshot) = edit, entity.kind == "routine" { return ToolCodec.value(ToolRoutine.self, from: snapshot) }
        }
        return nil
    }

    /// "Cambió press banca a 4 × 5" (cuando cambian las series de un ejercicio) o "Cambió Empuje B".
    private func modifiedText(_ change: AgentChange) -> String? {
        let proposed = change.status == .proposed
        for edit in change.edits {
            guard case .update(let entity, "items", let fromValue, let toValue) = edit, entity.kind == "routine",
                  let from = ToolCodec.value([ToolRoutineItem].self, from: fromValue),
                  let to = ToolCodec.value([ToolRoutineItem].self, from: toValue) else { continue }
            let changed = to.filter { item in from.first { $0.ejercicioId == item.ejercicioId }?.series != item.series }
            if changed.count == 1, let item = changed.first {
                let work = item.series.filter { $0.tipo != SetKind.warmup.rawValue }
                let name = exerciseName(item.ejercicioId)
                if let reps = work.first?.reps, work.allSatisfy({ $0.reps == reps }) {
                    return proposed ? String(localized: "Cambiar \(name) a \(work.count) × \(reps)", comment: "Tu asistente: propuesta")
                        : String(localized: "Cambió \(name) a \(work.count) × \(reps)", comment: "Tu asistente: cambio hecho")
                }
            }
        }
        guard let key = change.edits.first?.entity.id, let name = routineName(key) else { return nil }
        return proposed ? String(localized: "Cambiar \(name)", comment: "Tu asistente: propuesta")
            : String(localized: "Cambió \(name)", comment: "Tu asistente: cambio hecho")
    }

    /// "4 ejercicios · 12 series · los viernes".
    func detail(_ change: AgentChange) -> String? {
        guard change.status == .proposed else { return nil }
        if AssistantProposals.isAssistant(change.actor) {
            if let sets = proposals.setsChange(change) { return since(sets.routine) }
            // El movimiento completo va en «Hoy» y «Quedaría».
            return String(localized: "Cada semana", comment: "Claude y ChatGPT: mover el día de una rutina")
        }
        if let routine = createdRoutine(change) {
            let sets = routine.ejercicios.reduce(0) { $0 + $1.series.filter { $0.tipo != SetKind.warmup.rawValue }.count }
            var parts = [String(localized: "\(routine.ejercicios.count) ejercicios", comment: "Tu asistente: detalle"),
                         String(localized: "\(sets) series", comment: "Tu asistente: detalle")]
            if !routine.dias.isEmpty { parts.append(days(routine.dias)) }
            return parts.joined(separator: " · ")
        }
        if change.tool == CenitToolName.moverPlan.rawValue {
            let moves = change.edits.compactMap { edit -> String? in
                guard case .update(let entity, "weekdays", .array(let from), .array(let to)) = edit,
                      entity.kind == "routine" else { return nil }
                let before = from.compactMap { value -> Int? in if case .number(let n) = value { Int(exactly: n) } else { nil } }
                let after = to.compactMap { value -> Int? in if case .number(let n) = value { Int(exactly: n) } else { nil } }
                let first = before.isEmpty ? "—" : days(before)
                let last = after.isEmpty ? "—" : days(after)
                return [routineName(entity.id) ?? entity.id, first + " → " + last].joined(separator: " · ")
            }
            if !moves.isEmpty { return moves.joined(separator: "\n") }
        }
        let count = change.edits.count
        return String(localized: "\(count) cambios", comment: "Tu asistente: detalle")
    }
}

/// Tu asistente: lo que Siri o un modelo cambió, lo que espera tu sí y los modelos.
@MainActor
@Observable
final class AssistantModel {
    let context: ModelContext
    var now: Date
    private(set) var pending: [AssistantChangeRow] = []
    private(set) var recent: [AssistantChangeRow] = []
    /// Lo que no se pudo hacer (conflicto), para el aviso.
    var problem: String?
    /// "El del iPhone".
    var usesOnDeviceModel: Bool {
        didSet {
            ConnectorServices.usesOnDeviceModel = usesOnDeviceModel
            ChatStore.reset()
            InsightServices.reconfigure()
        }
    }
    let connector: ConnectorSettings
    @ObservationIgnored private let link: AssistantLink
    @ObservationIgnored private let defaults: UserDefaults

    /// Cuántos cambios recientes se muestran.
    static let recentLimit = 12

    init(context: ModelContext, now: Date, connector: ConnectorSettings = ConnectorServices.settings,
         link: AssistantLink = AssistantServices.link, defaults: UserDefaults = .standard) {
        self.context = context
        self.now = now
        self.connector = connector
        self.link = link
        self.defaults = defaults
        self.usesOnDeviceModel = ConnectorServices.usesOnDeviceModel
        reload()
    }

    private var log: PersistentAgentChangeLog { PersistentAgentChangeLog(context: context) }
    private var proposals: AssistantProposals { AssistantProposals(context: context, now: now, defaults: defaults) }

    func reload() {
        let text = AssistantChangeText(context: context, now: now)
        // Lo de Claude y ChatGPT caduca a los 7 días también sin internet, y si su rutina ya no está, sobra. Lo que ya te toca
        // igual se enseña y lo contesta la persona: contestarlo solo dejaría adivinar, probando pesos, el que tu esfuerzo te puso.
        for change in log.pending() where AssistantProposals.isAssistant(change.actor) {
            guard !text.canReview(change) else { continue }
            proposals.drop(change.id)
            link.resolved(change.id, .discarded)
        }
        let all = log.agentChanges()
        pending = all.filter { $0.status == .proposed }.map(text.row)
        recent = Array(all.filter { $0.status != .proposed }.prefix(Self.recentLimit)).map(text.row)
    }

    /// "Aplicar": la persona confirma la propuesta.
    func apply(_ id: UUID) {
        guard let change = log.record(id: id)?.change, change.status == .proposed else { reload(); return }
        guard AssistantProposals.isAssistant(change.actor) else {
            return run(verb: .apply) { () throws(AgentUndoError) in try log.confirm(id, now: now) }
        }
        // Caducó con la pantalla abierta: se quita y se dice.
        if proposals.isOld(change.date) {
            reload()
            problem = Self.message(.notFound, verb: .apply)
            return
        }
        proposals.rebase(id)
        let accepted = proposals.acceptedLoad(change)
        // Antes de guardar el cambio: al guardarse, las pantallas vuelven a calcular lo que toca y ya deben verlo.
        if let accepted { AcceptedLoad.add(accepted, defaults: defaults) }
        run(verb: .apply) { () throws(AgentUndoError) in try log.confirm(id, now: now) }
        if problem == nil { link.resolved(id, .applied) } else if let accepted { AcceptedLoad.remove(accepted, defaults: defaults) }
    }

    /// "Descartar": no se toca nada.
    func discard(_ id: UUID) {
        guard log.record(id: id)?.status == .proposed else { reload(); return }
        let isAssistant = log.record(id: id)?.change.map { AssistantProposals.isAssistant($0.actor) } == true
        log.reject(id, now: now)
        if isAssistant { link.resolved(id, .discarded) }
        reload()
    }

    func undo(_ id: UUID) { run(verb: .undo) { () throws(AgentUndoError) in try log.undo(id, now: now) } }
    func redo(_ id: UUID) { run(verb: .redo) { () throws(AgentUndoError) in try log.redo(id, now: now) } }

    enum Verb { case apply, undo, redo }

    private func run(verb: Verb, _ operation: () throws(AgentUndoError) -> Void) {
        do {
            try operation()
            problem = nil
        } catch {
            problem = Self.message(error, verb: verb)
        }
        reload()
    }

    /// Por qué no se pudo, para la persona.
    static func message(_ error: AgentUndoError, verb: Verb) -> String {
        switch error {
        case .conflict:
            switch verb {
            case .undo: String(localized: "No se deshizo: cambiaste esa rutina después. La dejamos como la tienes.")
            case .redo: String(localized: "No se rehízo: la rutina ya no está como antes del cambio. La dejamos como la tienes.")
            case .apply: String(localized: "No se aplicó: la rutina cambió desde que se propuso. Pídeselo otra vez a tu asistente.")
            }
        case .notFound, .notApplied:
            String(localized: "Ese cambio ya no está disponible.")
        case .unsupported:
            String(localized: "Este cambio no se puede deshacer desde aquí.")
        }
    }

    /// "1 por revisar" para la fila de Tú (nil si no hay).
    static func pendingValue(_ count: Int) -> String? {
        count == 0 ? nil : String(localized: "\(count) por revisar", comment: "Tú: fila Tu asistente")
    }

    /// Lo que dice la fila "Un modelo externo".
    var externalValue: String {
        switch connector.status {
        case .off: String(localized: "Sin conectar", comment: "Tu asistente: modelo externo")
        case .needsKey: String(localized: "Sin clave", comment: "Tu asistente: modelo externo")
        case .needsConsent, .ready: connector.providerName ?? ""
        }
    }
}
