import Foundation

/// Un valor JSON con la línea donde empieza, para dar errores por línea.
///
/// El lector es tolerante con lo que suelen escribir los LLM: comillas tipográficas (“ ”), comas de más antes de
/// `}` o `]`, comentarios `//` y `/* */`, y claves sin comillas. Lo demás es JSON estricto.
public struct LineJSON: Hashable, Sendable {
    public indirect enum Value: Hashable, Sendable {
        case object([(key: String, value: LineJSON)])
        case array([LineJSON])
        case string(String)
        case number(Double)
        case bool(Bool)
        case null

        public static func == (lhs: Value, rhs: Value) -> Bool {
            switch (lhs, rhs) {
            case (.object(let a), .object(let b)): a.count == b.count && zip(a, b).allSatisfy { $0.key == $1.key && $0.value == $1.value }
            case (.array(let a), .array(let b)): a == b
            case (.string(let a), .string(let b)): a == b
            case (.number(let a), .number(let b)): a == b
            case (.bool(let a), .bool(let b)): a == b
            case (.null, .null): true
            default: false
            }
        }

        public func hash(into hasher: inout Hasher) {
            switch self {
            case .object(let pairs): for pair in pairs { hasher.combine(pair.key); hasher.combine(pair.value) }
            case .array(let items): hasher.combine(items)
            case .string(let s): hasher.combine(s)
            case .number(let n): hasher.combine(n)
            case .bool(let b): hasher.combine(b)
            case .null: hasher.combine(0)
            }
        }
    }

    public var value: Value
    /// Línea dentro del texto completo (desde 1).
    public var line: Int

    public init(_ value: Value, line: Int) {
        self.value = value
        self.line = line
    }

    // MARK: Acceso

    /// El campo con cualquiera de estos nombres (sin importar mayúsculas, acentos ni `_`/`-`/espacios).
    public subscript(_ names: String...) -> LineJSON? { field(names) }

    public func field(_ names: [String]) -> LineJSON? {
        guard case .object(let pairs) = value else { return nil }
        let wanted = Set(names.map(Self.fold))
        return pairs.first { wanted.contains(Self.fold($0.key)) }?.value
    }

    static func fold(_ key: String) -> String {
        key.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .filter { $0.isLetter || $0.isNumber }
    }

    public var string: String? {
        switch value {
        case .string(let s): s
        case .number(let n): n.rounded() == n ? Int(imported: n).map { String($0) } ?? String(n) : String(n)
        case .bool(let b): String(b)
        default: nil
        }
    }

    /// Un número, también si viene como texto ("100", "100 kg", "2,5").
    public var number: Double? {
        switch value {
        case .number(let n): return n
        case .string(let s): return Self.leadingNumber(s)
        default: return nil
        }
    }

    /// El texto termina en libras ("225 lb", "225 lbs", "225 libras").
    var saysPounds: Bool {
        guard case .string(let text) = value else { return false }
        let unit = text.lowercased().filter(\.isLetter)
        return ["lb", "lbs", "libra", "libras", "pound", "pounds"].contains(unit)
    }

    public var array: [LineJSON]? {
        if case .array(let items) = value { return items }
        return nil
    }

    public var isNull: Bool {
        if case .null = value { return true }
        if case .string(let s) = value { return s.trimmingCharacters(in: .whitespaces).isEmpty }
        return false
    }

    public var isObject: Bool {
        if case .object = value { return true }
        return false
    }

    static func leadingNumber(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let prefix = trimmed.prefix { $0.isNumber || $0 == "." || $0 == "-" }
        return Double(prefix)
    }

    // MARK: Lectura

    /// Qué no se pudo leer. La app arma el texto en español e inglés.
    public enum SyntaxProblem: String, Codable, Hashable, Sendable {
        case unexpectedEnd, unexpectedValue, missingClosingBrace, missingClosingBracket, missingComma, expectedKey,
             missingColon, unclosedQuote, invalidNumber, trailingText
    }

    public struct SyntaxError: Error, Hashable, Sendable {
        public var line: Int
        public var problem: SyntaxProblem
    }

    /// Lee un valor que empieza en `start` (un `{`) y regresa el valor y dónde terminó.
    public static func parse(_ scalars: [Character], from start: Int, startLine: Int) throws(SyntaxError) -> (LineJSON, end: Int) {
        var parser = Parser(chars: scalars, index: start, line: startLine)
        let value = try parser.parseValue()
        return (value, parser.index)
    }

    /// Lee un texto completo como un solo valor JSON.
    public static func parse(_ text: String) throws(SyntaxError) -> LineJSON {
        let chars = Array(text)
        var parser = Parser(chars: chars, index: 0, line: 1)
        let value = try parser.parseValue()
        parser.skipSpace()
        guard parser.index >= chars.count else { throw SyntaxError(line: parser.line, problem: .trailingText) }
        return value
    }

