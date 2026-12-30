import Foundation
import CenitCore

/// Las apps de las que se lee el CSV.
public enum CSVApp: String, Codable, CaseIterable, Sendable {
    /// Strong: Perfil → Ajustes → "Exportar datos". Una fila por serie.
    /// Columnas: `Date, Workout Name, Duration, Exercise Name, Set Order, Weight, Reps, Distance, Seconds, Notes,
    /// Workout Notes, RPE` (las versiones viejas traen `Weight Unit`; `Set Order` es el número, `W` calentamiento,
    /// `D` drop, `F` al fallo o `Rest Timer`, que se ignora). Separador `,` o `;`.
    case strong
    /// Hevy: Perfil → Ajustes → "Exportar e importar datos" → "Exportar entrenamientos". Una fila por serie.
    /// Columnas: `title, start_time, end_time, description, exercise_title, superset_id, exercise_notes, set_index,
    /// set_type, weight_kg (o weight_lbs), reps, distance_km, duration_seconds, rpe`; `set_type` es `normal`,
    /// `warmup`, `failure` o `dropset`.
    case hevy

    public var displayName: String {
        switch self {
        case .strong: "Strong"
        case .hevy: "Hevy"
        }
    }
}

/// Resumen de lo que trae un archivo: "214 sesiones · 38 ejercicios · desde marzo de 2024".
public struct CSVSummary: Hashable, Sendable {
    public var app: CSVApp
    public var workouts: Int
    public var exercises: Int
    public var firstDate: Date?
    public var routines: Int
}

/// Lee el CSV de Strong o Hevy: el historial (cada sesión con sus series) y las rutinas (la última vez de cada nombre
/// de entrenamiento, con sus ejercicios y series). Toda serie lleva `RepSource.imported`.
public enum CSVImport {
    /// Reconoce la app por las columnas.
    public static func detect(_ text: String) -> CSVApp? {
        guard let header = CSVTable(text: text)?.header else { return nil }
        let folded = Set(header.map(fold))
        if folded.contains("exercisetitle"), folded.contains("settype") || folded.contains("setindex") { return .hevy }
        if folded.contains("exercisename"), folded.contains("setorder") || folded.contains("workoutname") { return .strong }
        return nil
    }

    /// - Parameter unitIsPounds: unidad del archivo para pesos sin unidad explícita. Nil pide confirmarla.
    /// - Parameter library: para saber qué ejercicios van con el peso del cuerpo. Solo en esos un peso negativo es ayuda;
    ///   sin la biblioteca, en los que se llaman "asistido".
    public static func read(_ text: String, unitIsPounds: Bool? = false, library: [LibraryExercise] = []) throws(PlanReadError) -> ImportedPlan {
        guard let app = detect(text), let table = CSVTable(text: text) else { throw .unknownCSV }
        let (workouts, issues) = switch app {
        case .strong: try strong(table, unitIsPounds: unitIsPounds, library: library)
        case .hevy: hevy(table)
        }
        let routines = routinesFromHistory(workouts)
        let name = app.displayName
        return ImportedPlan(name: name, origin: .csv(app), routines: routines, history: workouts.sorted { $0.startedAt < $1.startedAt },
                            issues: issues)
    }

    public static func summary(of plan: ImportedPlan) -> CSVSummary? {
        guard case .csv(let app) = plan.origin else { return nil }
        let names = Set(plan.history.flatMap { $0.exercises.map { ExerciseMatcher.normalize($0.name) } })
        return CSVSummary(app: app, workouts: plan.history.count, exercises: names.count, firstDate: plan.history.map(\.startedAt).min(),
                          routines: plan.routines.count)
    }

    static func fold(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { $0.isLetter || $0.isNumber }
    }

    // MARK: Strong

