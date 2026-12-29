import Foundation
import Testing

/// La guardia del sistema de diseño: escanea `Cenit`, `CenitWatch` y `CenitDesign` con las reglas de
/// `ios/scripts/design-lint-rules.json` (las mismas que `ios/scripts/design-lint.py`) y falla si un archivo tiene más deuda
/// que en `ios/scripts/design-lint-baseline.json` o si un archivo nuevo nace con deuda.
///
/// La deuda solo puede bajar. Al migrar un archivo, fija la mejora con `python3 ios/scripts/design-lint.py --update`.
/// Una línea legítima fuera del sistema lleva `// diseño: libre — motivo`.
@Suite("Guardia del sistema de diseño")
struct DesignLintTests {
    struct Rule {
        let id: String
        let regex: NSRegularExpression
        let onlyIn: [String]
        let shouldMatch: [String]
        let shouldNotMatch: [String]
        /// Regla de ventana: lo que no puede venir en los siguientes `window` renglones (hasta el siguiente `Text(`).
        let after: NSRegularExpression?
        let window: Int
        /// La regla mira el renglón entero, comentario y marcador incluidos (la excepción prohibida del reloj).
        let inComment: Bool

        func applies(to path: String?) -> Bool {
            guard let path, !onlyIn.isEmpty else { return true }
            return onlyIn.contains { path.hasPrefix($0) }
        }

        func count(in line: String) -> Int {
            regex.numberOfMatches(in: line, range: NSRange(line.startIndex..., in: line))
        }
    }

    struct Rules {
        let folders: [String]
        let exempt: [String]
        let marker: String
        let rules: [Rule]
    }

    static let missingReason = "marcador-sin-motivo"

    /// La carpeta `ios/`, desde este archivo (las pruebas del simulador leen el disco de la Mac).
    static let ios = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    static func loadRules() throws -> Rules {
        let data = try Data(contentsOf: ios.appending(path: "scripts/design-lint-rules.json"))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let rules = try (json["reglas"] as? [[String: Any]] ?? []).map { rule in
            Rule(id: rule["id"] as? String ?? "",
                 regex: try NSRegularExpression(pattern: rule["patron"] as? String ?? ""),
                 onlyIn: rule["solo_en"] as? [String] ?? [],
                 shouldMatch: rule["debe"] as? [String] ?? [],
                 shouldNotMatch: rule["no_debe"] as? [String] ?? [],
                 after: try (rule["despues"] as? String).map { try NSRegularExpression(pattern: $0) },
                 window: rule["ventana"] as? Int ?? 4,
                 inComment: rule["en_comentario"] as? Bool ?? false)
        }
        return Rules(folders: json["carpetas"] as? [String] ?? [], exempt: json["exentas"] as? [String] ?? [],
                     marker: json["marcador"] as? String ?? "diseño: libre", rules: rules)
    }

    /// Lo que va antes de `//` fuera de una cadena.
    static func stripComment(_ line: String) -> String {
        var inString = false
        var previous: Character?
        var escaped = false
        var index = line.startIndex
        while index < line.endIndex {
            let c = line[index]
            if escaped {
                escaped = false
            } else if c == "\\" && inString {
                escaped = true
            } else if c == "\"" {
                inString.toggle()
            } else if !inString && c == "/" && previous == "/" {
                return String(line[..<line.index(before: index)])
            }
            previous = escaped ? nil : c
            index = line.index(after: index)
        }
        return line
    }

    enum Marker { case none, ok, missingReason }

