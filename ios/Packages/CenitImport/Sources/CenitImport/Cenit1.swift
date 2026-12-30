import Foundation
import CenitCore

/// El formato `cenit-1`: un bloque JSON que entrega la IA del usuario.
///
/// La lectura es determinista y en el teléfono:
/// 1. Busca el primer objeto JSON con `"formato": "cenit-1"`, aunque venga entre charla o dentro de un bloque de código.
/// 2. Valida los campos. Lo que falta no hace fallar: se marca en la revisión (con su línea dentro del bloque).
/// 3. Un `tipo` o una `progresion` que no se conocen pasan a `full` y `doble`, para confirmar.
///
/// Además de los campos del formato acepta, opcionales: `rpe`, `segundos` (series por tiempo), `lado` o `unilateral`,
/// `tipo_serie`, `calentamiento` (número o lista de `{reps, peso_kg}`) y `detalle` (una lista de series con `tipo`,
/// `reps`, `peso_kg`, `segundos`, `rpe`, `lado` y `drops_kg`). Las claves también se aceptan en inglés.
public enum Cenit1 {
    public static let formatName = "cenit-1"

    /// Lo que se encontró en el texto pegado.
    public enum Located: Sendable {
        /// El bloque, con la línea del texto donde empieza.
        case block(LineJSON, firstLine: Int)
        /// Hay un bloque cenit-1 pero no se pudo leer (con la línea dentro del bloque).
        case broken(LineJSON.SyntaxError)
    }

    /// El texto menciona el formato (aunque el bloque esté roto).
    public static func mentionsFormat(_ text: String) -> Bool {
        text.range(of: "cenit-1", options: [.caseInsensitive]) != nil || text.range(of: "cenit1", options: [.caseInsensitive]) != nil
    }

    /// Busca el bloque. Nil si el texto no trae ninguno (entonces se lee como texto libre).
    public static func locate(in text: String) -> Located? {
        guard mentionsFormat(text) else { return nil }
        let chars = Array(text)
        var line = 1
        var lineAt: [Int] = []
        lineAt.reserveCapacity(chars.count)
        for c in chars {
            lineAt.append(line)
            if c.isNewline { line += 1 }
        }
        for (index, c) in chars.enumerated() where c == "{" {
            guard let (value, _) = try? LineJSON.parse(chars, from: index, startLine: 1) else { continue }
            if isCenit1(value) { return .block(value, firstLine: lineAt[index]) }
        }
        // Menciona el formato pero no hay un objeto que se pueda leer: el error del bloque más probable.
        guard let start = likelyBlockStart(chars) else { return .broken(.init(line: 1, problem: .unexpectedEnd)) }
        do {
            _ = try LineJSON.parse(chars, from: start, startLine: 1)
            return .broken(.init(line: 1, problem: .unexpectedValue))
        } catch {
            return .broken(error)
        }
    }

    /// `"formato": "cenit-1"` (o un formato cenit de otra versión, que se marca).
    static func isCenit1(_ value: LineJSON) -> Bool {
        guard let format = value["formato", "format"]?.string?.lowercased() else { return false }
        return format.hasPrefix("cenit")
    }

    /// El `{` donde empieza el bloque: el primero después del último ``` antes de la mención del formato, o el primero.
    static func likelyBlockStart(_ chars: [Character]) -> Int? {
        let text = String(chars)
        guard let mention = text.range(of: "cenit", options: .caseInsensitive) else { return nil }
        let mentionIndex = text.distance(from: text.startIndex, to: mention.lowerBound)
        var fence: Int?
        var i = 0
        while i + 2 < mentionIndex {
            if chars[i] == "`", chars[i + 1] == "`", chars[i + 2] == "`" { fence = i; i += 3 } else { i += 1 }
        }
        let from = fence ?? 0
        return chars[from..<mentionIndex].firstIndex(of: "{")
    }

    // MARK: Leer

    /// Lee el texto completo: busca el bloque y lo convierte. Lanza si no hay bloque o si está roto.
    public static func read(_ text: String) throws(PlanReadError) -> ImportedPlan {
        switch locate(in: text) {
        case .none: throw .noCenit1Block
        case .broken(let error): throw .syntax(error)
        case .block(let value, _): return plan(from: value, origin: .cenit1)
        }
    }

