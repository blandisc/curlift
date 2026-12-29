import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitTools

// Las ediciones que producen las herramientas de agentes (`CenitTools`), aplicadas a SwiftData por `AgentEditApplier`.
// Cada una tiene su inverso en el mismo formato, así confirmar, aplicar y deshacer son el mismo código:
//
// | Entidad | Edición | Valor |
// | --- | --- | --- |
// | `routine` | create / delete | `ToolRoutine` (la rutina completa) |
// | `routine` | update `nameEN`, `trainingType` | texto |
// | `routine` | update `items` | `[ToolRoutineItem]` (todos los ejercicios con sus series) |
// | `programDay` (`<runID>/<dayID>`) | update `preferredWeekday` | número o null |
// | `workout` (`sesion-<segundos>`) | create / delete | `ToolLoggedSession`, o `{"estado": "abierta"}` si se empezó |
//
// `name`, `estimatedMinutes` y `weekdays` de una rutina siguen en `AgentEditApplier` (también los usa Importar).

extension AgentEditApplier {
    private static let routineFields: Set<String> = ["nameEN", "trainingType", "items"]

    private func routine(key: String) -> Routine? {
        try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
    }

    /// Revisa una edición de herramienta. `false`: no es de las herramientas (la revisa el resto del applier).
    func checkToolEdit(_ edit: AgentEdit) throws(AgentUndoError) -> Bool {
        switch edit {
        case .create(let entity, let snapshot) where entity.kind == "routine":
            guard ToolCodec.value(ToolRoutine.self, from: snapshot) != nil else { return false }
            if routine(key: entity.id) != nil { throw .conflict(edit) }
            return true
        case .update(let entity, let field, let from, _) where entity.kind == "routine" && Self.routineFields.contains(field):
            guard let routine = routine(key: entity.id) else { throw .conflict(edit) }
            guard toolValue(of: field, in: routine) == from || (field == "items" && matchesOldSnapshot(from, routine)) else { throw .conflict(edit) }
            return true
        case .update(let entity, let field, let from, _) where entity.kind == "programDay":
            guard field == "preferredWeekday" else { throw .unsupported(edit) }
            guard let day = programDay(entity.id) else { throw .conflict(edit) }
            guard (day.preferredWeekday.map { JSONValue.number(Double($0)) } ?? .null) == from else { throw .conflict(edit) }
            return true
        case .create(let entity, let snapshot) where entity.kind == "workout":
            guard ToolCodec.value(ToolLoggedSession.self, from: snapshot) != nil else { throw .unsupported(edit) }
            if workout(entity.id) != nil { throw .conflict(edit) }
            return true
        case .delete(let entity, let snapshot) where entity.kind == "workout":
            // Una sesión empezada por un agente solo se descarta si sigue abierta y sin series hechas.
            if case .object(let fields) = snapshot, fields["estado"] == .string("abierta"), let found = workout(entity.id) {
                guard found.endedAt == nil, (found.sets ?? []).isEmpty else { throw .conflict(edit) }
            }
            return true
        default:
            return false
        }
    }

    /// Aplica una edición de herramienta. `false`: no es de las herramientas.
    func applyToolEdit(_ edit: AgentEdit) throws(AgentUndoError) -> Bool {
        switch edit {
        case .create(let entity, let snapshot) where entity.kind == "routine":
            guard let value = ToolCodec.value(ToolRoutine.self, from: snapshot) else { return false }
            let routine = Routine(key: entity.id, name: value.nombre, nameEN: value.nombreEn,
                                  type: TrainingType(rawValue: value.tipo) ?? .full, estimatedMinutes: value.minutos)
            routine.createdAt = now
            routine.weekdays = Set(value.dias)
            context.insert(routine)
            setItems(value.ejercicios, of: routine)
        case .update(let entity, let field, _, let to) where entity.kind == "routine" && Self.routineFields.contains(field):
            guard let routine = routine(key: entity.id) else { throw .conflict(edit) }
            switch (field, to) {
            case ("nameEN", .string(let name)): routine.nameEN = name
            case ("trainingType", .string(let raw)): routine.toneRaw = (TrainingType(rawValue: raw) ?? routine.trainingType).rawValue
            case ("items", let value):
                guard let items = ToolCodec.value([ToolRoutineItem].self, from: value) else { throw .unsupported(edit) }
                setItems(items, of: routine)
            default: throw .unsupported(edit)
            }
        case .update(let entity, _, _, let to) where entity.kind == "programDay":
            guard let day = programDay(entity.id) else { throw .conflict(edit) }
            if case .number(let weekday) = to { day.preferredWeekday = Int(weekday) } else { day.preferredWeekday = nil }
        case .create(let entity, let snapshot) where entity.kind == "workout":
            guard let value = ToolCodec.value(ToolLoggedSession.self, from: snapshot) else { throw .unsupported(edit) }
            insertWorkout(value, id: entity.id)
        case .delete(let entity, _) where entity.kind == "workout":
            guard let found = workout(entity.id) else { return true }
            if found.endedAt == nil, let app = AgentSessionHost.app, let session = app.session,
               SesionOut.id(startedAt: session.session.startedAt) == entity.id {
                session.discard()
                app.close()
            } else {
                context.delete(found)
            }
        default:
            return false
        }
        context.saveOrReport()
        return true
    }

    // MARK: Valores

    /// El valor de un campo de rutina como lo guardan las herramientas (para comparar con el `from`).
    func toolValue(of field: String, in routine: Routine) -> JSONValue? {
        switch field {
        case "nameEN": .string(routine.nameEN.isEmpty ? routine.name : routine.nameEN)
        case "trainingType": .string(routine.toneRaw)
        case "items": ToolCodec.jsonValue(routine.toolItems)
        default: nil
        }
    }