    static func marker(in line: String, _ marker: String) -> Marker {
        guard let range = line.range(of: marker), line[..<range.lowerBound].contains("//") else { return .none }
        let reason = line[range.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " \t—–-:()"))
        return reason.count >= 3 ? .ok : .missingReason
    }

    /// Las faltas de un texto por regla.
    static func scan(_ text: String, rules: Rules, path: String?) -> [String: Int] {
        var counts: [String: Int] = [:]
        let rawRules = rules.rules.filter { $0.applies(to: path) && $0.inComment }
        let active = rules.rules.filter { $0.applies(to: path) && $0.after == nil && !$0.inComment }
        let windows = rules.rules.filter { $0.applies(to: path) && $0.after != nil }
        let lines = text.components(separatedBy: "\n")
        for (index, raw) in lines.enumerated() {
            for rule in rawRules where rule.count(in: raw) > 0 { counts[rule.id, default: 0] += rule.count(in: raw) }
            switch marker(in: raw, rules.marker) {
            case .ok: continue
            case .missingReason:
                counts[missingReason, default: 0] += 1
                continue
            case .none: break
            }
            let code = stripComment(raw)
            guard !code.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            for rule in active {
                let n = rule.count(in: code)
                if n > 0 { counts[rule.id, default: 0] += n }
            }
            for rule in windows where rule.count(in: code) > 0 {
                guard let after = rule.after else { continue }
                for offset in 0...rule.window where index + offset < lines.count {
                    let later = lines[index + offset]
                    let laterCode = stripComment(later)
                    if offset > 0 && laterCode.contains("Text(") { break }
                    if marker(in: later, rules.marker) == .ok { break }
                    if after.numberOfMatches(in: laterCode, range: NSRange(laterCode.startIndex..., in: laterCode)) > 0 {
                        counts[rule.id, default: 0] += 1
                        break
                    }
                }
            }
        }
        return counts
    }

    /// Los archivos que revisa la guardia (ruta relativa a `ios/` y su URL).
    static func scannedFiles(_ rules: Rules) -> [(path: String, url: URL)] {
        var files: [(path: String, url: URL)] = []
        let manager = FileManager.default
        for folder in rules.folders {
            let base = ios.appending(path: folder)
            guard let walker = manager.enumerator(at: base, includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in walker where url.pathExtension == "swift" {
                let path = String(url.standardizedFileURL.path.dropFirst(ios.standardizedFileURL.path.count + 1))
                guard !rules.exempt.contains(where: { path.hasPrefix($0) }) else { continue }
                files.append((path, url))
            }
        }
        return files
    }

    static func scanAll(_ rules: Rules) throws -> [String: [String: Int]] {
        var result: [String: [String: Int]] = [:]
        for file in scannedFiles(rules) {
            let counts = scan(try String(contentsOf: file.url, encoding: .utf8), rules: rules, path: file.path)
            if !counts.isEmpty { result[file.path] = counts }
        }
        return result
    }

    static func loadBaseline() throws -> [String: [String: Int]] {
        let data = try Data(contentsOf: ios.appending(path: "scripts/design-lint-baseline.json"))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return json["archivos"] as? [String: [String: Int]] ?? [:]
    }

    @Test("Las reglas encuentran lo que deben y nada más")
    func rulesPassTheirExamples() throws {
        let rules = try Self.loadRules()
        #expect(rules.rules.count >= 9)
        for rule in rules.rules {
            if rule.after != nil {
                // Los ejemplos de una regla de ventana son de varios renglones.
                let only = Rules(folders: [], exempt: [], marker: rules.marker, rules: [rule])
                for sample in rule.shouldMatch {
                    #expect(!Self.scan(sample, rules: only, path: nil).isEmpty, "\(rule.id) no encontró «\(sample)»")
                }
                for sample in rule.shouldNotMatch {
                    #expect(Self.scan(sample, rules: only, path: nil).isEmpty, "\(rule.id) encontró «\(sample)» y no debía")
                }
                continue
            }
            for sample in rule.shouldMatch {
                #expect(rule.count(in: rule.inComment ? sample : Self.stripComment(sample)) > 0, "\(rule.id) no encontró «\(sample)»")
            }
            for sample in rule.shouldNotMatch {
                #expect(rule.count(in: rule.inComment ? sample : Self.stripComment(sample)) == 0, "\(rule.id) encontró «\(sample)» y no debía")
            }
        }
        #expect(Self.marker(in: ".frame(width: 51) // \(rules.marker) — el interruptor de iOS", rules.marker) == .ok)
        #expect(Self.marker(in: ".frame(width: 51) // \(rules.marker)", rules.marker) == .missingReason)
        #expect(Self.stripComment("Text(\"https://x\") // .font(.title2)") == "Text(\"https://x\") ")
    }

    @Test("Ningún archivo sube su deuda y ninguno nuevo nace con deuda")
    func noNewDebt() throws {
        let rules = try Self.loadRules()
        let current = try Self.scanAll(rules)
        let baseline = try Self.loadBaseline()
        // Con la app en cero faltas `current` queda vacío: lo que prueba que la guardia sí lee es haber encontrado archivos.
        #expect(!Self.scannedFiles(rules).isEmpty, "La guardia no encontró archivos: revisa la ruta \(Self.ios.path)")
        var problems: [String] = []
        for (path, counts) in current.sorted(by: { $0.key < $1.key }) {
            guard let base = baseline[path] else {
                problems.append("\(path): archivo nuevo con deuda \(counts). Un archivo nuevo nace sin deuda.")
                continue
            }
            for (rule, n) in counts.sorted(by: { $0.key < $1.key }) where n > base[rule, default: 0] {
                problems.append("\(path): «\(rule)» subió de \(base[rule, default: 0]) a \(n).")
            }
        }
        #expect(problems.isEmpty, """
            La guardia del sistema de diseño encontró deuda nueva. Usa los roles y las recetas \
            (un rol o una receta, nunca un número suelto) o, si es legítimo, «// diseño: libre — motivo». Detalle de un archivo: \
            python3 ios/scripts/design-lint.py --file RUTA.
            \(problems.joined(separator: "\n"))
            """)
    }

    @Test("Las pantallas de prueba de las recetas no tienen deuda")
    func recipePilotsAreClean() throws {
        let rules = try Self.loadRules()
        let current = try Self.scanAll(rules)
        for path in ["Cenit/Features/Biblioteca/LibraryView.swift", "Cenit/Features/Historial/HistorialView.swift",
                     "Cenit/Features/Tu/DaysPerWeekSheet.swift"] {
            #expect(current[path] == nil, "\(path) volvió a tener deuda: \(current[path] ?? [:])")
        }
    }
}