    /// Convierte el objeto (ya leído) en un plan, marcando lo que falte.
    public static func plan(from root: LineJSON, origin: ImportOrigin) -> ImportedPlan {
        var builder = Builder(root: root)
        return builder.build(origin: origin)
    }

    struct Builder {
        let root: LineJSON
        var issues: [ImportIssue] = []

        init(root: LineJSON) { self.root = root }

        /// Línea dentro del bloque (la primera línea del bloque es la 1).
        func line(_ node: LineJSON?) -> Int? { node.map { $0.line - root.line + 1 } }

        mutating func warn(_ code: ImportIssue.Code, _ node: LineJSON?) { issues.append(ImportIssue(code, severity: .warning, line: line(node))) }
        mutating func error(_ code: ImportIssue.Code, _ node: LineJSON?) { issues.append(ImportIssue(code, severity: .error, line: line(node))) }

        mutating func build(origin: ImportOrigin) -> ImportedPlan {
            if let format = root["formato", "format"]?.string, format.lowercased() != Cenit1.formatName, format.lowercased() != "cenit1" {
                warn(.unsupportedFormat(format), root["formato", "format"])
            }
            let name = root["nombre", "name", "plan"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if name.isEmpty { warn(.missingPlanName, root) }

            let daysNode = root["dias", "days", "rutinas", "routines"]
            let days = daysNode?.array ?? []
            if days.isEmpty { error(.noDays, daysNode ?? root) }
            var routines: [ImportedRoutine] = []
            for (n, day) in days.enumerated() { routines.append(routine(day, number: n + 1)) }

            var weeks = 1
            if let node = root["semanas", "weeks"] {
                if let value = node.number, value >= 1, value.rounded() == value, let whole = Int(imported: value) { weeks = whole }
                else if !node.isNull { warn(.invalidWeeks(node.string ?? ""), node) }
            }
            var deloads: [Int] = []
            if let node = root["descarga", "descargas", "deload", "deloads", "deload_weeks"] {
                let values = node.array ?? [node]
                for value in values {
                    guard let week = value.number.flatMap(Int.init(imported:)) else { continue }
                    if (1...weeks).contains(week) { deloads.append(week) } else { warn(.deloadOutOfRange(week: week), value) }
                }
            }
            let program = weeks > 1
                ? ImportedProgram(name: name, weeks: weeks, deloadWeeks: Array(Set(deloads)).sorted(), dayIDs: routines.map(\.id))
                : nil
            return ImportedPlan(name: name, origin: origin, routines: routines, program: program, issues: issues)
        }

        mutating func routine(_ node: LineJSON, number: Int) -> ImportedRoutine {
            var name = node["nombre", "name", "dia", "day"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if name.isEmpty {
                warn(.missingDayName(day: number), node)
                name = ""
            }
            var type: ImportedTrainingType
            var confirm = false
            if let raw = node["tipo", "type"]?.string, !raw.trimmingCharacters(in: .whitespaces).isEmpty {
                if let known = TypeWords.type(raw) { type = known } else {
                    type = .full
                    confirm = true
                    warn(.unknownType(raw), node["tipo", "type"])
                }
            } else {
                type = TypeWords.guess(fromName: name) ?? .full
                confirm = true
            }
            let exerciseNodes = node["ejercicios", "exercises"]?.array ?? []
            if exerciseNodes.isEmpty { error(.noExercises(day: name), node) }
            var exercises: [ImportedExercise] = []
            var partners: [UUID: (String, LineJSON)] = [:]
            for ex in exerciseNodes {
                let (exercise, partner) = self.exercise(ex)
                exercises.append(exercise)
                if let partner { partners[exercise.id] = (partner, ex) }
            }
            exercises = linkSupersets(exercises, partners: partners)
            return ImportedRoutine(name: name, type: type, typeNeedsConfirmation: confirm, exercises: exercises, line: line(node))
        }

        /// Une las superseries por nombre y deja juntos a los dos ejercicios.
        mutating func linkSupersets(_ list: [ImportedExercise], partners: [UUID: (String, LineJSON)]) -> [ImportedExercise] {
            var exercises = list
            var group = 0
            for (id, (partner, node)) in partners {
                guard let i = exercises.firstIndex(where: { $0.id == id }) else { continue }
                let wanted = ExerciseMatcher.normalize(partner)
                guard let j = exercises.firstIndex(where: { $0.id != id && ExerciseMatcher.normalize($0.name) == wanted }) else {
                    warn(.supersetPartnerNotFound(exercise: exercises[i].name, partner: partner), node)
                    continue
                }
                let existing = exercises[i].supersetGroup ?? exercises[j].supersetGroup
                let value: Int
                if let existing { value = existing } else { group += 1; value = group }
                exercises[i].supersetGroup = value
                exercises[j].supersetGroup = value
                // Juntos: el compañero pasa detrás del primero de los dos.
                let first = min(i, j), second = max(i, j)
                if second != first + 1 {
                    let moved = exercises.remove(at: second)
                    exercises.insert(moved, at: first + 1)
                }
            }
            return exercises
        }

        mutating func exercise(_ node: LineJSON) -> (ImportedExercise, partner: String?) {
            var name = node["nombre", "name", "ejercicio", "exercise"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if name.isEmpty {
                error(.missingExerciseName, node)
                name = ""
            }
            let weight = Self.kilos(node)
            let rest = Self.seconds(node["descanso_s", "descanso", "rest_s", "rest", "rest_seconds"])
            let rpe = node["rpe"]?.number
            let note = node["nota", "note", "notas", "notes"]?.string.flatMap { $0.isEmpty ? nil : $0 }
            let partner = node["superserie_con", "superset_with", "superserie", "superset"]?.string.flatMap { $0.isEmpty ? nil : $0 }

            // Reps.
            let repsNode = node["reps", "repeticiones", "repetitions"]
            var reps = RepsText.parse(repsNode)
            if repsNode == nil || repsNode?.isNull == true {
                if Self.seconds(node["segundos", "seconds", "duracion_s", "duration_s", "tiempo"]) == nil, node["detalle", "series_detalle", "set_details", "sets_detail"] == nil {
                    error(.missingReps(exercise: name), node)
                }
            } else if reps == nil {
                error(.invalidReps(exercise: name, value: repsNode?.string ?? ""), repsNode)
            }
            if let seconds = Self.seconds(node["segundos", "seconds", "duracion_s", "duration_s", "tiempo"]) {
                reps = RepsText.Parsed(min: nil, max: nil, amrap: false, seconds: seconds, perSide: reps?.perSide ?? false)
            }

            // Tipo y lado de la serie de trabajo.
            var kind: SetKind = .normal
            if let raw = node["tipo_serie", "set_type", "tipo_de_serie"]?.string {
                if let known = SetKindWords.kind(raw) { kind = known } else { warn(.unknownSetKind(exercise: name, value: raw), node["tipo_serie", "set_type"]) }
            }
            var side: SetSide = .both
            if let raw = node["lado", "side"]?.string { side = SetKindWords.side(raw) ?? .both; if kind == .normal { kind = .unilateral } }
            if node["unilateral", "por_lado", "per_side"]?.value == .bool(true) || reps?.perSide == true { if kind == .normal { kind = .unilateral } }
            if reps?.amrap == true, kind == .normal { kind = .amrap }
            if reps?.seconds != nil { kind = .timed }
            let drops = Self.dropKilos(node)
            if !drops.isEmpty, kind == .normal { kind = .drop }

            var sets: [ImportedSet] = []
            // Calentamiento: número de series o lista.
            if let warm = node["calentamiento", "warmup", "warmups", "aproximaciones"] {
                if let list = warm.array {
                    for item in list {
                        sets.append(ImportedSet(kind: .warmup, reps: RepsText.parse(item["reps"])?.min ?? item.number.flatMap(Int.init(imported:)),
                                                weight: Self.kilos(item)))
                    }
                } else if let count = warm.number.flatMap(Int.init(imported:)), count > 0 {
                    sets += Array(repeating: ImportedSet(kind: .warmup, reps: nil), count: min(count, 10))
                }
            }

            if let details = node["detalle", "series_detalle", "set_details", "sets_detail"]?.array, !details.isEmpty {
                var listed = details.map { detailSet($0, exercise: name, fallback: (weight, reps, rpe)) }
                // "series": 3 con un detalle más corto (una serie de muestra, o izquierda y derecha): el detalle es una
                // vuelta y se repite hasta las series dichas; antes se quedaba con las del detalle y perdía series sin
                // avisar (pruebas de importación).
                let declared = min(node["series", "sets"]?.number.flatMap(Int.init(imported:)) ?? 0, 20)
                let work = listed.filter { $0.kind != .warmup }
                if declared > 0, !work.isEmpty {
                    let sided = work.count == 2 && Set(work.map(\.side)) == [.left, .right]
                    let rounds = sided ? declared : 1
                    let target = sided ? declared * 2 : declared
                    if work.count < target {
                        var extra: [ImportedSet] = []
                        if sided { for _ in 1..<rounds { extra += work } }
                        else { extra = Array(repeating: work.last!, count: target - work.count) }
                        listed += extra
                    }
                }
                sets += listed
            } else if let seriesNode = node["series", "sets"], let list = seriesNode.array {
                // "series" como lista de series.
                for item in list { sets.append(detailSet(item, exercise: name, fallback: (weight, reps, rpe))) }
            } else {
                var count = node["series", "sets"]?.number.flatMap(Int.init(imported:)) ?? 0
                if count <= 0 {
                    error(.missingSets(exercise: name), node)
                    count = 0
                }
                let set = ImportedSet(kind: kind, side: side, reps: reps?.min, weight: weight, seconds: reps?.seconds, rpe: rpe,
                                      dropWeights: drops)
                sets += Array(repeating: set, count: min(count, 20))
            }

            var progression: DeclaredProgression?
            let increment = node["incremento_kg", "incremento", "increment_kg", "increment"]?.number
                ?? node["incremento_lb", "incremento_lbs", "increment_lb", "increment_lbs"]?.number.map(Units.kilos(fromPounds:))
            if let raw = node["progresion", "progresión", "progression"]?.string, !raw.isEmpty {
                let kind = ProgressionWords.kind(raw)
                progression = DeclaredProgression(kind: kind ?? .unknown, incrementKg: increment, raw: raw)
                if kind == nil { warn(.unknownProgression(exercise: name, value: raw), node["progresion", "progression"]) }
                else if let kind, kind == .percentage || kind == .reserve {
                    warn(.progressionNotSupported(exercise: name, kind: kind), node["progresion", "progression"])
                }
            } else if let increment {
                progression = DeclaredProgression(kind: reps?.max != reps?.min ? .double : .linear, incrementKg: increment)
            }

            let range: RepRange? = {
                guard let min = reps?.min, let max = reps?.max, max > min else { return nil }
                return RepRange(min: min, max: max)
            }()
            let exercise = ImportedExercise(name: name, sets: sets, repRange: range, restSeconds: rest, progression: progression,
                                            note: note, line: line(node))
            return (exercise, partner)
        }

        mutating func detailSet(_ item: LineJSON, exercise: String, fallback: (Double?, RepsText.Parsed?, Double?)) -> ImportedSet {
            var reps = item.isObject ? RepsText.parse(item["reps", "repeticiones"]) : RepsText.parse(item)
            if let seconds = Self.seconds(item["segundos", "seconds", "duracion_s", "tiempo"]) {
                reps = RepsText.Parsed(min: nil, max: nil, amrap: false, seconds: seconds, perSide: false)
            }
            reps = reps ?? fallback.1
            var kind: SetKind = .normal
            if let raw = item["tipo", "type", "tipo_serie", "set_type"]?.string {
                if let known = SetKindWords.kind(raw) { kind = known } else { warn(.unknownSetKind(exercise: exercise, value: raw), item) }
            }
            var side: SetSide = .both
            if let raw = item["lado", "side"]?.string { side = SetKindWords.side(raw) ?? .both; if kind == .normal { kind = .unilateral } }
            if reps?.amrap == true, kind == .normal { kind = .amrap }
            if reps?.seconds != nil { kind = .timed }
            if reps?.perSide == true, kind == .normal { kind = .unilateral }
            let drops = Self.dropKilos(item)
            if !drops.isEmpty, kind == .normal { kind = .drop }
            return ImportedSet(kind: kind, side: side, reps: reps?.min, weight: Self.kilos(item) ?? fallback.0, seconds: reps?.seconds,
                               rpe: item["rpe"]?.number ?? fallback.2, dropWeights: drops)
        }

        /// Kilos de `peso_kg` (o de libras si viene `peso_lb`).
        static func kilos(_ node: LineJSON) -> Double? {
            if let field = node["peso_kg", "peso", "weight_kg", "weight", "kg"], let value = field.number {
                // «225 lb» escrito en el campo de kilos: manda lo que dice el texto.
                return plausible(field.saysPounds ? Units.kilos(fromPounds: value) : value)
            }
            if let lb = node["peso_lb", "peso_lbs", "weight_lb", "weight_lbs", "lb", "lbs"]?.number { return plausible(Units.kilos(fromPounds: lb)) }
            return nil
        }

        private static func plausible(_ kilos: Double) -> Double? { Units.plausible(kilos) }

        /// Los tramos de un drop en kilos (`drops_kg`, o `drops_lb` en libras).
        static func dropKilos(_ node: LineJSON) -> [Double] {
            if let kilos = node["drops_kg", "drops", "drop_kg"]?.array { return kilos.compactMap(\.number) }
            return (node["drops_lb", "drops_lbs", "drop_lb"]?.array ?? []).compactMap(\.number).map(Units.kilos(fromPounds:))
        }

        /// Segundos de un número o de un texto ("90", "90 s", "2 min", "2:00", "1.5 min").
        static func seconds(_ node: LineJSON?) -> Int? {
            guard let node, !node.isNull else { return nil }
            if case .number(let n) = node.value { return n > 0 ? Int(imported: n) : nil }
            guard let text = node.string?.lowercased().trimmingCharacters(in: .whitespaces) else { return nil }
            return DurationText.seconds(text)
        }
    }
}

/// Por qué no se pudo leer un texto.
public enum PlanReadError: Error, Hashable, Sendable {
    /// El texto no trae un bloque cenit-1.
    case noCenit1Block
    /// El bloque está roto en una línea.
    case syntax(LineJSON.SyntaxError)
    /// El modelo del teléfono no está disponible (no hay Apple Intelligence, está apagado o se está descargando).
    case modelUnavailable(ModelUnavailableReason)
    /// El modelo no pudo leer un plan en el texto (o se negó).
    case modelFailed
    /// El texto no parece un plan (sin días o sin ejercicios).
    case nothingFound
    /// Mandar el texto fuera del teléfono necesita permiso.
    case consentRequired
    /// El proveedor externo todavía no está conectado.
    case notConfigured
    /// El proveedor externo contestó con un problema (clave, saldo, red, límite de uso).
    case provider(ProviderProblem)
    /// El archivo no es un CSV de una app conocida.
    case unknownCSV
    /// Strong trae cargas sin unidad. Hace falta saber en qué unidad se exportaron.
    case missingWeightUnit
    case emptyCSV
}

/// Lo que puede salir mal con un proveedor externo, dicho para la persona.
public enum ProviderProblem: String, Codable, Hashable, Sendable {
    /// La clave no es válida o se revocó.
    case invalidKey
    /// La cuenta del proveedor no tiene saldo.
    case noCredit
    /// No hay internet o no se llega al proveedor.
    case offline
    /// Se pasó el límite de uso por minuto; hay que esperar.
    case rateLimited
    /// El proveedor tardó demasiado.
    case timeout
    /// El proveedor falló o está saturado.
    case unavailable
    /// El proveedor rechazó la petición (por ejemplo, el modelo no existe).
    case rejected
}

public enum ModelUnavailableReason: String, Codable, Hashable, Sendable {
    /// Este iPhone no tiene Apple Intelligence.
    case deviceNotEligible
    /// Apple Intelligence está apagado en Ajustes.
    case notEnabled
    /// El modelo se está descargando.
    case notReady
    /// El idioma del texto o del teléfono no lo soporta el modelo.
    case unsupportedLanguage
    /// Este sistema no tiene Foundation Models.
    case unsupported
}

// MARK: - Palabras

/// Unidades. Un plan en libras se guarda en kilos sin redondear (225 lb → 102.0582 kg), para que vuelva a verse como
/// 225 lb con libras elegidas (ver `WeightUnit` en CenitCore).
public enum Units {
    public static func kilos(fromPounds pounds: Double) -> Double { WeightUnit.pounds.kilograms(pounds) }
    /// Un peso que se puede cargar: ni negativo, ni infinito, ni un número absurdo del archivo.
    static func plausible(_ kilos: Double) -> Double? { (0...1000).contains(kilos) ? kilos : nil }
}

/// "6", "8-10", "8 a 10", "AMRAP", "5+", "30 s", "10 por lado".
enum RepsText {
    struct Parsed: Hashable {
        var min: Int?
        var max: Int?
        var amrap: Bool
        var seconds: Int?
        var perSide: Bool
    }

    static func parse(_ node: LineJSON?) -> Parsed? {
        guard let node, !node.isNull else { return nil }
        if case .number(let n) = node.value {
            guard n > 0, let whole = Int(imported: n) else { return nil }
            return Parsed(min: whole, max: whole, amrap: false, seconds: nil, perSide: false)
        }
        guard let text = node.string else { return nil }
        return parse(text)
    }

    static func parse(_ raw: String) -> Parsed? {
        var text = raw.lowercased().folding(options: .diacriticInsensitive, locale: nil).trimmingCharacters(in: .whitespaces)
        var perSide = false
        for mark in ["por lado", "cada lado", "c/lado", "c/l", "/lado", "per side", "each side", "each", "/side", "por pierna",
                     "por brazo", "per leg", "per arm"] where text.contains(mark) {
            perSide = true
            text = text.replacingOccurrences(of: mark, with: "")
        }
        text = text.trimmingCharacters(in: .whitespaces)
        if ["amrap", "max", "maximo", "maximas", "al fallo", "fallo", "failure", "to failure"].contains(text) {
            return Parsed(min: nil, max: nil, amrap: true, seconds: nil, perSide: perSide)
        }
        if let seconds = DurationText.seconds(text), text.contains(where: { $0.isLetter || $0 == ":" || $0 == "\"" }) {
            return Parsed(min: nil, max: nil, amrap: false, seconds: seconds, perSide: perSide)
        }
        if text.hasSuffix("+"), let n = Int(text.dropLast().trimmingCharacters(in: .whitespaces)) {
            return Parsed(min: n, max: n, amrap: true, seconds: nil, perSide: perSide)
        }
        for separator in ["-", "–", "—", " a ", " to ", "/", "~"] {
            let parts = text.components(separatedBy: separator).map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2, let a = Int(parts[0]), let b = Int(parts[1]), a > 0, b > 0 {
                return Parsed(min: min(a, b), max: max(a, b), amrap: false, seconds: nil, perSide: perSide)
            }
        }
        let digits = text.filter { !$0.isWhitespace && $0 != "x" && $0 != "×" }
        if let n = Int(digits), n > 0 { return Parsed(min: n, max: n, amrap: false, seconds: nil, perSide: perSide) }
        if let n = Int(text.prefix { $0.isNumber }), n > 0 { return Parsed(min: n, max: n, amrap: false, seconds: nil, perSide: perSide) }
        return nil
    }
}

/// "90", "90 s", "90 seg", "2 min", "2:00", "1.5 min", "1h 5m".
public enum DurationText {
    public static func seconds(_ raw: String) -> Int? {
        let text = raw.lowercased().trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !text.isEmpty else { return nil }
        if text.contains(":") {
            let parts = text.split(separator: ":").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            if parts.count == 2 { return parts[0] * 60 + parts[1] }
            if parts.count == 3 { return parts[0] * 3600 + parts[1] * 60 + parts[2] }
            return nil
        }
        // "1h 5m", "45m", "2 min", "90 s".
        var total = 0.0
        var found = false
        let scanner = Scanner(string: text)
        scanner.charactersToBeSkipped = .whitespaces
        while !scanner.isAtEnd {
            guard let value = scanner.scanDouble() else { break }
            let unit = scanner.scanCharacters(from: .letters) ?? ""
            found = true
            switch unit {
            case "h", "hr", "hrs", "hora", "horas", "hour", "hours": total += value * 3600
            case "m", "min", "mins", "minuto", "minutos", "minute", "minutes": total += value * 60
            case "", "s", "seg", "segs", "segundo", "segundos", "sec", "secs", "second", "seconds": total += value
            default: return nil
            }
            _ = scanner.scanCharacters(from: .punctuationCharacters)
        }
        guard found, total > 0 else { return nil }
        return Int(imported: total.rounded())
    }
}

/// Palabras del tipo de entrenamiento.
public enum TypeWords {
    static func fold(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { $0.isLetter }
    }

    public static func type(_ raw: String) -> ImportedTrainingType? {
        switch fold(raw) {
        case "empuje", "push", "empujar", "pecho", "chest": .empuje
        case "tiron", "pull", "jalon", "espalda", "back": .tiron
        case "pierna", "piernas", "leg", "legs", "lower", "inferior", "torsoinferior": .pierna
        case "full", "fullbody", "cuerpocompleto", "todo", "total", "completo", "upper", "torso", "superior": .full
        case "rapido", "rapida", "quick", "express", "corto", "short": .rapido
        default: nil
        }
    }

    /// Adivina por el nombre del día ("Empuje A", "Push day", "Pierna"). Se deja para confirmar.
    public static func guess(fromName name: String) -> ImportedTrainingType? {
        let words = name.lowercased().folding(options: .diacriticInsensitive, locale: nil)
            .components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        for word in words { if let type = type(word) { return type } }
        let folded = fold(name)
        if folded.contains("fullbody") || folded.contains("cuerpocompleto") { return .full }
        return nil
    }
}

/// Palabras del tipo de serie y del lado.
enum SetKindWords {
    static func kind(_ raw: String) -> SetKind? {
        let w = raw.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { $0.isLetter }
        switch w {
        case "calentamiento", "warmup", "aproximacion", "w": return .warmup
        case "normal", "trabajo", "work", "working", "efectiva", "n": return .normal
        case "fallo", "alfallo", "failure", "f": return .failure
        case "drop", "dropset", "descendente", "d": return .drop
        case "amrap": return .amrap
        case "restpause", "pausadescanso": return .restPause
        case "myoreps", "myo": return .myoReps
        case "cluster": return .cluster
        case "emom": return .emom
        case "unilateral", "porlado", "perside": return .unilateral
        case "tiempo", "portiempo", "timed", "time", "isometrico", "isometrica": return .timed
        default: return nil
        }
    }

    static func side(_ raw: String) -> SetSide? {
        switch raw.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter({ $0.isLetter }) {
        case "izquierda", "izquierdo", "izq", "left", "l": .left
        case "derecha", "derecho", "der", "right", "r": .right
        case "ambos", "cadalado", "both", "each", "alternado": .both
        default: nil
        }
    }
}

/// Palabras de la progresión.
enum ProgressionWords {
    static func kind(_ raw: String) -> DeclaredProgression.Kind? {
        let w = raw.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { $0.isLetter || $0.isNumber }
        if ["lineal", "linear", "lp"].contains(w) { return .linear }
        if ["doble", "double", "dobleprogresion", "doubleprogression", "doublе"].contains(w) { return .double }
        if ["porcentaje", "percentage", "percent", "531", "wendler", "porcentual"].contains(w) || w.hasPrefix("porcentaje") { return .percentage }
        if ["reserva", "rir", "rpe", "reserve", "autorregulada", "autoregulated"].contains(w) { return .reserve }
        return nil
    }
}
