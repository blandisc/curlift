import Foundation

/// Un ejercicio de la biblioteca, como valor (la app lo arma desde SwiftData).
public struct LibraryExercise: Hashable, Sendable, Identifiable {
    public var key: String
    public var name: String
    public var nameEN: String
    /// Cómo carga: `barbell`, `dumbbells`, `cable`, `machine` o `bodyweight` (el `LoadKind` de la app).
    public var load: String
    /// Palabras que lo describen sin ser su nombre (el músculo: "pecho", "chest"): solo para buscar, nunca para
    /// reconocer un ejercicio importado.
    public var tags: [String]

    public var id: String { key }

    public init(key: String, name: String, nameEN: String, load: String, tags: [String] = []) {
        self.key = key
        self.name = name
        self.nameEN = nameEN
        self.load = load
        self.tags = tags
    }
}

/// Qué se hizo con un nombre escrito.
public enum ExerciseMatch: Hashable, Sendable {
    /// Nombre exacto o sinónimo: se toma sin preguntar.
    case recognized(key: String)
    /// Se parece: "¿Es este?".
    case confirm(key: String, score: Double)
    /// No está en la biblioteca: se crea con un toque.
    case new

    public var key: String? {
        switch self {
        case .recognized(let key), .confirm(let key, _): key
        case .new: nil
        }
    }
}

/// Empata nombres de ejercicio con la biblioteca, en español e inglés: nombre exacto, luego sinónimos y luego parecido. Si
/// no hay empate claro, pregunta.
///
/// Se normaliza sin acentos ni mayúsculas, con el equipo en una sola palabra (mancuernas, DB y dumbbells son lo mismo),
/// sin palabras vacías ("con", "de", "the") y sin plurales simples. El equipo entre paréntesis de Strong y Hevy
/// ("Bench Press (Barbell)") cuenta como una palabra más; si choca con el equipo del ejercicio, se pregunta.
public struct ExerciseMatcher: Sendable {
    public let library: [LibraryExercise]
    /// Nombre normalizado → clave (nombres, nombre + equipo y sinónimos).
    private let exact: [String: String]
    private let entries: [(key: String, tokens: [String], text: String)]
    /// Clave → las palabras de sus `tags` (el músculo), para buscar "press de pecho".
    private let tagTokens: [String: [String]]

    /// Desde aquí se pregunta; por debajo es nuevo.
    public static let confirmThreshold = 0.62

    public init(library: [LibraryExercise], aliases: [String: [String]] = ExerciseAliases.all) {
        self.library = library
        var exact: [String: String] = [:]
        var entries: [(String, [String], String)] = []
        for item in library {
            let equipment = Self.equipmentWord(load: item.load)
            var names = [item.name, item.nameEN] + (aliases[item.key] ?? [])
            if let equipment { names += [item.name + " " + equipment, item.nameEN + " " + equipment] }
            for name in names where !name.isEmpty {
                let normalized = Self.normalize(name)
                guard !normalized.isEmpty else { continue }
                if exact[normalized] == nil { exact[normalized] = item.key }
                // El orden de las palabras no importa para el exacto ("press banca" = "banca press").
                let sorted = Self.tokens(name).sorted().joined(separator: " ")
                if exact[sorted] == nil { exact[sorted] = item.key }
                entries.append((item.key, Self.tokens(name), normalized))
            }
        }
        self.exact = exact
        self.entries = entries
        tagTokens = Dictionary(library.map { ($0.key, $0.tags.flatMap(Self.tokens)) }, uniquingKeysWith: { a, _ in a })
    }

    public func match(_ written: String) -> ExerciseMatch {
        let normalized = Self.normalize(written)
        guard !normalized.isEmpty else { return .new }
        let bare = Self.normalize(Self.removingParentheses(written))
        let hint = Self.parenthesisEquipment(written)

        for candidate in [normalized, Self.tokens(written).sorted().joined(separator: " ")] {
            if let key = exact[candidate] { return .recognized(key: key) }
        }
        if !bare.isEmpty, bare != normalized {
            for candidate in [bare, Self.tokens(Self.removingParentheses(written)).sorted().joined(separator: " ")] {
                if let key = exact[candidate] {
                    // "Bench Press (Dumbbell)" no es el press banca con barra: se pregunta.
                    if let hint, let item = library.first(where: { $0.key == key }), let load = Self.equipmentWord(load: item.load),
                       load != hint {
                        return .confirm(key: key, score: 0.8)
                    }
                    return .recognized(key: key)
                }
            }
        }
        // Parecido.
        let writtenTokens = Self.tokens(written)
        var best: (key: String, score: Double)?
        for entry in entries {
            let score = Self.similarity(writtenTokens, normalized, entry.tokens, entry.text)
            if score > (best?.score ?? 0) { best = (entry.key, score) }
        }
        if let best, best.score >= Self.confirmThreshold { return .confirm(key: best.key, score: best.score) }
        return .new
    }

