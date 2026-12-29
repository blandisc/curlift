import Testing
import Foundation

/// La regla del 8 cortado: en el reloj, nada aprieta letras por su cuenta; todo pasa por `watchTight`, que le devuelve su
/// lugar a la última cifra. Lee el código del reloj (el paquete y la app) y falla si alguien usa `.tracking(` directo.
@Suite struct WatchTightTests {
    @Test func todaLetraApretadaPasaPorWatchTight() throws {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let package = tests.deletingLastPathComponent().deletingLastPathComponent()
        let folders = [package.appending(path: "Sources/CenitDesign/Watch"),
                       package.deletingLastPathComponent().deletingLastPathComponent().appending(path: "CenitWatch")]
        var checked = 0
        for folder in folders {
            let files = try #require(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
            for case let file as URL in files where file.pathExtension == "swift" && file.lastPathComponent != "WatchType.swift" {
                checked += 1
                let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
                for (i, line) in lines.enumerated() where line.contains(".tracking(") {
                    Issue.record("\(file.lastPathComponent):\(i + 1) aprieta letras sin `watchTight`: la última cifra se corta")
                }
            }
        }
        #expect(checked > 10, "Encontró el código del reloj")
    }
}
