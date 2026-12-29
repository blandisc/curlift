import Testing
import Foundation
import SwiftData
@testable import Cenit

/// iCloud listo para encender: el esquema cumple las reglas de CloudKit y la configuración apunta a la base
/// privada de `iCloud.com.cenit.app`.
@MainActor
@Suite("iCloud: el esquema es compatible con CloudKit")
struct CloudKitSchemaTests {
    private let schema = Schema(CenitSchema.models)

    @Test("Todos los modelos del almacén están en el esquema")
    func everyModelIsInTheSchema() {
        #expect(schema.entities.count == CenitSchema.models.count)
        #expect(Set(schema.entities.map(\.name)).count == schema.entities.count)
    }

    @Test("Sin atributos únicos: CloudKit no los admite")
    func noUniqueAttributes() {
        for entity in schema.entities {
            for attribute in entity.attributes {
                #expect(!attribute.isUnique, "\(entity.name).\(attribute.name) es único")
                #expect(!attribute.options.contains(.unique), "\(entity.name).\(attribute.name) es único")
            }
        }
    }

    @Test("Todo atributo es opcional o tiene valor por omisión")
    func attributesHaveDefaults() {
        for entity in schema.entities {
            for attribute in entity.attributes {
                #expect(attribute.isOptional || attribute.defaultValue != nil,
                        "\(entity.name).\(attribute.name) no tiene valor por omisión")
            }
        }
    }

    @Test("Toda relación es opcional, tiene inverso y no niega el borrado")
    func relationshipsAreOptional() {
        for entity in schema.entities {
            for relationship in entity.relationships {
                #expect(relationship.isOptional, "\(entity.name).\(relationship.name) no es opcional")
                #expect(relationship.inverseName != nil || relationship.inverseKeyPath != nil,
                        "\(entity.name).\(relationship.name) no tiene inverso")
                #expect(relationship.deleteRule != .deny, "\(entity.name).\(relationship.name) niega el borrado")
            }
        }
    }

    @Test("La configuración: base privada de iCloud.com.cenit.app con el ajuste; nunca en memoria ni apagado")
    func configuration() throws {
        #expect(CloudSync.containerIdentifier == "iCloud.com.cenit.app")
        #expect(CenitSchema.configuration(inMemory: false, iCloud: true).cloudKitContainerIdentifier == "iCloud.com.cenit.app")
        #expect(CenitSchema.configuration(inMemory: false, iCloud: false).cloudKitContainerIdentifier == nil)
        #expect(CenitSchema.configuration(inMemory: true, iCloud: true).cloudKitContainerIdentifier == nil)
        // El ajuste viene apagado hasta tener el equipo de firma: la app sigue abriendo su almacén local.
        #expect(!CloudSync.isEnabled)
        _ = try CenitSchema.makeContainer(inMemory: true)
    }

    /// Con la sincronización apagada nada vive en iCloud: solo se puede ofrecer iCloud Drive, donde guardas a mano.
    @Test("Ningún texto promete que tus datos están en iCloud")
    func nothingPromisesICloud() throws {
        #expect(!CloudSync.isEnabled)
        // Estos solo salen con la sincronización encendida (`SettingsView`).
        let onlyWhenOn: Set<String> = [
            "Se borran tus datos de Curlift. Con iCloud, el borrado puede llegar a otros dispositivos. Se conservan los registros de Apple Salud y los archivos exportados. No se puede deshacer.",
            "Entra a iCloud en Configuración para copiar tus datos.", "Sin cuenta de iCloud", "Sincronización activada",
            "iCloud sincroniza cambios entre equipos. Puede tardar. Un respaldo guarda una copia que puedes restaurar. Exportar te permite consultar los datos fuera de Curlift.",
        ]
        func promises(_ text: String) -> Bool {
            let text = text.replacingOccurrences(of: "iCloud Drive", with: "")
            return ["icloud", "sincronizaci"].contains { text.localizedCaseInsensitiveContains($0) }
        }
        func texts(in value: Any) -> [String] {
            if let text = value as? String { return [text] }
            if let list = value as? [Any] { return list.flatMap(texts) }
            // Las palabras con que se busca en la guía no se leen.
            return (value as? [String: Any])?.filter { $0.key != "words" }.values.flatMap(texts) ?? []
        }
        let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit/Resources")
        func json(_ name: String) throws -> [String: Any] {
            try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: resources.appending(path: name))) as? [String: Any])
        }
        let strings = try #require(try json("Localizable.xcstrings")["strings"] as? [String: Any])
        #expect(strings.count > 1_000)
        for (key, entry) in strings where !onlyWhenOn.contains(key) {
            let shown = [key] + texts(in: (entry as? [String: Any])?["localizations"] ?? [:])
            #expect(!shown.contains(where: promises), "\(key)")
        }
        for text in texts(in: try json("guia.json")) { #expect(!promises(text), "Guía: \(text)") }
        #expect(promises("Se guarda en tu iPhone y tu iCloud") && !promises("Puedes usar iCloud Drive"))
    }

    @Test("Ajustes dice el estado real")
    func status() {
        #expect(CloudSync.status(enabled: false, hasAccount: true) == .localOnly)
        #expect(CloudSync.status(enabled: true, hasAccount: true) == .syncing)
        #expect(CloudSync.status(enabled: true, hasAccount: false) == .noAccount)
        #expect(SettingsText.iCloudValue(.localOnly) == "Solo en este iPhone")
        #expect(SettingsText.iCloudValue(.syncing) == "Sincronización activada")
        #expect(SettingsText.iCloudValue(.noAccount) == "Sin cuenta de iCloud")
    }
}
