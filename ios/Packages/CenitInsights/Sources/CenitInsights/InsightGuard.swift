import Foundation

/// La revisión de lo que escribe el modelo antes de mostrarlo. Si no pasa, se queda la plantilla.
///
/// - **No inventa números:** cada número del texto (un peso, unas reps, un %) tiene que estar en los datos que recibió o
///   en la plantilla. Así el modelo no puede "subir 3 kg" cuando la app decidió 2: nunca cambia pesos.
/// - Corto: una o dos frases (`maxSentenceLength`), notas de pocas palabras (`maxNoteLength`).
/// - Sustitutos: solo claves de la biblioteca que se le dio, sin repetir.
public enum InsightGuard {
    public static let maxSentenceLength = 260
    public static let maxNoteLength = 48

    /// El texto limpio si pasa; nil si no.
    public static func sentence(_ text: String?, allowedFrom sources: [String]) -> String? {
        guard let clean = cleaned(text), clean.count <= maxSentenceLength else { return nil }
        return numbersAreAllowed(clean, sources: sources) ? clean : nil
    }

    /// Las notas que pasan (cortas, sin números inventados y sin repetir).
    public static func notes(_ notes: [String]?, allowedFrom sources: [String], limit: Int) -> [String] {
        var seen = Set<String>()
        return Array((notes ?? []).compactMap { note -> String? in
            guard var clean = cleaned(note), clean.count <= maxNoteLength, numbersAreAllowed(clean, sources: sources) else { return nil }
            if clean.hasSuffix(".") { clean.removeLast() }
            return seen.insert(clean.lowercased()).inserted ? clean : nil
        }.prefix(limit))
    }

    /// Solo claves de `candidates`, en el orden del modelo y sin repetir.
    public static func alternatives(_ keys: [String]?, candidates: [AlternativeCandidate], limit: Int) -> [String] {
        let valid = Set(candidates.map(\.key))
        var seen = Set<String>()
        return Array((keys ?? []).filter { valid.contains($0) && seen.insert($0).inserted }.prefix(limit))
    }

    /// Los números de un texto, normalizados ("97,5" y "97.5" son el mismo; "+10" es "10").
    static func numbers(in text: String) -> Set<String> {
        var result = Set<String>()
        var current = ""
        func flush() {
            var token = current
            while let last = token.last, last == "." || last == "," { token.removeLast() }
            if !token.isEmpty { result.insert(normalize(token)) }
            current = ""
        }
        for character in text {
            if character.isASCII, character.isNumber {
                current.append(character)
            } else if (character == "." || character == ","), !current.isEmpty {
                current.append(character)
            } else {
                flush()
            }
        }
        flush()
        return result
    }

    /// "1,020" → "1020"; "97,5" → "97.5"; "34.0" → "34".
    static func normalize(_ token: String) -> String {
        var t = token
        // Separador de miles: un punto o una coma seguidos de exactamente tres cifras al final de un número más largo.
        let parts = t.split(whereSeparator: { $0 == "." || $0 == "," })
        if parts.count > 1, parts.dropFirst().allSatisfy({ $0.count == 3 }), parts.count > 2 || parts[0].count > 1 {
            t = parts.joined()
        } else {
            t = t.replacingOccurrences(of: ",", with: ".")
        }
        if let value = Double(t) { return value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX"))) }
        return t
    }

    static func numbersAreAllowed(_ text: String, sources: [String]) -> Bool {
        let allowed = sources.reduce(into: Set<String>()) { $0.formUnion(numbers(in: $1)) }
        return numbers(in: text).isSubset(of: allowed)
    }

    /// Sin espacios de más ni comillas alrededor. Nil si queda vacío.
    static func cleaned(_ text: String?) -> String? {
        guard var t = text?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        let quotes: Set<Character> = ["\"", "“", "”", "«", "»", "'"]
        while let first = t.first, quotes.contains(first) { t.removeFirst() }
        while let last = t.last, quotes.contains(last) { t.removeLast() }
        t = t.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? nil : t
    }
}
