import CenitImport
import Foundation
import SwiftData
import Testing
@testable import Cenit

/// La app se llama Curlift. En el código sigue siendo Cenit (sin acento): carpetas, identificadores, claves y las marcas de
/// los archivos no cambian, para que nadie pierda sus datos. Con acento, «Cénit» solo se escribía para la persona.
@Suite("El nombre que se ve: Curlift")
struct NombreVisibleTests {
    private static let ios = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    /// Los nombres de antes, como los vería o escucharía la persona. «Cenit» sin acento solo cuenta como palabra suelta en mayúsculas:
    /// el logotipo.
    private static func saysOldName(_ text: String) -> Bool {
        text.range(of: "cénit", options: .caseInsensitive) != nil || text.range(of: #"\bCENIT\b"#, options: .regularExpression) != nil
    }

    /// Dónde sí se queda, con su porqué y cuántos renglones, cuando mucho.
    private static let allowed: [String: Int] = [
        // La etiqueta interna de una clave ya guardada en el Llavero: iOS no se la enseña a nadie.
        "Packages/CenitConnect/Sources/CenitConnect/KeychainStore.swift": 1,
    ]

    private func files(_ extensions: Set<String>) throws -> [(path: String, text: String)] {
        let folders = ["Cenit", "CenitWatch", "CenitWidgets", "CenitWatchWidgets", "Packages"]
        let root = Self.ios.standardizedFileURL.path + "/"
        var found: [(String, String)] = []
        for folder in folders {
            let walker = try #require(FileManager.default.enumerator(at: Self.ios.appending(path: folder), includingPropertiesForKeys: nil))
            for case let url as URL in walker where extensions.contains(url.pathExtension) {
                let path = url.standardizedFileURL.path.replacingOccurrences(of: root, with: "")
                guard !path.contains("/Tests/"), !path.contains("/.build/") else { continue }
                found.append((path, try String(contentsOf: url, encoding: .utf8)))
            }
        }
        return found
    }

    private static func oldNameLines(_ text: String) -> [String] {
        guard saysOldName(text) else { return [] }
        return text.split(separator: "\n").map(String.init).filter(saysOldName)
    }

    /// El renglón sin su comentario. `://` (una dirección) no abre uno.
    private func withoutComment(_ line: String) -> String {
        line.replacingOccurrences(of: #"(^|[^:])//.*$"#, with: "$1", options: .regularExpression)
    }

    @Test("Ningún texto escrito en el código dice Cénit")
    func sources() throws {
        let all = try files(["swift"])
        #expect(all.count > 200)
        var counts: [String: Int] = [:]
        for file in all {
            let lines = Self.oldNameLines(file.text).map(withoutComment).filter(Self.saysOldName)
            if !lines.isEmpty { counts[file.path] = lines.count }
            if lines.count > Self.allowed[file.path] ?? 0 { Issue.record("\(file.path): \(lines.joined(separator: "\n"))") }
        }
        // La búsqueda de verdad encuentra: este renglón no se va a cambiar.
        #expect(counts["Packages/CenitConnect/Sources/CenitConnect/KeychainStore.swift"] == 1)
    }

    @Test("Ningún catálogo de textos, permiso ni programa dice Cénit, en ningún idioma")
    func catalogs() throws {
        let all = try files(["xcstrings", "json", "plist"])
        #expect(Set(all.map { URL(fileURLWithPath: $0.path).pathExtension }) == ["xcstrings", "json", "plist"])
        #expect(all.filter { $0.path.hasSuffix("xcstrings") }.count >= 10)
        for file in all {
            for line in Self.oldNameLines(file.text) { Issue.record("\(file.path): \(line)") }
        }
    }

    @Test("Lo compilado se llama Curlift: el ícono, los permisos, los tipos de archivo y los textos de cada parte")
    func builtApp() throws {
        for key in ["CFBundleDisplayName", "CFBundleName"] {
            #expect(Bundle.main.object(forInfoDictionaryKey: key) as? String == "Curlift")
        }
        // Lo interno no cambió.
        #expect(Bundle.main.bundleIdentifier == "com.cenit.app")
        let walker = try #require(FileManager.default.enumerator(at: Bundle.main.bundleURL, includingPropertiesForKeys: nil))
        var read = 0
        for case let url as URL in walker where ["strings", "stringsdict", "plist"].contains(url.pathExtension) {
            // Las pruebas viajan dentro de la app mientras corren.
            guard !url.path.contains(".xctest/"), let plist = NSDictionary(contentsOf: url) else { continue }
            read += 1
            for text in Self.texts(plist) where Self.saysOldName(text) { Issue.record("\(url.lastPathComponent): \(text)") }
        }
        #expect(read > 10)
    }

    private static func texts(_ value: Any) -> [String] {
        switch value {
        case let text as String: [text]
        case let list as [Any]: list.flatMap(texts)
        case let table as [String: Any]: table.flatMap { [$0.key] + texts($0.value) }
        default: []
        }
    }

    @MainActor
    @Test("Los archivos que salen se llaman Curlift y por dentro llevan la marca de siempre")
    func exportedFiles() throws {
        #expect(CenitBackup.fileName(canvasToday) == "curlift-respaldo-2026-10-22.json")
        #expect(try DataExport.file([], now: canvasToday).lastPathComponent == "curlift-2026-10-22.csv")
        #expect(CenitBackup.formatName == "cenit-respaldo")
        #expect(SharedRoutine.fileExtension == "cenit" && SharedRoutine.typeIdentifier == "com.cenit.app.rutina")
    }

    /// Los tres archivos se guardaron cuando la app se llamaba Cénit, uno por cada formato que ha habido.
    @MainActor
    @Test("Un respaldo hecho cuando la app se llamaba Cénit se abre y se restaura completo", arguments: [1, 2, 3])
    func oldBackupOpens(version: Int) throws {
        let data = try Data(contentsOf: Self.ios.appending(path: "CenitTests/Fixtures/almacen-v\(version).json"))
        #expect(String(decoding: data, as: UTF8.self).contains("cenit-respaldo"))
        let old = try CenitBackup.read(data)
        let target = try makeContext()
        try BackupRestore.apply(old, to: target)
        let now = try BackupExport.make(from: target, now: canvasToday)
        #expect(!old.workouts.isEmpty && now.workouts == old.workouts)
        #expect(!old.routines.isEmpty && now.routines == old.routines)
        // Lo que se guarda hoy lleva la misma marca: una versión de antes también lo reconoce.
        #expect(String(decoding: try now.encoded(), as: UTF8.self).contains("cenit-respaldo"))
    }

    @Test("Una copia de rutinas de cuando la app se llamaba Cénit se sigue leyendo")
    func oldRoutineCopyOpens() throws {
        let old = #"{"format":"cenit-plantillas","version":1,"createdAt":780000000,"routines":[],"exercises":[]}"#
        #expect(try JSONDecoder().decode(PlanArchive.self, from: Data(old.utf8)).routines.isEmpty)
    }

    @Test("Una rutina que se compartió desde Cénit y un plan con cenit-1 se siguen abriendo")
    func oldFilesOpen() throws {
        // Escrito a mano, como salía antes: no lo arma el código de hoy.
        let shared = #"{"version":1,"name":"Empuje","type":"empuje","items":[{"key":"bench-press","name":"Press banca","sets":[{"kind":"normal","side":"both","reps":8}]}]}"#
        let url = FileManager.default.temporaryDirectory.appending(path: "Empuje-\(UUID().uuidString).cenit")
        try Data(shared.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try IncomingRoutine.read(url).plan.routines.first?.exercises.first?.name == "Press banca")
        guard case .block? = Cenit1.locate(in: #"{"formato": "cenit-1", "nombre": "Plan", "dias": []}"#) else {
            Issue.record("No reconoció el bloque cenit-1")
            return
        }
    }
}

/// Lo que pide Apple: el aviso médico, el permiso de Salud completo y promesas que siguen siendo ciertas.
@Suite("Lo que pide Apple dentro de la app")
struct AvisosDeAppleTests {
    private func table(_ name: String, _ language: String) throws -> [String: String] {
        let bundle = try #require(Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)))
        let url = try #require(bundle.url(forResource: name, withExtension: "strings"))
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test("El permiso de Salud nombra cada dato que se lee y se guarda, en los dos idiomas")
    func healthPermission() throws {
        // Si se agrega un tipo a `readTypes` o `shareTypes`, esta cuenta obliga a nombrarlo aquí y en el permiso.
        #expect(HealthKitAuthorizer.readTypes.count == 11 && HealthKitAuthorizer.shareTypes.count == 4)
        let reads = ["es": ["pulso", "entrenamientos", "calorías activas", "esfuerzo", "peso", "estatura", "grasa corporal", "masa magra",
                            "índice de masa corporal", "fecha de nacimiento"],
                     "en": ["heart rate", "workouts", "active calories", "effort", "weight", "height", "body fat", "lean body mass",
                            "body mass index", "date of birth"]]
        let saves = ["es": ["entrenamiento", "calorías", "qué tan duro", "peso"], "en": ["workout", "calories", "how hard", "weight"]]
        for language in ["es", "en"] {
            let info = try table("InfoPlist", language)
            let read = try #require(info["NSHealthShareUsageDescription"]), save = try #require(info["NSHealthUpdateUsageDescription"])
            for word in reads[language] ?? [] { #expect(read.contains(word), "\(language): falta «\(word)»") }
            for word in saves[language] ?? [] { #expect(save.contains(word), "\(language): falta «\(word)»") }
        }
    }

    @Test("Nadie promete que nada sale del iPhone: los videos ya piden cosas a internet y la conexión con una IA manda entrenamientos")
    func noFalsePromises() throws {
        let promises = ["nada sale de tu iphone", "todo se queda en tu iphone", "nothing leaves your iphone", "everything stays on your iphone"]
        // En `Localizable` la clave es el español.
        for texts in [try table("Localizable", "en"), try table("InfoPlist", "en"), try table("InfoPlist", "es")] {
            for (key, text) in texts {
                for promise in promises { #expect(!"\(key) \(text)".lowercased().contains(promise), "\(key)") }
            }
        }
    }

    @Test("El aviso médico está en «Tu primer día» y al final de Ajustes, con su inglés")
    func medicalNotice() throws {
        let features = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Features")
        let english = try table("Localizable", "en")
        for (file, start) in [("Recorrido/RecorridoDia.swift", "No es consejo médico. Ante dolor"), ("Ajustes/SettingsView.swift", "Curlift te ayuda a registrar")] {
            let source = try String(contentsOf: features.appending(path: file), encoding: .utf8)
            let key = try #require(english.keys.first { $0.hasPrefix(start) })
            #expect(source.contains("Text(\"\(key)\")"), "\(file)")
            #expect(english[key]?.localizedCaseInsensitiveContains("medical advice") == true)
        }
    }

    @Test("Antes de empezar cualquier programa se dice para quién no es, con su inglés")
    func whoProgramsAreNotFor() throws {
        let view = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Features/Programa/ProgramView.swift")
        let source = try String(contentsOf: view, encoding: .utf8)
        let english = try table("Localizable", "en")
        let key = try #require(english.keys.first { $0.hasPrefix("No es para embarazo") })
        let notice = try #require(source.range(of: "Text(\"\(key)\")")), start = try #require(source.range(of: "Button { asksStart = true }"))
        #expect(notice.lowerBound < start.lowerBound)
        // En la app, un programa solo se empieza desde esa pregunta, que lo repite, o desde el onboarding, que lo dice en su ficha.
        let features = view.deletingLastPathComponent().deletingLastPathComponent()
        let starts = try #require(FileManager.default.enumerator(at: features, includingPropertiesForKeys: nil)).compactMap { $0 as? URL }
            .filter { try $0.pathExtension == "swift" && String(contentsOf: $0, encoding: .utf8).contains("ProgramStore.start(") }.map(\.lastPathComponent)
        #expect(Set(starts) == ["ProgramFichaView.swift", "ProgramDemo.swift", "RecorridoModel.swift", "HoyModel.swift", "ImportSaver.swift"])
        let asked = RecorridoPlain.seeProfessional.map(\.key)
        for word in ["embarazo", "lesión", "enfermedad", "18", "65"] { #expect(asked.contains { $0.contains(word) }, "falta «\(word)»") }
        for word in ["pregnancy", "injury", "medical condition", "18", "65"] { #expect(asked.contains { english[$0]?.contains(word) == true }, "falta «\(word)»") }
        for word in ["embarazo", "lesión", "enfermedad", "18", "65"] { #expect(key.contains(word), "falta «\(word)»") }
        for word in ["pregnancy", "injury", "illness", "18", "65"] { #expect(english[key]?.contains(word) == true, "falta «\(word)»") }
    }

    @Test("«Privacidad» no sale mientras no haya dirección, y solo acepta una con https")
    func privacyLink() {
        #expect(PrivacyPage.url(address: "") == nil && PrivacyPage.url(address: "  ") == nil)
        #expect(PrivacyPage.url(address: "http://ejemplo.com") == nil && PrivacyPage.url(address: "https://") == nil)
        #expect(PrivacyPage.url(address: "https://ejemplo.com/privacidad")?.host() == "ejemplo.com")
    }

    @Test("«Ayuda y comentarios» escribe a soporte, con el nombre y la versión en el asunto")
    func supportMail() throws {
        #expect(SupportMail.address == "support@example.com")
        let mail = try #require(SupportMail.url)
        #expect(mail.absoluteString.hasPrefix("mailto:support@example.com?subject=Curlift"))
    }
}
