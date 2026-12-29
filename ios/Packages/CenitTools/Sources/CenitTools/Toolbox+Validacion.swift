import Foundation
import CenitCore
import CenitImport

// MARK: - Validación y resolución

extension CenitToolbox {
    func weekday(_ date: Date) -> Int {
        let value = calendar.component(.weekday, from: date)
        return value == 1 ? 7 : value - 1
    }

    func clean(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    func routineName(_ text: String, field: String) throws(ToolError) -> String {
        guard let name = clean(text) else { throw .invalid(field, "El nombre no puede ir vacío.", "The name can't be empty.") }
        guard name.count <= 60 else { throw .invalid(field, "El nombre es muy largo (60 letras como mucho).", "The name is too long (60 characters at most).") }
        return name
    }

    func minutesRange(_ minutes: Int, field: String) throws(ToolError) {
        guard (5...300).contains(minutes) else { throw .invalid(field, "Los minutos van de 5 a 300.", "Minutes go from 5 to 300.") }
    }

    func weekdays(_ days: [Int], field: String) throws(ToolError) -> Set<Int> {
        guard days.allSatisfy({ (1...7).contains($0) }) else {
            throw .invalid(field, "Los días van de 1 (lunes) a 7 (domingo).", "Days go from 1 (Monday) to 7 (Sunday).")
        }
        return Set(days)
    }

    func trainingType(_ text: String, field: String) throws(ToolError) -> ToolTrainingType {
        let folded = ExerciseMatcher.normalize(text).replacingOccurrences(of: " ", with: "")
        let aliases: [String: ToolTrainingType] = ["empuje": .empuje, "push": .empuje, "tiron": .tiron, "pull": .tiron,
                                                   "pierna": .pierna, "piernas": .pierna, "leg": .pierna, "legs": .pierna,
                                                   "full": .full, "fullbody": .full, "cuerpocompleto": .full,
                                                   "rapido": .rapido, "quick": .rapido]
        guard let type = ToolTrainingType(rawValue: text) ?? aliases[folded] else {
            throw ToolError("entrada_invalida", mensaje: "El tipo es empuje, tiron, pierna, full o rapido.",
                            message: "Type is empuje, tiron, pierna, full or rapido.", campo: field,
                            opciones: ToolTrainingType.allCases.map(\.rawValue))
        }
        return type
    }

    func effort(_ text: String) throws(ToolError) -> EffortLevel {
        if let level = EffortLevel(rawValue: text) { return level }
        let aliases: [String: EffortLevel] = ["facil": .easy, "bien": .good, "duro": .hard, "muy duro": .veryHard,
                                              "al limite": .maxEffort, "limite": .maxEffort]
        guard let level = aliases[ExerciseMatcher.normalize(text)] else {
            throw ToolError("entrada_invalida", mensaje: "El esfuerzo es easy, good, hard, veryHard o maxEffort.",
                            message: "Effort is easy, good, hard, veryHard or maxEffort.", campo: "esfuerzo",
                            opciones: EffortLevel.allCases.map(\.rawValue))
        }
        return level
    }

    func repRange(_ minimum: Int?, _ maximum: Int?, field: String) throws(ToolError) -> ClosedRange<Int>? {
        guard let minimum, let maximum else { return nil }
        guard minimum >= 1, maximum <= 100, minimum <= maximum else {
            throw .invalid("\(field).reps_min", "El rango de reps va de 1 a 100 y el mínimo no pasa del máximo.",
                           "Rep range goes from 1 to 100 and the minimum can't exceed the maximum.")
        }
        return minimum...maximum
    }

    func insertPosition(_ position: Int?, count: Int, field: String) throws(ToolError) -> Int {
        guard let position else { return count }
        guard (1...(count + 1)).contains(position) else {
            throw .invalid(field, "La posición va de 1 a \(count + 1).", "Position goes from 1 to \(count + 1).")
        }
        return position - 1
    }

    /// El lugar de un ejercicio en la rutina (por clave o nombre).
    func itemIndex(_ text: String, in routine: ToolRoutine, field: String) throws(ToolError) -> Int {
        if let index = routine.ejercicios.firstIndex(where: { $0.ejercicioId == text }) { return index }
        let library = backend.exercises()
        let inRoutine = routine.ejercicios.compactMap { item in library.first { $0.id == item.ejercicioId } }
        let matcher = ExerciseMatcher(library: inRoutine.map(\.libraryValue), aliases: backend.exerciseAliases())
        if let key = matcher.match(text).key ?? matcher.search(text, limit: 1).first,
           let index = routine.ejercicios.firstIndex(where: { $0.ejercicioId == key }) {
            return index
        }
        throw ToolError("no_encontrado", mensaje: "Ese ejercicio no está en \(routine.nombre).",
                        message: "That exercise isn't in \(routine.nombreEn).", campo: field, opciones: inRoutine.map(\.nombre))
    }

    /// Un ejercicio de la biblioteca por clave o por nombre (es/en, sinónimos, erratas), con `ExerciseMatcher`.
    func resolveExercise(_ text: String, field: String, includeHidden: Bool = false) throws(ToolError) -> ToolExercise {
        let all = backend.exercises()
        if let found = all.first(where: { $0.id == text }) { return found }
        let library = includeHidden ? all : all.filter { !$0.oculto }
        let matcher = ExerciseMatcher(library: library.map(\.libraryValue), aliases: backend.exerciseAliases())
        let names = { (keys: [String]) in keys.compactMap { key in library.first { $0.id == key }?.nombre } }
        switch matcher.match(text) {
        case .recognized(let key):
            if let found = library.first(where: { $0.id == key }) { return found }
        case .confirm(let key, let score):
            if score >= 0.8, let found = library.first(where: { $0.id == key }) { return found }
            throw ToolError("ejercicio_ambiguo", mensaje: "No es claro qué ejercicio es \"\(text)\". ¿Es alguno de estos?",
                            message: "It's not clear which exercise \"\(text)\" is. Is it one of these?", campo: field,
                            opciones: names([key] + matcher.search(text, limit: 3).filter { $0 != key }))
        case .new:
            break
        }
        if let key = matcher.search(text, limit: 1).first, let found = library.first(where: { $0.id == key }),
           ExerciseMatcher.normalize(found.nombre).hasPrefix(ExerciseMatcher.normalize(text)) {
            return found
        }
        throw ToolError("ejercicio_desconocido", mensaje: "No hay un ejercicio \"\(text)\" en la biblioteca.",
                        message: "There's no exercise \"\(text)\" in the library.", campo: field,
                        opciones: names(matcher.search(text, limit: 5)))
    }

    /// Las rutinas por clave o nombre (es/en): exacto primero, luego lo que lo contiene.
    func routinesMatching(_ text: String, field: String) throws(ToolError) -> [ToolRoutine] {
        let routines = backend.routines()
        if let found = routines.first(where: { $0.id == text }) { return [found] }
        let folded = ExerciseMatcher.normalize(text)
        let exact = routines.filter { ExerciseMatcher.normalize($0.nombre) == folded || ExerciseMatcher.normalize($0.nombreEn) == folded }
        if !exact.isEmpty { return exact }
        let partial = routines.filter {
            ExerciseMatcher.normalize($0.nombre).contains(folded) || ExerciseMatcher.normalize($0.nombreEn).contains(folded)
        }
        guard !folded.isEmpty, !partial.isEmpty else {
            throw ToolError("rutina_desconocida", mensaje: "No hay una rutina \"\(text)\".", message: "There's no routine \"\(text)\".",
                            campo: field, opciones: routines.map(\.nombre))
        }
        return partial
    }

    func routine(_ text: String, field: String) throws(ToolError) -> ToolRoutine {
        let found = try routinesMatching(text, field: field)
        guard found.count == 1, let only = found.first else {
            throw ToolError("entrada_invalida", mensaje: "Hay varias rutinas que se llaman así; usa su id.",
                            message: "Several routines match that name; use its id.", campo: field, opciones: found.map(\.id))
        }
        return only
    }

    /// Series planeadas: reps de 1 a 100 (o segundos en las de tiempo), peso de 0 a 1000 kg, RPE de 1 a 10.
    func plannedSets(_ input: [SerieIn], field: String) throws(ToolError) -> [ToolSet] {
        try sets(input, field: field, allowZeroReps: false)
    }

    /// Series hechas: igual, pero se aceptan 0 reps (una serie fallida).
    func doneSets(_ input: [SerieIn], field: String) throws(ToolError) -> [ToolSet] {
        try sets(input, field: field, allowZeroReps: true)
    }

    private func sets(_ input: [SerieIn], field: String, allowZeroReps: Bool) throws(ToolError) -> [ToolSet] {
        guard !input.isEmpty else { throw .invalid(field, "Hace falta al menos una serie.", "At least one set is needed.") }
        var result: [ToolSet] = []
        for (index, set) in input.enumerated() {
            let place = "\(field)[\(index)]"
            let kind = try setKind(set.tipo, field: "\(place).tipo")
            let side = try setSide(set.lado, field: "\(place).lado")
            if set.pesoKg != nil, set.pesoLb != nil {
                throw .invalid("\(place).peso_kg", "Usa peso_kg o peso_lb, no los dos.", "Use peso_kg or peso_lb, not both.")
            }
            let weight = set.pesoKg ?? set.pesoLb.map { WeightUnit.pounds.kilograms($0) } ?? 0
            guard (0...1000).contains(weight) else {
                throw .invalid("\(place).peso_kg", "El peso va de 0 a 1000 kg.", "Weight goes from 0 to 1000 kg.")
            }
            var reps: Int?
            var seconds: Int?
            if kind.isTimed {
                guard let value = set.segundos, (1...3600).contains(value) else {
                    throw .invalid("\(place).segundos", "Una serie por tiempo necesita segundos (1 a 3600).",
                                   "A timed set needs seconds (1 to 3600).")
                }
                seconds = value
            } else {
                guard let value = set.reps, ((allowZeroReps ? 0 : 1)...100).contains(value) else {
                    throw .invalid("\(place).reps", "Hacen falta las reps (1 a 100).", "Reps are needed (1 to 100).")
                }
                reps = value
                if let value = set.segundos { seconds = value }
            }
            if let rpe = set.rpe, !(1...10).contains(rpe) {
                throw .invalid("\(place).rpe", "El RPE va de 1 a 10.", "RPE goes from 1 to 10.")
            }
            var drops: [Double]?
            if let values = set.dropsKg, !values.isEmpty {
                guard kind == .drop else {
                    throw .invalid("\(place).drops_kg", "Los tramos solo van en una serie drop.", "Drop segments only go in a drop set.")
                }
                guard values.allSatisfy({ (0..<weight).contains($0) || weight == 0 }) else {
                    throw .invalid("\(place).drops_kg", "Cada tramo pesa menos que el anterior.", "Each segment weighs less than the one before.")
                }
                drops = values
            }
            let times = set.veces ?? 1
            guard (1...20).contains(times) else { throw .invalid("\(place).veces", "veces va de 1 a 20.", "veces goes from 1 to 20.") }
            var spec = ToolSet(spec: SetSpec(kind: kind, weight: weight, reps: reps, side: side, seconds: seconds, targetRPE: set.rpe,
                                             dropWeights: drops ?? []))
            spec.segundos = seconds
            result += Array(repeating: spec, count: times)
        }
        guard result.count <= 30 else { throw .invalid(field, "Como mucho 30 series por ejercicio.", "At most 30 sets per exercise.") }
        return result
    }

    /// «Ponme el press en 4×5» no dice el peso: se queda el que había, no 0. Si ninguna serie trae peso, también se quedan los
    /// calentamientos.
    static func keepingWeights(_ sets: [ToolSet], asked: [SerieIn], before: [ToolSet]) -> [ToolSet] {
        let unsaid = asked.flatMap { Array(repeating: $0.pesoKg == nil && $0.pesoLb == nil, count: $0.veces ?? 1) }
        guard unsaid.count == sets.count, unsaid.contains(true) else { return sets }
        let old = before.map(\.spec)
        var seen: [Bool: Int] = [:]
        var result: [ToolSet] = []
        for (set, missing) in zip(sets, unsaid) {
            let spec = set.spec
            let warmup = spec.kind == .warmup
            let position = seen[warmup, default: 0]
            seen[warmup] = position + 1
            let same = old.filter { ($0.kind == .warmup) == warmup }
            guard missing, let past = same.indices.contains(position) ? same[position] : same.last, past.weight != 0 else {
                result.append(set)
                continue
            }
            var kept = spec
            kept.weight = past.weight
            var made = ToolSet(spec: kept)
            made.segundos = set.segundos
            result.append(made)
        }
        if !unsaid.contains(false), !result.contains(where: { $0.spec.kind == .warmup }) {
            result = before.filter { $0.spec.kind == .warmup } + result
        }
        return result
    }

    func setKind(_ text: String?, field: String) throws(ToolError) -> SetKind {
        guard let text else { return .normal }
        if let kind = SetKind(rawValue: text) { return kind }
        let aliases: [String: SetKind] = ["calentamiento": .warmup, "aproximacion": .warmup, "trabajo": .normal, "fallo": .failure,
                                          "al fallo": .failure, "tiempo": .timed, "por tiempo": .timed, "por lado": .unilateral,
                                          "unilateral": .unilateral, "rest pause": .restPause, "myo reps": .myoReps]
        guard let kind = aliases[ExerciseMatcher.normalize(text)] else {
            throw ToolError("entrada_invalida", mensaje: "Ese tipo de serie no existe.", message: "That set type doesn't exist.",
                            campo: field, opciones: SetKind.allCases.map(\.rawValue))
        }
        return kind
    }

    func setSide(_ text: String?, field: String) throws(ToolError) -> SetSide {
        guard let text else { return .both }
        if let side = SetSide(rawValue: text) { return side }
        let aliases: [String: SetSide] = ["ambos": .both, "izquierda": .left, "izquierdo": .left, "derecha": .right, "derecho": .right]
        guard let side = aliases[ExerciseMatcher.normalize(text)] else {
            throw ToolError("entrada_invalida", mensaje: "El lado es both, left o right.", message: "Side is both, left or right.",
                            campo: field, opciones: SetSide.allCases.map(\.rawValue))
        }
        return side
    }

    /// Un día es de una sola rutina: los días que toma esta se les quitan a las demás (como en Editar rutina).
    func takeDays(_ days: Set<Int>, for routineID: String) -> [AgentEdit] {
        guard !days.isEmpty else { return [] }
        return backend.routines().filter { $0.id != routineID && !Set($0.dias).isDisjoint(with: days) }.map { other in
            .update(entity: EntityRef(kind: "routine", id: other.id), field: "weekdays", from: Self.days(other.dias),
                    to: Self.days(Array(Set(other.dias).subtracting(days))))
        }
    }

    static func days(_ days: [Int]) -> JSONValue { .array(days.sorted().map { .number(Double($0)) }) }

    /// Segundos por serie con su descanso (los de Editar rutina): trabajo 40 s + 2:00 y calentamiento 30 s + 1:00.
    static func estimate(_ items: [ToolRoutineItem]) -> Int {
        items.reduce(0) { total, item in
            total + item.series.reduce(0) { $0 + ((SetKind(rawValue: $1.tipo) ?? .normal).isWorking ? 160 : 90) }
        } / 60
    }

    /// Los minutos de una rutina nueva, redondeados a 5.
    static func estimatedMinutes(_ items: [ToolRoutineItem]) -> Int {
        max(5, Int((Double(estimate(items)) / 5).rounded()) * 5)
    }

    // MARK: Salidas

    func output(_ routine: ToolRoutine) -> RutinaOut {
        let library = Dictionary(backend.exercises().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let exercises = routine.ejercicios.map { item in
            RutinaOut.Ejercicio(ejercicioId: item.ejercicioId, nombre: library[item.ejercicioId]?.nombre ?? item.ejercicioId,
                                nombreEn: library[item.ejercicioId]?.nombreEn ?? item.ejercicioId, superserie: item.superserie,
                                nota: item.nota, notaEn: item.notaEn, repsMin: item.repsMin, repsMax: item.repsMax, series: item.series)
        }
        let working = routine.ejercicios.flatMap(\.series).filter { (SetKind(rawValue: $0.tipo) ?? .normal).isWorking }.count
        return RutinaOut(id: routine.id, nombre: routine.nombre, nombreEn: routine.nombreEn, tipo: routine.tipo, minutos: routine.minutos,
                         dias: routine.dias, seriesDeTrabajo: working, ejercicios: exercises)
    }

    func output(_ session: ToolLoggedSession) -> SesionOut {
        let library = Dictionary(backend.exercises().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return SesionOut(id: session.id, rutinaId: session.rutinaId, rutina: session.rutina, tipo: session.tipo, inicio: session.inicio,
                         fin: session.fin, minutos: Int(session.fin.timeIntervalSince(session.inicio) / 60), terminadaAntes: false,
                         esfuerzo: session.esfuerzo, kcal: nil, pulsoMedio: nil, nota: session.nota, origen: "agente",
                         ejercicios: session.ejercicios.map { exercise in
                             SesionOut.Ejercicio(ejercicioId: exercise.ejercicioId, nombre: library[exercise.ejercicioId]?.nombre ?? exercise.ejercicioId,
                                                 nombreEn: library[exercise.ejercicioId]?.nombreEn ?? exercise.ejercicioId,
                                                 series: exercise.series.map {
                                                     SerieHechaOut(tipo: $0.tipo, lado: $0.lado, pesoKg: $0.pesoKg, reps: $0.reps ?? 0,
                                                                   segundos: $0.segundos, rpe: $0.rpe, dropsKg: $0.dropsKg,
                                                                   origen: RepSource.agent.rawValue)
                                                 })
                         })
    }
}

extension ToolExercise {
    var libraryValue: LibraryExercise { LibraryExercise(key: id, name: nombre, nameEN: nombreEn, load: carga) }
}
