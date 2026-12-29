import Foundation
import CenitCore
import CenitImport

/// Las herramientas de Cénit sobre un backend. Una instancia por quien las usa: el actor (la persona, el modelo
/// local o uno externo) queda en cada cambio del registro.
///
/// - Lectura: devuelven datos (kilos y la unidad elegida, fechas ISO 8601), sin texto para la UI.
/// - Escritura: validan la entrada, calculan el `AgentChange` con sus ediciones (y su inverso) y lo pasan al backend. Lo
///   grande (borrar, crear una rutina o un programa, más de 3 ediciones; `AgentChange.classify`) hecho por un agente queda
///   `proposed` y no se aplica hasta que la persona lo confirme (`confirmar`). Todo lo aplicado se deshace con `deshacer`.
@MainActor
public final class CenitToolbox {
    public let backend: any CenitToolBackend
    public let actor: AgentActor

    public init(backend: any CenitToolBackend, actor: AgentActor) {
        self.backend = backend
        self.actor = actor
    }

    var calendar: Calendar { backend.calendar }

    // MARK: - Llamar por nombre (modelos)

    /// Llama una herramienta con sus argumentos en JSON y responde JSON: `{"ok": true, "resultado": …}` o
    /// `{"ok": false, "error": {"codigo": …, "mensaje": …, "message": …}}`. Nunca lanza: un modelo siempre recibe respuesta.
    public func call(_ name: String, arguments: String) -> String {
        String(data: call(name, arguments: Data(arguments.utf8)), encoding: .utf8) ?? "{}"
    }