    struct Parser {
        let chars: [Character]
        var index: Int
        var line: Int

        func fail(_ problem: SyntaxProblem) -> SyntaxError { SyntaxError(line: line, problem: problem) }

        var current: Character? { index < chars.count ? chars[index] : nil }

        mutating func advance() {
            if current?.isNewline == true { line += 1 }
            index += 1
        }

        mutating func skipSpace() {
            while let c = current {
                if c.isWhitespace { advance(); continue }
                if c == "/", index + 1 < chars.count {
                    if chars[index + 1] == "/" {
                        while let d = current, !d.isNewline { advance() }
                        continue
                    }
                    if chars[index + 1] == "*" {
                        advance(); advance()
                        while let d = current, !(d == "*" && index + 1 < chars.count && chars[index + 1] == "/") { advance() }
                        advance(); advance()
                        continue
                    }
                }
                break
            }
        }

        static func isQuote(_ c: Character) -> Bool { c == "\"" || c == "“" || c == "”" || c == "„" }

        mutating func parseValue() throws(SyntaxError) -> LineJSON {
            skipSpace()
            guard let c = current else { throw fail(.unexpectedEnd) }
            let startLine = line
            switch c {
            case "{": return LineJSON(try parseObject(), line: startLine)
            case "[": return LineJSON(try parseArray(), line: startLine)
            case _ where Self.isQuote(c): return LineJSON(.string(try parseString()), line: startLine)
            case "-", "0"..."9": return LineJSON(.number(try parseNumber()), line: startLine)
            default:
                let word = readWord()
                switch word {
                case "true": return LineJSON(.bool(true), line: startLine)
                case "false": return LineJSON(.bool(false), line: startLine)
                case "null": return LineJSON(.null, line: startLine)
                default: throw fail(.unexpectedValue)
                }
            }
        }

        mutating func readWord() -> String {
            var word = ""
            while let c = current, c.isLetter || c.isNumber || c == "_" || c == "-" { word.append(c); advance() }
            return word
        }

        mutating func parseObject() throws(SyntaxError) -> LineJSON.Value {
            advance() // {
            var pairs: [(key: String, value: LineJSON)] = []
            while true {
                skipSpace()
                guard let c = current else { throw fail(.missingClosingBrace) }
                if c == "}" { advance(); return .object(pairs) }
                if !pairs.isEmpty {
                    guard c == "," else { throw fail(.missingComma) }
                    advance()
                    skipSpace()
                    if current == "}" { advance(); return .object(pairs) }
                }
                skipSpace()
                guard let k = current else { throw fail(.missingClosingBrace) }
                let key: String
                if Self.isQuote(k) { key = try parseString() } else {
                    key = readWord()
                    guard !key.isEmpty else { throw fail(.expectedKey) }
                }
                skipSpace()
                guard current == ":" else { throw fail(.missingColon) }
                advance()
                let value = try parseValue()
                pairs.append((key, value))
            }
        }

        mutating func parseArray() throws(SyntaxError) -> LineJSON.Value {
            advance() // [
            var items: [LineJSON] = []
            while true {
                skipSpace()
                guard let c = current else { throw fail(.missingClosingBracket) }
                if c == "]" { advance(); return .array(items) }
                if !items.isEmpty {
                    guard c == "," else { throw fail(.missingComma) }
                    advance()
                    skipSpace()
                    if current == "]" { advance(); return .array(items) }
                }
                items.append(try parseValue())
            }
        }

        mutating func parseString() throws(SyntaxError) -> String {
            advance() // comilla
            var result = ""
            while let c = current {
                if Self.isQuote(c) { advance(); return result }
                if c.isNewline { throw fail(.unclosedQuote) }
                if c == "\\" {
                    advance()
                    guard let e = current else { break }
                    switch e {
                    case "n": result.append("\n")
                    case "t": result.append("\t")
                    case "u":
                        let hex = String(chars[min(index + 1, chars.count)..<min(index + 5, chars.count)])
                        if let code = UInt32(hex, radix: 16), let scalar = Unicode.Scalar(code) {
                            result.append(Character(scalar))
                            for _ in 0..<4 { advance() }
                        }
                    default: result.append(e)
                    }
                    advance()
                    continue
                }
                result.append(c)
                advance()
            }
            throw fail(.unclosedQuote)
        }

        mutating func parseNumber() throws(SyntaxError) -> Double {
            var text = ""
            while let c = current, c.isNumber || c == "." || c == "-" || c == "+" || c == "e" || c == "E" { text.append(c); advance() }
            guard let number = Double(text) else { throw fail(.invalidNumber) }
            return number
        }
    }
}

extension Int {
    /// Un entero de un archivo o texto ajeno: nil si no es un número de verdad o es absurdo (convertirlo cerraría la app).
    init?(imported value: Double) {
        guard value.isFinite, abs(value) <= 1_000_000 else { return nil }
        self = Int(value)
    }
}