    /// Una foto de antes del 23 dic 2026 no trae la regla ni el Training Max: se compara sin ellos.
    private func matchesOldSnapshot(_ from: JSONValue, _ routine: Routine) -> Bool {
        guard let old = ToolCodec.value([ToolRoutineItem].self, from: from), old.allSatisfy({ $0.regla == nil && $0.trainingMax == nil }) else { return false }
        return old == routine.toolItems.map { item in
            var item = item
            item.regla = nil
            item.trainingMax = nil
            return item
        }
    }

    /// Cambia los ejercicios de una rutina por estos. La regla de progresión y el Training Max no se pierden: vienen en la foto
    /// o, si no, se toman del mismo ejercicio.
    private func setItems(_ items: [ToolRoutineItem], of routine: Routine) {
        var rules: [String: Data] = [:]
        var maxes: [String: Double] = [:]
        for item in routine.items ?? [] {
            if let key = item.exercise?.key, let data = item.progressionData { rules[key] = data }
            if let key = item.exercise?.key, let max = item.trainingMax { maxes[key] = max }
            context.delete(item)
        }
        var made: [RoutineExercise] = []
        for (order, value) in items.enumerated() {
            let key = value.ejercicioId
            guard let exercise = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first else { continue }
            let range = value.repsMin.flatMap { min in value.repsMax.map { max in min...max } }
            let entry = RoutineExercise(order: order, exercise: exercise, supersetGroup: value.superserie, note: value.nota,
                                        noteEN: value.notaEn, repRange: range)
            entry.progressionData = value.regla.map { Data($0.utf8) } ?? rules[key]
            entry.trainingMax = value.trainingMax ?? maxes[key]
            context.insert(entry)
            entry.sets = value.series.enumerated().map { index, set in
                let made = RoutineSet(order: index, spec: set.spec)
                context.insert(made)
                return made
            }
            made.append(entry)
        }
        routine.items = made
    }

    private func insertWorkout(_ value: ToolLoggedSession, id: String) {
        let workout = Workout(startedAt: value.inicio, routineName: value.rutina, routineKey: value.rutinaId ?? "",
                              type: TrainingType(rawValue: value.tipo) ?? .full)
        workout.endedAt = value.fin
        workout.effortRaw = value.esfuerzo
        workout.notes = value.nota
        context.insert(workout)
        var sets: [WorkoutSet] = []
        var order = 0
        let spacing = max(30, value.fin.timeIntervalSince(value.inicio) / Double(max(1, value.ejercicios.flatMap(\.series).count)))
        for (slot, exercise) in value.ejercicios.enumerated() {
            let key = exercise.ejercicioId
            let found = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
            for (index, set) in exercise.series.enumerated() {
                let spec = set.spec
                let log = SetLog(ref: SetRef(slot: "\(key)#\(slot)", index: index), exerciseID: key, kind: spec.kind, side: spec.side,
                                 performance: SetPerformance(weight: spec.weight, reps: spec.reps ?? 0), seconds: spec.seconds,
                                 rpe: spec.targetRPE, source: .agent,
                                 dropSegments: spec.dropWeights.map { SetPerformance(weight: $0, reps: spec.reps ?? 0) },
                                 completedAt: value.inicio.addingTimeInterval(Double(order + 1) * spacing))
                let saved = WorkoutSet(order: order, exercise: found, log: log, target: spec)
                context.insert(saved)
                sets.append(saved)
                order += 1
            }
        }
        workout.sets = sets
    }

    // MARK: Búsquedas

    /// La sesión con este id estable (`sesion-<segundos>`).
    func workout(_ id: String) -> Workout? {
        guard let start = SesionOut.start(of: id) else { return nil }
        let end = start.addingTimeInterval(1)
        return try? context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt >= start && $0.startedAt < end })).first
    }

    private func programDay(_ id: String) -> EnrolledProgramDay? {
        let parts = id.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        let runID = parts[0]
        let program = try? context.fetch(FetchDescriptor<EnrolledProgram>(predicate: #Predicate { $0.runID == runID })).first
        return program?.sortedDays.first { $0.dayID == parts[1] }
    }
}

extension Routine {
    /// La rutina como la ven las herramientas (`ToolRoutine`).
    var toolSnapshot: ToolRoutine {
        ToolRoutine(id: key, nombre: name, nombreEn: nameEN.isEmpty ? name : nameEN, tipo: toneRaw, minutos: estimatedMinutes,
                    dias: weekdays.sorted(), ejercicios: toolItems)
    }

    /// La regla con las llaves siempre en el mismo orden: guardar la rutina sin cambios no puede verse como un cambio.
    private static func ruleText(_ item: RoutineExercise) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = item.progression.flatMap { try? encoder.encode($0) } ?? item.progressionData
        return data.map { String(decoding: $0, as: UTF8.self) }
    }

    var toolItems: [ToolRoutineItem] {
        sortedItems.compactMap { item in
            guard let key = item.exercise?.key else { return nil }
            return ToolRoutineItem(ejercicioId: key, superserie: item.supersetGroup, nota: item.pinnedNote.flatMap { $0.isEmpty ? nil : $0 },
                                   notaEn: item.pinnedNoteEN.flatMap { $0.isEmpty ? nil : $0 }, repsMin: item.repRange?.lowerBound,
                                   repsMax: item.repRange?.upperBound, series: item.specs.map(ToolSet.init(spec:)),
                                   regla: Self.ruleText(item), trainingMax: item.trainingMax)
        }
    }
}

/// La app abierta, para lo que las herramientas hacen con la sesión en pantalla (empezarla, descartarla al deshacer).
/// La registra `CenitApp` al arrancar; las pruebas, con su propio `AppModel`.
@MainActor
enum AgentSessionHost {
    static weak var app: AppModel?
}