    public func call(_ name: String, arguments: Data) -> Data {
        do {
            guard let tool = CenitToolName(rawValue: name) else {
                throw ToolError("herramienta_desconocida", mensaje: "No existe la herramienta \(name).",
                                message: "There is no tool named \(name).", opciones: CenitToolName.allCases.map(\.rawValue))
            }
            let body = arguments.isEmpty || String(data: arguments, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) == ""
                ? Data("{}".utf8) : arguments
            return ToolCodec.encode(ToolResponse<AnyEncodable>(ok: true, resultado: try run(tool, body), error: nil))
        } catch {
            return ToolCodec.encode(ToolResponse<AnyEncodable>(ok: false, resultado: nil, error: error))
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws(ToolError) -> T {
        do {
            return try ToolCodec.decoder().decode(type, from: data)
        } catch let DecodingError.keyNotFound(key, _) {
            throw ToolError("json_invalido", mensaje: "Falta el campo \(key.stringValue.snakeCased).",
                            message: "Missing field \(key.stringValue.snakeCased).", campo: key.stringValue.snakeCased)
        } catch let DecodingError.typeMismatch(_, context) {
            let field = context.codingPath.last?.stringValue.snakeCased
            throw ToolError("json_invalido", mensaje: "Un campo tiene el tipo equivocado\(field.map { ": \($0)" } ?? "").",
                            message: "A field has the wrong type\(field.map { ": \($0)" } ?? "").", campo: field)
        } catch {
            throw ToolError("json_invalido", mensaje: "Los argumentos no son un JSON válido para esta herramienta.",
                            message: "The arguments are not valid JSON for this tool.")
        }
    }

    private func run(_ tool: CenitToolName, _ data: Data) throws(ToolError) -> AnyEncodable {
        switch tool {
        case .leerHistorial: AnyEncodable(try leerHistorial(decode(LeerHistorialInput.self, data)))
        case .leerRecords: AnyEncodable(try leerRecords(decode(LeerRecordsInput.self, data)))
        case .leerRutinas: AnyEncodable(try leerRutinas(decode(LeerRutinasInput.self, data)))
        case .leerPrograma: AnyEncodable(leerPrograma())
        case .leerSemana: AnyEncodable(try leerSemana(decode(LeerSemanaInput.self, data)))
        case .leerCambios: AnyEncodable(try leerCambios(decode(LeerCambiosInput.self, data)))
        case .crearRutina: AnyEncodable(try crearRutina(decode(CrearRutinaInput.self, data)))
        case .modificarRutina: AnyEncodable(try modificarRutina(decode(ModificarRutinaInput.self, data)))
        case .moverPlan: AnyEncodable(try moverPlan(decode(MoverPlanInput.self, data)))
        case .registrarSesion: AnyEncodable(try registrarSesion(decode(RegistrarSesionInput.self, data)))
        case .empezarSesion: AnyEncodable(try empezarSesion(decode(EmpezarSesionInput.self, data)))
        case .deshacerCambio: AnyEncodable(try deshacerCambio(decode(DeshacerCambioInput.self, data)))
        }
    }

    // MARK: - Lectura

    public func leerHistorial(_ input: LeerHistorialInput) throws(ToolError) -> LeerHistorialOutput {
        var sessions = backend.sessions()
        if let text = input.desde {
            guard let date = ToolCodec.parseDate(text, calendar: calendar) else {
                throw .invalid("desde", "La fecha no se entiende; usa AAAA-MM-DD.", "Unreadable date; use YYYY-MM-DD.")
            }
            let start = calendar.startOfDay(for: date)
            sessions = sessions.filter { $0.inicio >= start }
        }
        if let text = input.hasta {
            guard let date = ToolCodec.parseDate(text, calendar: calendar),
                  let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) else {
                throw .invalid("hasta", "La fecha no se entiende; usa AAAA-MM-DD.", "Unreadable date; use YYYY-MM-DD.")
            }
            sessions = sessions.filter { $0.inicio < end }
        }
        if let text = input.rutina {
            let ids = Set(try routinesMatching(text, field: "rutina").map(\.id))
            sessions = sessions.filter { $0.rutinaId.map(ids.contains) ?? false }
        }
        if let text = input.ejercicio {
            let key = try resolveExercise(text, field: "ejercicio", includeHidden: true).id
            sessions = sessions.filter { $0.ejercicios.contains { $0.ejercicioId == key } }
        }
        let limit = input.limite ?? 20
        guard (1...200).contains(limit) else { throw .invalid("limite", "El límite va de 1 a 200.", "The limit goes from 1 to 200.") }
        let newest = Array(sessions.reversed())
        return LeerHistorialOutput(unidad: backend.unit.rawValue, total: newest.count, sesiones: Array(newest.prefix(limit)))
    }

    public func leerRecords(_ input: LeerRecordsInput) throws(ToolError) -> LeerRecordsOutput {
        let library = Dictionary(backend.exercises().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var logs: [String: [ExerciseSessionLog]] = [:]
        for session in backend.sessions() {
            for exercise in session.ejercicios {
                let counted = exercise.series.filter { (SetKind(rawValue: $0.tipo) ?? .normal).countsForRecords }
                let efforts = counted.map { EffortSet(weight: $0.pesoKg, reps: $0.reps, rpe: $0.rpe) }
                guard !efforts.isEmpty else { continue }
                logs[exercise.ejercicioId, default: []].append(ExerciseSessionLog(
                    date: session.inicio, sets: efforts,
                    loaded: counted.reduce(0) { $0 + ($1.volumenKg ?? max(0, $1.pesoKg) * Double($1.reps)) }))
            }
        }
        var keys = logs.keys.sorted()
        if let text = input.ejercicio { keys = [try resolveExercise(text, field: "ejercicio", includeHidden: true).id] }
        let records = keys.compactMap { key -> RecordOut? in
            guard let exercise = library[key] else { return nil }
            let marks = ExerciseProgress.marks(logs[key] ?? [])
            return RecordOut(ejercicioId: key, nombre: exercise.nombre, nombreEn: exercise.nombreEn, sesiones: marks.sessions,
                             ultimaVez: marks.lastDate,
                             pesoMaximo: marks.heaviest.map { .init(pesoKg: $0.value.weight, reps: $0.value.reps, fecha: $0.date) },
                             masReps: marks.mostReps.map { .init(pesoKg: $0.value.weight, reps: $0.value.reps, fecha: $0.date) },
                             mejorVolumen: marks.bestVolume.map { .init(volumenKg: $0.value, fecha: $0.date) },
                             unoRm: marks.oneRepMax.map { .init(minimoKg: $0.low, centralKg: $0.central, maximoKg: $0.high) })
        }.sorted { ($0.ultimaVez ?? .distantPast, $1.nombre) > ($1.ultimaVez ?? .distantPast, $0.nombre) }
        return LeerRecordsOutput(unidad: backend.unit.rawValue, records: records)
    }

    public func leerRutinas(_ input: LeerRutinasInput) throws(ToolError) -> LeerRutinasOutput {
        var routines = backend.routines()
        if let text = input.rutina { routines = try routinesMatching(text, field: "rutina") }
        if let text = input.tipo {
            let type = try trainingType(text, field: "tipo")
            routines = routines.filter { $0.tipo == type.rawValue }
        }
        return LeerRutinasOutput(unidad: backend.unit.rawValue, rutinas: routines.map(output))
    }

    public func leerPrograma() -> LeerProgramaOutput {
        let program = backend.program()
        return LeerProgramaOutput(activo: program.map { !$0.terminado } ?? false, programa: program)
    }

    public func leerSemana(_ input: LeerSemanaInput) throws(ToolError) -> LeerSemanaOutput {
        var date = backend.now
        if let text = input.fecha {
            guard let parsed = ToolCodec.parseDate(text, calendar: calendar) else {
                throw .invalid("fecha", "La fecha no se entiende; usa AAAA-MM-DD.", "Unreadable date; use YYYY-MM-DD.")
            }
            date = parsed
        }
        return backend.week(containing: date)
    }

    public func leerCambios(_ input: LeerCambiosInput) throws(ToolError) -> LeerCambiosOutput {
        var changes = backend.changes()
        if let text = input.estado {
            guard let status = AgentChangeStatus(rawValue: text) else {
                throw .invalid("estado", "El estado es proposed, applied, rejected o undone.",
                               "Status is proposed, applied, rejected or undone.")
            }
            changes = changes.filter { $0.status == status }
        }
        let limit = input.limite ?? 20
        guard (1...200).contains(limit) else { throw .invalid("limite", "El límite va de 1 a 200.", "The limit goes from 1 to 200.") }
        return LeerCambiosOutput(cambios: changes.prefix(limit).map(CambioOut.init))
    }

    // MARK: - Rutinas

    public func crearRutina(_ input: CrearRutinaInput) throws(ToolError) -> CambioRutinaOutput {
        let name = try routineName(input.nombre, field: "nombre")
        let type = try trainingType(input.tipo, field: "tipo")
        let days = try weekdays(input.dias ?? [], field: "dias")
        guard !input.ejercicios.isEmpty else {
            throw .invalid("ejercicios", "Una rutina necesita al menos un ejercicio.", "A routine needs at least one exercise.")
        }
        guard input.ejercicios.count <= 30 else {
            throw .invalid("ejercicios", "Como mucho 30 ejercicios.", "At most 30 exercises.")
        }
        var items: [ToolRoutineItem] = []
        for (index, exercise) in input.ejercicios.enumerated() {
            let field = "ejercicios[\(index)]"
            let resolved = try resolveExercise(exercise.ejercicio, field: "\(field).ejercicio")
            let sets = try plannedSets(exercise.series, field: "\(field).series")
            let range = try repRange(exercise.repsMin, exercise.repsMax, field: field)
            items.append(ToolRoutineItem(ejercicioId: resolved.id, superserie: exercise.superserie, nota: clean(exercise.nota),
                                         repsMin: range?.lowerBound, repsMax: range?.upperBound, series: sets))
        }
        if let minutes = input.minutos { try minutesRange(minutes, field: "minutos") }
        let routine = ToolRoutine(id: UUID().uuidString, nombre: name,
                                  nombreEn: input.nombreEn.flatMap(clean) ?? name, tipo: type.rawValue,
                                  minutos: input.minutos ?? Self.estimatedMinutes(items), dias: days.sorted(), ejercicios: items)
        var edits: [AgentEdit] = [.create(entity: EntityRef(kind: "routine", id: routine.id), snapshot: ToolCodec.jsonValue(routine))]
        edits += takeDays(days, for: routine.id)
        let change = AgentChange(date: backend.now, actor: actor, tool: CenitToolName.crearRutina.rawValue, note: clean(input.nota),
                                 edits: edits)
        try backend.commit(change)
        return CambioRutinaOutput(cambio: CambioOut(change), rutina: output(routine))
    }

    public func modificarRutina(_ input: ModificarRutinaInput) throws(ToolError) -> CambioRutinaOutput {
        let original = try routine(input.rutina, field: "rutina")
        var updated = original
        var logical: [AgentEdit] = []
        let entity = EntityRef(kind: "routine", id: original.id)

        if let text = input.nombre {
            updated.nombre = try routineName(text, field: "nombre")
            if input.nombreEn == nil, original.nombreEn == original.nombre { updated.nombreEn = updated.nombre }
        }
        if let text = input.nombreEn { updated.nombreEn = try routineName(text, field: "nombre_en") }
        if let text = input.tipo { updated.tipo = try trainingType(text, field: "tipo").rawValue }
        if let days = input.dias { updated.dias = try weekdays(days, field: "dias").sorted() }
        if let minutes = input.minutos {
            try minutesRange(minutes, field: "minutos")
            updated.minutos = minutes
        }

        for (index, change) in (input.cambios ?? []).enumerated() {
            let field = "cambios[\(index)]"
            let itemEntity = EntityRef(kind: "routineExercise", id: "\(original.id)/\(change.ejercicio)")
            switch change.accion {
            case "agregar":
                let resolved = try resolveExercise(change.ejercicio, field: "\(field).ejercicio")
                guard !updated.ejercicios.contains(where: { $0.ejercicioId == resolved.id }) else {
                    throw ToolError("entrada_invalida", mensaje: "\(resolved.nombre) ya está en la rutina; usa series o mover.",
                                    message: "\(resolved.nombreEn) is already in the routine; use series or mover.",
                                    campo: "\(field).ejercicio")
                }
                guard let series = change.series, !series.isEmpty else {
                    throw .invalid("\(field).series", "Para agregar un ejercicio hacen falta sus series.",
                                   "Adding an exercise needs its sets.")
                }
                let item = ToolRoutineItem(ejercicioId: resolved.id, superserie: change.superserie, nota: clean(change.nota),
                                           series: try plannedSets(series, field: "\(field).series"))
                let position = try insertPosition(change.posicion, count: updated.ejercicios.count, field: "\(field).posicion")
                updated.ejercicios.insert(item, at: position)
                logical.append(.create(entity: itemEntity, snapshot: ToolCodec.jsonValue(item)))
            case "quitar":
                let index = try itemIndex(change.ejercicio, in: updated, field: "\(field).ejercicio")
                let removed = updated.ejercicios.remove(at: index)
                logical.append(.delete(entity: itemEntity, snapshot: ToolCodec.jsonValue(removed)))
            case "series":
                let index = try itemIndex(change.ejercicio, in: updated, field: "\(field).ejercicio")
                guard let series = change.series, !series.isEmpty else {
                    throw .invalid("\(field).series", "Faltan las series nuevas.", "The new sets are missing.")
                }
                let before = updated.ejercicios[index].series
                updated.ejercicios[index].series = Self.keepingWeights(try plannedSets(series, field: "\(field).series"), asked: series, before: before)
                logical.append(.update(entity: itemEntity, field: "series", from: ToolCodec.jsonValue(before),
                                       to: ToolCodec.jsonValue(updated.ejercicios[index].series)))
            case "mover":
                let index = try itemIndex(change.ejercicio, in: updated, field: "\(field).ejercicio")
                guard let target = change.posicion, (1...updated.ejercicios.count).contains(target) else {
                    throw .invalid("\(field).posicion", "La posición va de 1 a \(updated.ejercicios.count).",
                                   "Position goes from 1 to \(updated.ejercicios.count).")
                }
                let item = updated.ejercicios.remove(at: index)
                updated.ejercicios.insert(item, at: target - 1)
                logical.append(.update(entity: itemEntity, field: "posicion", from: .number(Double(index + 1)), to: .number(Double(target))))
            case "reemplazar":
                let index = try itemIndex(change.ejercicio, in: updated, field: "\(field).ejercicio")
                guard let text = change.por else {
                    throw .invalid("\(field).por", "Falta el ejercicio nuevo (por).", "The new exercise (por) is missing.")
                }
                let new = try resolveExercise(text, field: "\(field).por")
                guard !updated.ejercicios.contains(where: { $0.ejercicioId == new.id }) else {
                    throw ToolError("entrada_invalida", mensaje: "\(new.nombre) ya está en la rutina.",
                                    message: "\(new.nombreEn) is already in the routine.", campo: "\(field).por")
                }
                let old = updated.ejercicios[index].ejercicioId
                updated.ejercicios[index].ejercicioId = new.id
                updated.ejercicios[index].nota = nil
                updated.ejercicios[index].notaEn = nil
                // La regla y el Training Max eran del otro ejercicio.
                updated.ejercicios[index].regla = nil
                updated.ejercicios[index].trainingMax = nil
                if let series = change.series, !series.isEmpty {
                    updated.ejercicios[index].series = try plannedSets(series, field: "\(field).series")
                }
                logical.append(.update(entity: itemEntity, field: "ejercicio", from: .string(old), to: .string(new.id)))
            case "nota":
                let index = try itemIndex(change.ejercicio, in: updated, field: "\(field).ejercicio")
                let before = updated.ejercicios[index].nota
                updated.ejercicios[index].nota = clean(change.nota)
                logical.append(.update(entity: itemEntity, field: "nota", from: before.map(JSONValue.string) ?? .null,
                                       to: updated.ejercicios[index].nota.map(JSONValue.string) ?? .null))
            default:
                throw .invalid("\(field).accion", "La acción es agregar, quitar, series, mover, reemplazar o nota.",
                               "The action is agregar, quitar, series, mover, reemplazar or nota.")
            }
        }
        guard !updated.ejercicios.isEmpty else {
            throw .invalid("cambios", "La rutina no puede quedarse sin ejercicios.", "The routine can't be left without exercises.")
        }
        // Si cambiaron las series y no se dijo cuántos minutos, se ajusta el estimado con lo que cambió (como en Editar rutina).
        if input.minutos == nil, updated.ejercicios != original.ejercicios {
            let raw = original.minutos + Self.estimate(updated.ejercicios) - Self.estimate(original.ejercicios)
            updated.minutos = max(5, Int((Double(raw) / 5).rounded()) * 5)
        }

        var edits: [AgentEdit] = []
        func field(_ name: String, _ from: JSONValue, _ to: JSONValue, logicalToo: Bool = true) {
            guard from != to else { return }
            let edit = AgentEdit.update(entity: entity, field: name, from: from, to: to)
            edits.append(edit)
            if logicalToo { logical.append(edit) }
        }
        field("name", .string(original.nombre), .string(updated.nombre))
        field("nameEN", .string(original.nombreEn), .string(updated.nombreEn))
        field("trainingType", .string(original.tipo), .string(updated.tipo))
        field("estimatedMinutes", .number(Double(original.minutos)), .number(Double(updated.minutos)),
              logicalToo: input.minutos != nil)
        field("weekdays", Self.days(original.dias), Self.days(updated.dias))
        if updated.ejercicios != original.ejercicios {
            edits.append(.update(entity: entity, field: "items", from: ToolCodec.jsonValue(original.ejercicios),
                                 to: ToolCodec.jsonValue(updated.ejercicios)))
        }
        if updated.dias != original.dias {
            let taken = takeDays(Set(updated.dias).subtracting(original.dias), for: original.id)
            edits += taken
            logical += taken
        }
        guard !edits.isEmpty else {
            throw ToolError("entrada_invalida", mensaje: "No hay nada que cambiar: la rutina ya es así.",
                            message: "Nothing to change: the routine is already like that.")
        }
        // Las ediciones guardadas son pocas y atómicas (la lista de ejercicios entera); el tamaño del cambio se mide con lo
        // que pidió el agente: quitar un ejercicio es borrar y cuatro cambios son más de tres.
        let change = AgentChange(date: backend.now, actor: actor, tool: CenitToolName.modificarRutina.rawValue,
                                 note: clean(input.nota), edits: edits, magnitude: AgentChange.classify(logical))
        try backend.commit(change)
        return CambioRutinaOutput(cambio: CambioOut(change), rutina: output(updated))
    }

    // MARK: - Mover el plan

    public func moverPlan(_ input: MoverPlanInput) throws(ToolError) -> MoverPlanOutput {
        guard (1...7).contains(input.hasta) else { throw .invalid("hasta", "El día va de 1 (lunes) a 7 (domingo).", "Day goes from 1 (Monday) to 7 (Sunday).") }
        if let desde = input.desde, !(1...7).contains(desde) {
            throw .invalid("desde", "El día va de 1 (lunes) a 7 (domingo).", "Day goes from 1 (Monday) to 7 (Sunday).")
        }
        let mode = input.siOcupado ?? "intercambiar"
        guard ["intercambiar", "quitar", "error"].contains(mode) else {
            throw .invalid("si_ocupado", "Es intercambiar, quitar o error.", "It is intercambiar, quitar or error.")
        }
        let routines = backend.routines()
        let week = backend.week(containing: backend.now)
        let program = backend.program().flatMap { $0.terminado || $0.enPausa ? nil : $0 }
        let today = weekday(backend.now)

        // Qué rutina se mueve y desde qué día.
        let moving: ToolRoutine
        let from: Int
        if let text = input.rutina {
            moving = try routine(text, field: "rutina")
            let planned = Set(moving.dias).union(week.dias.filter { $0.toca?.rutinaId == moving.id }.map(\.diaSemana))
            if let desde = input.desde {
                guard planned.contains(desde) else {
                    throw ToolError("no_encontrado", mensaje: "\(moving.nombre) no toca ese día.",
                                    message: "\(moving.nombreEn) isn't planned on that day.", campo: "desde",
                                    opciones: planned.sorted().map(String.init))
                }
                from = desde
            } else if planned.count == 1, let only = planned.first {
                from = only
            } else if planned.contains(today) {
                from = today
            } else {
                throw ToolError("entrada_invalida", mensaje: planned.isEmpty ? "\(moving.nombre) no tiene días; usa modificar_rutina."
                                    : "\(moving.nombre) toca varios días: di cuál con desde.",
                                message: planned.isEmpty ? "\(moving.nombreEn) has no days; use modificar_rutina."
                                    : "\(moving.nombreEn) is planned on several days: say which with desde.",
                                campo: "desde", opciones: planned.sorted().map(String.init))
            }
        } else {
            guard let desde = input.desde else {
                throw .invalid("desde", "Di qué día se mueve (desde) o qué rutina (rutina).", "Say which day (desde) or routine (rutina) moves.")
            }
            let key = week.dias.first { $0.diaSemana == desde }?.toca?.rutinaId ?? routines.first { $0.dias.contains(desde) }?.id
            guard let key, let found = routines.first(where: { $0.id == key }) else {
                throw ToolError("no_encontrado", mensaje: "Ese día no toca ninguna rutina.", message: "No routine is planned on that day.",
                                campo: "desde")
            }
            moving = found
            from = desde
        }
        guard from != input.hasta else {
            throw .invalid("hasta", "El día nuevo es el mismo de ahora.", "The new day is the same as now.")
        }

        var edits: [AgentEdit] = []
        var result: [String: [Int]] = [:]
        func setDays(_ routine: ToolRoutine, _ days: Set<Int>) {
            let before = Set(result[routine.id] ?? routine.dias)
            guard before != days else { return }
            edits.append(.update(entity: EntityRef(kind: "routine", id: routine.id), field: "weekdays",
                                 from: Self.days(Array(before)), to: Self.days(Array(days))))
            result[routine.id] = days.sorted()
        }
        func setPreferred(_ routineID: String, from old: Int?, to new: Int?) {
            guard let program, let day = program.dias.first(where: { $0.rutinaId == routineID }), day.diaPreferido != new else { return }
            edits.append(.update(entity: EntityRef(kind: "programDay", id: "\(program.id)/\(day.id)"), field: "preferredWeekday",
                                 from: day.diaPreferido.map { .number(Double($0)) } ?? .null,
                                 to: new.map { .number(Double($0)) } ?? .null))
            _ = old
        }

        // ¿De quién es el día nuevo?
        let occupant = routines.first { $0.id != moving.id && $0.dias.contains(input.hasta) }
            ?? week.dias.first { $0.diaSemana == input.hasta }?.toca.flatMap { toca in
                toca.rutinaId == moving.id ? nil : routines.first { $0.id == toca.rutinaId }
            }
        if let occupant {
            switch mode {
            case "error":
                throw ToolError("dia_ocupado", mensaje: "Ese día ya es de \(occupant.nombre).", message: "That day already belongs to \(occupant.nombreEn).",
                                campo: "hasta", opciones: [occupant.id])
            case "quitar":
                setDays(occupant, Set(occupant.dias).subtracting([input.hasta]))
                setPreferred(occupant.id, from: input.hasta, to: nil)
            default:
                setDays(occupant, Set(occupant.dias).subtracting([input.hasta]).union([from]))
                setPreferred(occupant.id, from: input.hasta, to: from)
            }
        }
        setDays(moving, Set(moving.dias).subtracting([from]).union([input.hasta]))
        setPreferred(moving.id, from: from, to: input.hasta)
        guard !edits.isEmpty else {
            throw ToolError("entrada_invalida", mensaje: "No hay nada que mover.", message: "Nothing to move.")
        }
        let change = AgentChange(date: backend.now, actor: actor, tool: CenitToolName.moverPlan.rawValue, note: clean(input.nota), edits: edits)
        try backend.commit(change)
        let changed = routines.filter { result[$0.id] != nil }.map {
            MoverPlanOutput.Rutina(id: $0.id, nombre: $0.nombre, dias: result[$0.id] ?? $0.dias)
        }
        return MoverPlanOutput(cambio: CambioOut(change), rutinas: changed)
    }

    // MARK: - Sesiones

    public func registrarSesion(_ input: RegistrarSesionInput) throws(ToolError) -> RegistrarSesionOutput {
        guard var start = ToolCodec.parseDate(input.inicio, calendar: calendar) else {
            throw .invalid("inicio", "La fecha no se entiende; usa ISO 8601 (2026-10-21T18:30:00-06:00) o AAAA-MM-DD.",
                           "Unreadable date; use ISO 8601 (2026-10-21T18:30:00-06:00) or YYYY-MM-DD.")
        }
        if input.inicio.trimmingCharacters(in: .whitespaces).count == 10 {
            start = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: start) ?? start
        }
        start = Date(timeIntervalSince1970: start.timeIntervalSince1970.rounded(.down))
        guard start <= backend.now.addingTimeInterval(5 * 60) else {
            throw .invalid("inicio", "Solo se registran sesiones que ya pasaron.", "Only sessions that already happened can be logged.")
        }
        guard start > backend.now.addingTimeInterval(-10 * 365 * 86_400) else {
            throw .invalid("inicio", "La fecha es de hace más de diez años.", "The date is more than ten years ago.")
        }
        let routine = try input.rutina.map { text throws(ToolError) in try self.routine(text, field: "rutina") }
        let type: ToolTrainingType
        if let text = input.tipo { type = try trainingType(text, field: "tipo") } else {
            type = routine.flatMap { ToolTrainingType(rawValue: $0.tipo) } ?? .full
        }
        let name: String
        if let text = input.nombre { name = try routineName(text, field: "nombre") } else if let routine {
            name = routine.nombre
        } else {
            throw .invalid("nombre", "Sin rutina, la sesión necesita un nombre.", "Without a routine, the session needs a name.")
        }
        var exercises: [ToolLoggedSession.Ejercicio] = []
        if let given = input.ejercicios, !given.isEmpty {
            for (index, exercise) in given.enumerated() {
                let field = "ejercicios[\(index)]"
                let resolved = try resolveExercise(exercise.ejercicio, field: "\(field).ejercicio", includeHidden: true)
                exercises.append(.init(ejercicioId: resolved.id, series: try doneSets(exercise.series, field: "\(field).series")))
            }
        } else if let routine {
            // "Hice Pierna": como estaba planeada.
            exercises = routine.ejercicios.map { .init(ejercicioId: $0.ejercicioId, series: $0.series) }
        } else {
            throw .invalid("ejercicios", "Faltan los ejercicios hechos (o la rutina que se hizo tal cual).",
                           "The exercises done are missing (or the routine done as planned).")
        }
        let minutes = input.minutos ?? routine?.minutos ?? Self.estimatedMinutes(exercises.map { ToolRoutineItem(ejercicioId: $0.ejercicioId, series: $0.series) })
        guard (1...600).contains(minutes) else { throw .invalid("minutos", "Los minutos van de 1 a 600.", "Minutes go from 1 to 600.") }
        let effort = try input.esfuerzo.map { text throws(ToolError) in try self.effort(text) }
        let id = SesionOut.id(startedAt: start)
        if backend.sessions().contains(where: { $0.id == id }) || backend.openSession()?.id == id {
            throw ToolError("conflicto", mensaje: "Ya hay una sesión que empezó en ese mismo momento.",
                            message: "A session already started at that same moment.", campo: "inicio", opciones: [id])
        }
        let logged = ToolLoggedSession(id: id, rutinaId: routine?.id, rutina: name, tipo: type.rawValue, inicio: start,
                                       fin: start.addingTimeInterval(TimeInterval(minutes * 60)), esfuerzo: effort?.rawValue,
                                       nota: clean(input.nota), ejercicios: exercises)
        let change = AgentChange(date: backend.now, actor: actor, tool: CenitToolName.registrarSesion.rawValue, note: clean(input.nota),
                                 edits: [.create(entity: EntityRef(kind: "workout", id: id), snapshot: ToolCodec.jsonValue(logged))])
        try backend.commit(change)
        return RegistrarSesionOutput(cambio: CambioOut(change), sesion: output(logged))
    }

    public func empezarSesion(_ input: EmpezarSesionInput) throws(ToolError) -> EmpezarSesionOutput {
        if let open = backend.openSession() {
            throw ToolError("sesion_abierta", mensaje: "Ya hay una sesión abierta: \(open.rutina).",
                            message: "A session is already open: \(open.rutina).", opciones: [open.id])
        }
        let routine: ToolRoutine
        if let text = input.rutina {
            routine = try self.routine(text, field: "rutina")
        } else {
            let week = backend.week(containing: backend.now)
            guard let key = week.dias.first(where: { $0.fecha == week.hoy })?.toca?.rutinaId,
                  let found = backend.routines().first(where: { $0.id == key }) else {
                throw ToolError("sin_rutina_hoy", mensaje: "Hoy no toca ninguna rutina; di cuál.",
                                message: "No routine is planned today; say which.", campo: "rutina",
                                opciones: backend.routines().map(\.nombre))
            }
            routine = found
        }
        let session = try backend.startSession(routineID: routine.id)
        let snapshot: JSONValue = .object(["estado": .string("abierta"), "rutina_id": .string(routine.id)])
        let change = AgentChange(date: backend.now, actor: actor, tool: CenitToolName.empezarSesion.rawValue,
                                 edits: [.create(entity: EntityRef(kind: "workout", id: session.id), snapshot: snapshot)])
        backend.recordApplied(change)
        return EmpezarSesionOutput(cambio: CambioOut(change), sesion: session)
    }

    // MARK: - Deshacer y confirmar

    public func deshacerCambio(_ input: DeshacerCambioInput) throws(ToolError) -> DeshacerCambioOutput {
        guard let id = UUID(uuidString: input.cambioId) else {
            throw .invalid("cambio_id", "El id del cambio no es válido.", "The change id is not valid.")
        }
        try backend.undo(id)
        return DeshacerCambioOutput(cambio: try changeOut(id))
    }

    /// La persona confirma un cambio propuesto (la pantalla del registro o la confirmación de un App Intent). No es una
    /// herramienta: un agente nunca confirma lo suyo.
    public func confirmar(_ id: UUID) throws(ToolError) -> CambioOut {
        try backend.confirm(id)
        return try changeOut(id)
    }

    public func rechazar(_ id: UUID) throws(ToolError) -> CambioOut {
        backend.reject(id)
        return try changeOut(id)
    }

    private func changeOut(_ id: UUID) throws(ToolError) -> CambioOut {
        guard let change = backend.changes().first(where: { $0.id == id }) else {
            throw ToolError("no_encontrado", mensaje: "No existe ese cambio.", message: "That change doesn't exist.", campo: "cambio_id")
        }
        return CambioOut(change)
    }
}

// MARK: - Respuesta

struct ToolResponse<Result: Encodable>: Encodable {
    var ok: Bool
    var resultado: Result?
    var error: (any Error)?

    enum CodingKeys: String, CodingKey { case ok, resultado, error }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(ok, forKey: .ok)
        if let resultado { try container.encode(resultado, forKey: .resultado) }
        if let error {
            let tool = error as? ToolError ?? ToolError("error", mensaje: "Algo salió mal.", message: "Something went wrong.")
            try container.encode(tool, forKey: .error)
        }
    }
}

struct AnyEncodable: Encodable {
    private let encodeValue: (any Encoder) throws -> Void
    init<T: Encodable>(_ value: T) { encodeValue = value.encode }
    func encode(to encoder: any Encoder) throws { try encodeValue(encoder) }
}

extension String {
    /// "rutinaId" → "rutina_id" (para nombrar el campo en un error).
    var snakeCased: String {
        var out = ""
        for character in self {
            if character.isUppercase { out += "_" + character.lowercased() } else { out.append(character) }
        }
        return out
    }
}