    static func strong(_ table: CSVTable, unitIsPounds: Bool?, library: [LibraryExercise]) throws(PlanReadError) -> ([ImportedWorkout], [ImportIssue]) {
        let col = table.columns(fold)
        var issues: [ImportIssue] = []
        guard let date = col["date"], let exercise = col["exercisename"] else { return ([], [ImportIssue(.unknownColumns, severity: .error)]) }
        let workoutName = col["workoutname"], duration = col["duration"], order = col["setorder"], weight = col["weight"],
            reps = col["reps"], seconds = col["seconds"], notes = col["notes"], workoutNotes = col["workoutnotes"], rpe = col["rpe"],
            unit = col["weightunit"]
        var builder = HistoryBuilder()
        var help = AssistanceRule(library: library)
        for (n, row) in table.rows.enumerated() {
            let line = n + 2
            guard let when = DateText.parse(row[safe: date]) else {
                if !row.allSatisfy({ $0.isEmpty }) { issues.append(ImportIssue(.unreadableRow, severity: .warning, line: line)) }
                continue
            }
            let orderText = row[safe: order ?? -1].trimmingCharacters(in: .whitespaces)
            if fold(orderText).hasPrefix("rest") { continue }
            var kind: SetKind = .normal
            switch orderText.uppercased() {
            case "W": kind = .warmup
            case "D": kind = .drop
            case "F": kind = .failure
            default: break
            }
            var kilos = Double(row[safe: weight ?? -1].replacingOccurrences(of: ",", with: "."))
            if let value = kilos, value.isFinite, value != 0 {
                let pounds: Bool
                switch fold(row[safe: unit ?? -1]) {
                case "lb", "lbs", "pound", "pounds", "libra", "libras": pounds = true
                case "kg", "kgs", "kilogram", "kilograms", "kilo", "kilos", "kilogramo", "kilogramos": pounds = false
                default:
                    guard let unitIsPounds else { throw .missingWeightUnit }
                    pounds = unitIsPounds
                }
                if pounds { kilos = Units.kilos(fromPounds: value) }
            }
            let repCount = Double(row[safe: reps ?? -1]).flatMap(Int.init(imported:))
            let secs = Double(row[safe: seconds ?? -1]).flatMap(Int.init(imported:)).flatMap { $0 > 0 ? $0 : nil }
            if secs != nil, (repCount ?? 0) == 0 { kind = .timed }
            // En negativo es la ayuda de la máquina: así la exporta la app. Leída como 0, la sesión no se reconocía y se duplicaba.
            // En una sentadilla, un negativo sigue siendo un dato malo.
            let load = kilos.flatMap { value -> Double? in
                guard value != 0, Units.plausible(abs(value)) != nil else { return nil }
                return value > 0 || help.accepts(row[safe: exercise]) ? value : nil
            }
            let set = ImportedSet(kind: kind, reps: kind == .timed ? nil : repCount, weight: load,
                                  seconds: secs, rpe: Double(row[safe: rpe ?? -1]).flatMap { (0...10).contains($0) ? $0 : nil })
            builder.add(set, workout: row[safe: workoutName ?? -1], startedAt: when,
                        duration: DurationText.seconds(row[safe: duration ?? -1]).map(TimeInterval.init),
                        workoutNote: row[safe: workoutNotes ?? -1], exercise: row[safe: exercise], superset: nil,
                        exerciseNote: row[safe: notes ?? -1])
        }
        return (builder.workouts, issues)
    }

    /// En qué ejercicios un peso negativo es ayuda: los que van con el peso del cuerpo.
    struct AssistanceRule {
        let library: [LibraryExercise]
        private var known: [String: Bool] = [:]
        private var matcher: ExerciseMatcher?

        init(library: [LibraryExercise]) { self.library = library }

        mutating func accepts(_ name: String) -> Bool {
            if let answer = known[name] { return answer }
            let folded = CSVImport.fold(name)
            var answer = folded.contains("asistid") || folded.contains("assisted")
            if !library.isEmpty {
                let matcher = self.matcher ?? ExerciseMatcher(library: library)
                self.matcher = matcher
                if case .recognized(let key) = matcher.match(name) {
                    answer = library.first { $0.key == key }?.load == "bodyweight"
                }
            }
            known[name] = answer
            return answer
        }
    }

