import Foundation
import Testing

/// Regla: una acción nunca termina en «…» («Terminar», no «Terminar…»), en el iPhone ni en el reloj; la pregunta que abre se
/// queda. Revisa todos los textos traducidos de la app (`*.xcstrings`, español e inglés): solo se permite «…» en un estado
/// en curso («Leyendo…», «Testing…»), que no es un botón, y en la lista de abajo.
@Suite struct ActionLabelEllipsisTests {
    /// Textos que terminan en «…» y no son una acción (con su motivo).
    static let notActions: [String] = [
        "Eres mi entrenador.", // el mensaje que se copia para otro asistente, cortado a propósito
        "You are my trainer.",
        "%@, pero…", "%@, but…", // «Cambiar» del Inicio: la misma rutina con un cambio; es un título, no una acción
        "Empuje B, pero…", "Push B, but…", // el mismo título, en el dibujo de la guía
        "Mover, récord, reloj…", "Move, record, watch…", // ejemplos dentro de la búsqueda de la guía
    ]

    static var iosFolder: URL {
        // …/ios/Packages/CenitDesign/Tests/CenitDesignTests/este archivo
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return url
    }

    static func isProgress(_ text: String) -> Bool {
        guard let first = text.split(separator: " ").first?.lowercased() else { return false }
        return ["ndo", "ndo…", "ing", "ing…"].contains { first.hasSuffix($0) }
    }

    @Test func ningunaAccionTerminaEnPuntosSuspensivos() throws {
        let files = FileManager.default.enumerator(at: Self.iosFolder, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "xcstrings" && !$0.path.contains("/.build/") }
        #expect(files.count >= 4, "no encontró los catálogos de textos en \(Self.iosFolder.path)")
        var offenders: [String] = []
        for file in files {
            let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]
            let strings = json?["strings"] as? [String: Any] ?? [:]
            for (key, entry) in strings {
                var texts = [key]
                let localizations = (entry as? [String: Any])?["localizations"] as? [String: Any] ?? [:]
                for case let loc as [String: Any] in localizations.values {
                    if let value = (loc["stringUnit"] as? [String: Any])?["value"] as? String { texts.append(value) }
                }
                for text in texts {
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard trimmed.hasSuffix("…") || trimmed.hasSuffix("...") else { continue }
                    if Self.isProgress(trimmed) || Self.notActions.contains(where: { trimmed.hasPrefix($0) }) { continue }
                    offenders.append("\(file.lastPathComponent): «\(trimmed)»")
                }
            }
        }
        #expect(offenders.isEmpty, "Una acción no termina en «…»: \(offenders.sorted().joined(separator: ", "))")
    }

    @Test func laReglaAtrapaElCasoViejo() {
        #expect(!Self.isProgress("Terminar…"))
        #expect(!Self.isProgress("End…"))
        #expect(Self.isProgress("Leyendo…"))
        #expect(Self.isProgress("Pensando…"))
        #expect(Self.isProgress("Testing…"))
    }
}
