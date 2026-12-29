import Foundation
import Testing

/// App Store Connect no acepta la app si usa ciertas funciones del sistema sin declarar para qué (`PrivacyInfo.xcprivacy`).
@Suite("Archivo de privacidad de Apple")
struct PrivacidadTests {
    @Test("La app declara por qué usa los ajustes, la fecha de sus archivos y el reloj del sistema, y que no rastrea")
    func declaresReasons() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let plist = try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        #expect(plist["NSPrivacyTracking"] as? Bool == false)
        let declared = try #require(plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let reasons = Dictionary(uniqueKeysWithValues: declared.compactMap { entry in
            (entry["NSPrivacyAccessedAPIType"] as? String).map { ($0, entry["NSPrivacyAccessedAPITypeReasons"] as? [String] ?? []) }
        })
        #expect(reasons["NSPrivacyAccessedAPICategoryUserDefaults"] == ["CA92.1"])
        #expect(reasons["NSPrivacyAccessedAPICategoryFileTimestamp"] == ["C617.1"])
        #expect(reasons["NSPrivacyAccessedAPICategorySystemBootTime"] == ["8FFB.1"])
    }

    @Test("Declara lo que sale con un asistente, ligado a la persona, y lo que recibe YouTube, sin vincular; nada rastrea")
    func declaresWhatLeaves() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let plist = try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        let collected = try #require(plist["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        // La copia para Claude y ChatGPT: los entrenamientos, el número al azar de este iPhone y los nombres que escribes.
        let linked: Set = ["NSPrivacyCollectedDataTypeFitness", "NSPrivacyCollectedDataTypeUserID", "NSPrivacyCollectedDataTypeOtherUserContent"]
        let youTube: Set = ["NSPrivacyCollectedDataTypeDeviceID", "NSPrivacyCollectedDataTypeProductInteraction"]
        #expect(Set(collected.compactMap { $0["NSPrivacyCollectedDataType"] as? String }) == linked.union(youTube))
        for entry in collected {
            let type = try #require(entry["NSPrivacyCollectedDataType"] as? String)
            #expect(entry["NSPrivacyCollectedDataTypeLinked"] as? Bool == linked.contains(type))
            #expect(entry["NSPrivacyCollectedDataTypeTracking"] as? Bool == false)
            #expect(entry["NSPrivacyCollectedDataTypePurposes"] as? [String] == ["NSPrivacyCollectedDataTypePurposeAppFunctionality"])
        }
    }
}