    // MARK: Hevy

    static func hevy(_ table: CSVTable) -> ([ImportedWorkout], [ImportIssue]) {
        let col = table.columns(fold)
        var issues: [ImportIssue] = []
        guard let start = col["starttime"], let exercise = col["exercisetitle"] else { return ([], [ImportIssue(.unknownColumns, severity: .error)]) }
        let title = col["title"], end = col["endtime"], description = col["description"], superset = col["supersetid"],
            notes = col["exercisenotes"], type = col["settype"], weightKg = col["weightkg"], weightLb = col["weightlbs"] ?? col["weightlb"],
            reps = col["reps"], duration = col["durationseconds"], rpe = col["rpe"]
        var builder = HistoryBuilder()
        for (n, row) in table.rows.enumerated() {
            let line = n + 2
            guard let when = DateText.parse(row[safe: start]) else {
                if !row.allSatisfy({ $0.isEmpty }) { issues.append(ImportIssue(.unreadableRow, severity: .warning, line: line)) }
                continue
            }
            var kind: SetKind = switch fold(row[safe: type ?? -1]) {
            case "warmup": .warmup
            case "failure": .failure
            case "dropset", "drop": .drop
            default: .normal
            }
            var kilos = Double(row[safe: weightKg ?? -1])
            if kilos == nil, let pounds = Double(row[safe: weightLb ?? -1]) { kilos = Units.kilos(fromPounds: pounds) }
            let repCount = Double(row[safe: reps ?? -1]).flatMap(Int.init(imported:))
            let secs = Double(row[safe: duration ?? -1]).flatMap(Int.init(imported:)).flatMap { $0 > 0 ? $0 : nil }
            if secs != nil, (repCount ?? 0) == 0 { kind = .timed }
            let ended = DateText.parse(row[safe: end ?? -1])
            let set = ImportedSet(kind: kind, reps: kind == .timed ? nil : repCount, weight: kilos.flatMap(Units.plausible).flatMap { $0 > 0 ? $0 : nil },
                                  seconds: secs, rpe: Double(row[safe: rpe ?? -1]).flatMap { (0...10).contains($0) ? $0 : nil })
            builder.add(set, workout: row[safe: title ?? -1], startedAt: when, duration: ended.map { $0.timeIntervalSince(when) },
                        workoutNote: row[safe: description ?? -1], exercise: row[safe: exercise],
                        superset: Int(row[safe: superset ?? -1]), exerciseNote: row[safe: notes ?? -1])
        }
        return (builder.workouts, issues)
    }

    // MARK: Rutinas

    /// Una rutina por nombre de entrenamiento: la última vez que se hizo, con sus ejercicios y series en orden.
    /// El tipo se adivina por el nombre (o por los ejercicios) y se deja para confirmar.
    static func routinesFromHistory(_ workouts: [ImportedWorkout]) -> [ImportedRoutine] {
        var latest: [String: ImportedWorkout] = [:]
        var order: [String] = []
        for workout in workouts.sorted(by: { $0.startedAt < $1.startedAt }) {
            let key = fold(workout.name)
            guard !key.isEmpty else { continue }
            if latest[key] == nil { order.append(key) }
            latest[key] = workout
        }
        return order.compactMap { key in
            guard let workout = latest[key] else { return nil }
            let exercises = workout.exercises.map { ex in
                let working = ex.sets.filter { $0.kind.isWorking }.compactMap(\.reps)
                let range: RepRange? = {
                    guard let min = working.min(), let max = working.max(), max > min else { return nil }
                    return RepRange(min: min, max: max)
                }()
                return ImportedExercise(name: ex.name, sets: ex.sets, repRange: range, supersetGroup: ex.supersetGroup, note: ex.note)
            }
            let type = TypeWords.guess(fromName: workout.name) ?? .full
            return ImportedRoutine(name: workout.name, type: type, typeNeedsConfirmation: true, exercises: exercises)
        }
    }

