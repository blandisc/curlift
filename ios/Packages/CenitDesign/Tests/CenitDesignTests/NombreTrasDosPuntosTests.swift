import Foundation
import Testing

/// Regla: después de «Ahora:», «Pendiente:», «Luego:» el nombre del ejercicio va como se llama («Pendiente: Face pull»), no
/// en minúscula («face pull»). `inSentence` es para la mitad de una frase, no tras dos puntos.
@Suite struct NombreTrasDosPuntosTests {
    @Test func elNombreTrasDosPuntosConservaSuMayuscula() throws {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" && !$0.path.contains("/.build/") && !$0.path.contains("Tests/") }
        #expect(files.count > 50)
        let pattern = try NSRegularExpression(pattern: #":\s*\\\([^)]*\.inSentence\)"#)
        var offenders: [String] = []
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for (i, line) in text.components(separatedBy: "\n").enumerated()
            where pattern.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil {
                offenders.append("\(file.lastPathComponent):\(i + 1)")
            }
        }
        #expect(offenders.isEmpty, "Nombre en minúscula tras dos puntos: \(offenders.joined(separator: ", "))")
    }
}