    // MARK: Buscar mientras se escribe

    /// Desde aquí un parecido cuenta como resultado al buscar (lo mismo que para preguntar "¿Es este?" al importar).
    public static let searchThreshold = 0.62

    /// Busca mientras se escribe (Biblioteca): en español, inglés y sinónimos, sin acentos, con erratas y con la
    /// última palabra a medias ("press inc"). Devuelve las claves de mejor a peor, sin repetir.
    public func search(_ query: String, limit: Int? = nil) -> [String] {
        let queryTokens = Self.tokens(query)
        let normalized = queryTokens.joined(separator: " ")
        guard !normalized.isEmpty else { return [] }
        var best: [String: Double] = [:]
        var length: [String: Int] = [:]
        for entry in entries {
            var score = Self.searchScore(queryTokens, normalized, entry.tokens, entry.text)
            // "press de pecho": cada palabra está en el nombre o en el músculo. Va debajo de lo que está en el nombre.
            if score < Self.tagScore, let tags = tagTokens[entry.key], !tags.isEmpty,
               Self.prefixesAll(queryTokens, in: entry.tokens + tags) {
                score = Self.tagScore - 0.01 * Double(max(0, entry.tokens.count - queryTokens.count))
            }
            guard score >= Self.searchThreshold else { continue }
            if score > (best[entry.key] ?? 0) { best[entry.key] = score }
            length[entry.key] = min(length[entry.key] ?? .max, entry.text.count)
        }
        // Empate: gana el nombre más corto ("Press inclinado" antes que "Press inclinado con barra"); después, el orden de
        // la biblioteca y, al final, la llave, para que el resultado no dependa del orden en que llegan los ejercicios.
        let order = Dictionary(library.enumerated().map { ($1.key, $0) }, uniquingKeysWith: { a, _ in a })
        let ranked = best.sorted { a, b in
            if abs(a.value - b.value) > 1e-9 { return a.value > b.value }
            let la = length[a.key] ?? .max, lb = length[b.key] ?? .max
            if la != lb { return la < lb }
            let oa = order[a.key] ?? .max, ob = order[b.key] ?? .max
            if oa != ob { return oa < ob }
            return a.key < b.key
        }.map(\.key)
        return limit.map { Array(ranked.prefix($0)) } ?? ranked
    }

    /// Lo que vale encontrar todas las palabras entre el nombre y el músculo (abajo de 0.9, lo que está todo en el nombre).
    static let tagScore = 0.8

    /// Cada palabra escrita empieza una palabra distinta de `tokens` (la última puede ir a medias).
    static func prefixesAll(_ query: [String], in tokens: [String]) -> Bool {
        var used = Set<Int>()
        return query.allSatisfy { word in
            guard let i = tokens.indices.first(where: { !used.contains($0) && (tokens[$0] == word || tokens[$0].hasPrefix(word)) })
            else { return false }
            used.insert(i)
            return true
        }
    }

    /// 1 si es el nombre exacto; 0.97 si el nombre empieza con lo escrito; 0.9 si cada palabra escrita empieza una palabra del nombre (la última,
    /// a medias); si no, el parecido de `similarity`.
    static func searchScore(_ query: [String], _ queryText: String, _ tokens: [String], _ text: String) -> Double {
        if text == queryText { return 1 }
        if text.hasPrefix(queryText) { return 0.97 }
        if prefixesAll(query, in: tokens) { return 0.9 - 0.01 * Double(max(0, tokens.count - query.count)) }
        return similarity(query, queryText, tokens, text)
    }

    // MARK: Normalizar

    static let stopwords: Set<String> = ["con", "de", "del", "en", "la", "el", "los", "las", "a", "al", "y", "e", "por",
                                         "the", "with", "on", "of", "and", "an", "c"]

    /// Equipo en una sola palabra.
    static let equipmentSynonyms: [String: String] = [
        "mancuerna": "dumbbell", "mancuernas": "dumbbell", "db": "dumbbell", "dumbbell": "dumbbell", "dumbbells": "dumbbell",
        "barra": "barbell", "bb": "barbell", "barbell": "barbell",
        "polea": "cable", "cable": "cable", "cables": "cable", "poleas": "cable",
        "maquina": "machine", "machine": "machine", "maquinas": "machine", "smith": "smith",
        "kettlebell": "kettlebell", "pesa": "kettlebell", "rusa": "kettlebell",
        "banda": "band", "liga": "band", "band": "band",
    ]

    static func equipmentWord(load: String) -> String? {
        switch load {
        case "barbell": "barbell"
        case "dumbbells": "dumbbell"
        case "cable": "cable"
        case "machine": "machine"
        default: nil
        }
    }