    /// Junta filas en sesiones (por nombre y hora de inicio) y ejercicios (seguidos con el mismo nombre).
    struct HistoryBuilder {
        var workouts: [ImportedWorkout] = []
        private var index: [String: Int] = [:]

        mutating func add(_ set: ImportedSet, workout name: String, startedAt: Date, duration: TimeInterval?, workoutNote: String,
                          exercise: String, superset: Int?, exerciseNote: String) {
            let key = "\(startedAt.timeIntervalSince1970)|\(name)"
            let w: Int
            if let found = index[key] { w = found } else {
                w = workouts.count
                index[key] = w
                workouts.append(ImportedWorkout(name: name, startedAt: startedAt, duration: duration,
                                                note: workoutNote.isEmpty ? nil : workoutNote, exercises: []))
            }
            let trimmed = exercise.trimmingCharacters(in: .whitespaces)
            if let last = workouts[w].exercises.indices.last, workouts[w].exercises[last].name == trimmed {
                workouts[w].exercises[last].sets.append(set)
                if workouts[w].exercises[last].note == nil, !exerciseNote.isEmpty { workouts[w].exercises[last].note = exerciseNote }
            } else {
                workouts[w].exercises.append(.init(name: trimmed, sets: [set], supersetGroup: superset,
                                                   note: exerciseNote.isEmpty ? nil : exerciseNote))
            }
        }
    }
}

// MARK: - CSV

/// Un CSV (RFC 4180: comillas, comillas dobles y saltos de línea dentro de un campo). Separador `,` o `;`.
struct CSVTable {
    var header: [String]
    var rows: [[String]]

    init?(text: String) {
        var cleaned = text
        if cleaned.hasPrefix("\u{FEFF}") { cleaned.removeFirst() }
        let firstLine = cleaned.prefix { !$0.isNewline }
        let separator: Character = firstLine.filter { $0 == ";" }.count > firstLine.filter { $0 == "," }.count ? ";" : ","
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var quoted = false
        var iterator = Array(cleaned)
        iterator.append("\n")
        var i = 0
        while i < iterator.count {
            let c = iterator[i]
            if quoted {
                if c == "\"" {
                    if i + 1 < iterator.count, iterator[i + 1] == "\"" { field.append("\""); i += 1 } else { quoted = false }
                } else { field.append(c) }
            } else if c == "\"" {
                quoted = true
            } else if c == separator {
                record.append(field); field = ""
            } else if c.isNewline {
                record.append(field); field = ""
                if !(record.count == 1 && record[0].isEmpty) { records.append(record) }
                record = []
            } else {
                field.append(c)
            }
            i += 1
        }
        guard let header = records.first, header.count > 1 else { return nil }
        self.header = header.map { $0.trimmingCharacters(in: .whitespaces) }
        rows = Array(records.dropFirst())
    }

    /// Nombre de columna normalizado → índice.
    func columns(_ fold: (String) -> String) -> [String: Int] {
        var result: [String: Int] = [:]
        for (i, name) in header.enumerated() where result[fold(name)] == nil { result[fold(name)] = i }
        return result
    }
}

extension Array where Element == String {
    subscript(safe index: Int) -> String {
        indices.contains(index) ? self[index].trimmingCharacters(in: .whitespaces) : ""
    }
}

/// Fechas de los CSV: Strong ("2024-03-05 18:03:22") y Hevy ("5 Mar 2024, 18:03", y la forma ISO de versiones nuevas).
enum DateText {
    private static let formatters: [DateFormatter] = [
        "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ssZ", "yyyy-MM-dd'T'HH:mm:ss", "d MMM yyyy, HH:mm",
        "d MMM yyyy HH:mm", "MMM d, yyyy, h:mm a", "MMM d, yyyy h:mm a", "dd/MM/yyyy HH:mm", "yyyy-MM-dd",
    ].map { format in
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = format
        return formatter
    }
    private static let lock = NSLock()

    static func parse(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        for formatter in formatters { if let date = formatter.date(from: trimmed) { return date } }
        return nil
    }
}