    static func fold(_ text: String) -> String {
        text.lowercased().folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Las palabras que cuentan.
    static func tokens(_ text: String) -> [String] {
        let folded = fold(text)
        // El ergómetro («máquina de remo») y «remo en máquina» de fuerza solo se distinguen
        // antes de quitar las preposiciones y reordenar las palabras.
        if folded.split(whereSeparator: { $0.isWhitespace }) == ["maquina", "de", "remo"] {
            return ["rowing", "machine"]
        }
        return folded
            .replacingOccurrences(of: "pull up", with: "pullup").replacingOccurrences(of: "pull-up", with: "pullup")
            .replacingOccurrences(of: "push up", with: "pushup").replacingOccurrences(of: "push-up", with: "pushup")
            .replacingOccurrences(of: "chin up", with: "chinup").replacingOccurrences(of: "chin-up", with: "chinup")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty && !stopwords.contains($0) }
            .map { equipmentSynonyms[$0] ?? singular($0) }
    }

    /// "press banca", "bench press barbell".
    public static func normalize(_ text: String) -> String { tokens(text).joined(separator: " ") }

    static func singular(_ word: String) -> String {
        guard word.count > 3 else { return word }
        if word.hasSuffix("es"), word.count > 5, !word.hasSuffix("ses") { return String(word.dropLast(2)) }
        if word.hasSuffix("s"), !word.hasSuffix("ss") { return String(word.dropLast()) }
        return word
    }

    static func removingParentheses(_ text: String) -> String {
        var result = ""
        var depth = 0
        for c in text {
            if c == "(" { depth += 1; continue }
            if c == ")" { depth = max(0, depth - 1); continue }
            if depth == 0 { result.append(c) }
        }
        return result
    }

    /// El equipo entre paréntesis ("(Barbell)", "(Cable - Straight Bar)").
    static func parenthesisEquipment(_ text: String) -> String? {
        guard let open = text.firstIndex(of: "("), let close = text[open...].firstIndex(of: ")") else { return nil }
        let inside = tokens(String(text[text.index(after: open)..<close]))
        return inside.first { ["dumbbell", "barbell", "cable", "machine"].contains($0) }
    }

    // MARK: Parecido

    /// Mezcla de palabras compartidas (con erratas de una letra) y bigramas de letras. De 0 a 1.
    static func similarity(_ a: [String], _ aText: String, _ b: [String], _ bText: String) -> Double {
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        var matched = 0.0
        var used = Set<Int>()
        for word in a {
            if let i = b.indices.first(where: { !used.contains($0) && b[$0] == word }) { used.insert(i); matched += 1; continue }
            if let i = b.indices.first(where: { !used.contains($0) && closeEnough(word, b[$0]) }) { used.insert(i); matched += 0.8 }
        }
        let tokenScore = 2 * matched / Double(a.count + b.count)
        let bigramScore = dice(aText.replacingOccurrences(of: " ", with: ""), bText.replacingOccurrences(of: " ", with: ""))
        return 0.6 * tokenScore + 0.4 * bigramScore
    }

    static func closeEnough(_ a: String, _ b: String) -> Bool {
        if a.count >= 4, b.count >= 4, a.hasPrefix(b) || b.hasPrefix(a) { return true }
        let limit = max(a.count, b.count) >= 6 ? 2 : 1
        return levenshtein(a, b) <= limit && min(a.count, b.count) >= 4
    }

    static func levenshtein(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }

    static func dice(_ a: String, _ b: String) -> Double {
        func bigrams(_ s: String) -> [String] {
            let c = Array(s)
            guard c.count > 1 else { return [s] }
            return (0..<(c.count - 1)).map { String(c[$0...$0 + 1]) }
        }
        let x = bigrams(a)
        var y = bigrams(b)
        guard !x.isEmpty, !y.isEmpty else { return 0 }
        var hits = 0
        for g in x { if let i = y.firstIndex(of: g) { hits += 1; y.remove(at: i) } }
        return 2 * Double(hits) / Double(x.count + bigrams(b).count)
    }
}

/// Sinónimos de la biblioteca, en español e inglés, y los nombres que exportan Strong y Hevy.
/// Las claves son las de la biblioteca (`Exercise.key`): los sembrados (`seeded`) y la biblioteca ampliada (`catalog`).
public enum ExerciseAliases {
    public static let all: [String: [String]] = seeded.merging(catalog) { a, b in a + b }

    /// Los de los ejercicios sembrados (`Seed.Catalog` de la app).
    static let seeded: [String: [String]] = [
        "bench-press": ["press de banca", "press banca plano", "press plano", "press de pecho con barra", "banca", "bench",
                        "barbell bench press", "flat bench press", "bench press (barbell)", "press banca con barra"],
        "incline-db-press": ["press inclinado con mancuernas", "press inclinado mancuernas", "incline dumbbell press",
                             "incline bench press (dumbbell)", "press de banca inclinado con mancuernas", "incline db press"],
        "lateral-raise": ["elevaciones laterales con mancuernas", "elevación lateral", "laterales", "vuelos laterales",
                          "lateral raise (dumbbell)", "dumbbell lateral raise", "side lateral raise", "lateral raises"],
        "face-pull": ["face pulls", "jalón a la cara", "face pull (cable)", "tirón a la cara"],
        "dips": ["fondos en paralelas", "fondos con lastre", "dip", "triceps dip", "weighted dips", "paralelas"],
        "triceps-pushdown": ["extensión de tríceps en polea alta", "jalón de tríceps", "pushdown", "tricep pushdown",
                             "triceps pushdown (cable - straight bar)", "triceps pushdown (cable)", "cable pushdown",
                             "empuje de tríceps en polea"],
        "pull-up": ["dominada", "dominadas con lastre", "pullup", "pull up", "weighted pull up", "pull up (weighted)",
                    "dominadas pronas"],
        "barbell-row": ["remo con barra inclinado", "remo inclinado con barra", "bent over row", "bent over row (barbell)",
                        "barbell bent over row"],
        "lat-pulldown": ["jalón al pecho en polea", "jalón dorsal", "jalón", "lat pulldown (cable)", "pulldown",
                         "jalón al frente", "polea al pecho", "jalón con agarre abierto", "jalón abierto",
                         "jalón al pecho agarre abierto", "jalón con agarre ancho", "wide grip lat pulldown",
                         "lat pulldown - wide grip (cable)", "wide grip pulldown"],
        "hammer-curl": ["curl de martillo", "curl martillo con mancuernas", "hammer curl (dumbbell)", "hammer curls"],
        "squat": ["sentadilla con barra", "sentadilla trasera", "back squat", "squat (barbell)", "barbell squat",
                  "sentadilla libre"],
        "bulgarian-split-squat": ["sentadilla búlgara", "zancada búlgara", "split squat búlgaro", "bulgarian split squat (dumbbell)",
                                  "bulgarian squat"],
        "leg-press": ["prensa de piernas", "prensa inclinada", "leg press (machine)", "prensa 45"],
        "hack-squat": ["hack", "sentadilla hack en máquina", "hack squat (machine)"],
        "leg-curl": ["curl femoral acostado", "curl de femoral", "femoral acostado", "lying leg curl", "lying leg curl (machine)",
                     "leg curl (machine)", "hamstring curl"],
        "seated-leg-curl": ["femoral sentado", "seated leg curl (machine)", "curl femoral en máquina sentado"],
        "calf-raise": ["pantorrillas", "elevación de talones", "gemelos", "chamorros", "calf raises", "standing calf raise",
                       "standing calf raise (machine)", "calf raise (machine)"],
        "deadlift": ["peso muerto convencional", "peso muerto con barra", "deadlift (barbell)", "conventional deadlift",
                     "barbell deadlift"],
        "overhead-press": ["press de hombro con barra", "press militar con barra", "press sobre la cabeza", "ohp", "military press",
                           "overhead press (barbell)", "shoulder press (barbell)", "strict press"],
        "lunge": ["zancada", "desplantes", "lunges", "lunge (dumbbell)", "dumbbell lunge"],
        "db-row": ["remo con mancuerna a una mano", "remo a una mano", "one arm dumbbell row", "dumbbell row",
                   "bent over one arm row (dumbbell)", "single arm row"],
        "plank": ["plancha abdominal", "plancha frontal", "front plank", "plank (bodyweight)"],
        "incline-machine-press": ["press inclinado máquina", "incline chest press (machine)", "incline machine chest press"],
        "incline-barbell-press": ["press inclinado barra", "incline bench press (barbell)", "incline bench press",
                                  "press de banca inclinado"],
        "low-cable-fly": ["cruce de poleas bajo", "low to high cable fly", "cable fly (low)"],
        "cable-fly": ["aperturas con cable", "cruce de poleas", "cable crossover", "cable fly", "cable chest fly"],
        "feet-elevated-push-up": ["lagartijas con pies elevados", "flexiones declinadas", "decline push up",
                                  "feet elevated push ups"],
        "db-shoulder-press": ["press de hombro con mancuernas", "press militar mancuernas", "shoulder press (dumbbell)",
                              "dumbbell shoulder press", "seated dumbbell press"],
        "overhead-triceps-extension": ["extensión de tríceps por encima de la cabeza", "extensión francesa en polea",
                                       "overhead cable triceps extension", "overhead extension"],
        "machine-row": ["remo sentado en máquina", "remo en máquina sentado", "seated row (machine)", "machine row"],
        "barbell-curl": ["curl de bíceps con barra", "curl con barra recta", "bicep curl (barbell)", "barbell curl",
                         "biceps curl (barbell)"],
    ]
}
