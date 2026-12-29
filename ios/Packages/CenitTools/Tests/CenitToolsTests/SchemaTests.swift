import Testing
import Foundation
@testable import CenitTools

/// El esquema exportado es un contrato: si cambia, un agente externo se puede romper. Las referencias viven en
/// `__Snapshots__/` y se comparan tal cual. Si falta una, se graba y la prueba falla (como swift-snapshot-testing); para
/// grabar de nuevo, bórrala o corre con `CENIT_TOOLS_RECORD=1`.
@Suite("Esquema estable")
struct SchemaTests {
    static let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "__Snapshots__")

    func assertSnapshot(_ text: String, named name: String) throws {
        let url = Self.directory.appending(path: name)
        let record = ProcessInfo.processInfo.environment["CENIT_TOOLS_RECORD"] != nil
        guard !record, let reference = try? String(contentsOf: url, encoding: .utf8) else {
            try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            try (text + "\n").write(to: url, atomically: true, encoding: .utf8)
            Issue.record("Se grabó la referencia \(name); vuelve a correr para comparar.")
            return
        }
        #expect(reference == text + "\n", "El esquema \(name) cambió. Si es a propósito, sube la versión del catálogo y vuelve a grabar.")
    }

    @Test("Las herramientas en formato OpenAI (español) no cambian sin querer")
    func openAISpanish() throws {
        try assertSnapshot(OpenAITools.toolsJSON(), named: "openai-tools.es.json")
    }

    @Test("El contrato completo (entradas, salidas, si escribe, si confirma) no cambia sin querer")
    func contract() throws {
        let contract: JSONSchemaValue = .object([
            "version": .string(CenitToolCatalog.version),
            "herramientas": .array(CenitToolCatalog.all.map { tool in
                .object([
                    "nombre": .string(tool.name.rawValue),
                    "descripcion": .string(tool.descriptionES),
                    "description": .string(tool.descriptionEN),
                    "escribe": .bool(tool.writes),
                    "confirmacion": .string(tool.confirmation.rawValue),
                    "deshacer": .string(tool.undo ?? ""),
                    "entrada": tool.input.json,
                    "salida": tool.output.json,
                ])
            }),
        ])
        try assertSnapshot(contract.prettyJSON(), named: "contrato.json")
    }

    @Test("Cada herramienta tiene nombre único, descripción en los dos idiomas y, si escribe, cómo se deshace")
    func catalogIsComplete() {
        let names = CenitToolCatalog.all.map(\.name)
        #expect(Set(names).count == names.count)
        #expect(Set(names) == Set(CenitToolName.allCases))
        for tool in CenitToolCatalog.all {
            #expect(!tool.descriptionES.isEmpty && !tool.descriptionEN.isEmpty, "\(tool.name.rawValue)")
            #expect(tool.descriptionES != tool.descriptionEN, "\(tool.name.rawValue) sin inglés")
            if tool.writes, tool.name != .deshacerCambio { #expect(tool.undo != nil, "\(tool.name.rawValue) no dice cómo se deshace") }
            #expect(tool.name.rawValue.allSatisfy { $0.isLowercase || $0 == "_" })
        }
    }

    @Test("El esquema de entrada nombra los mismos campos que decodifica la entrada")
    func inputFieldsMatch() throws {
        // Se codifica una entrada con todo lleno y sus llaves deben estar en el esquema.
        let samples: [(CenitToolName, any Encodable)] = [
            (.leerHistorial, LeerHistorialInput(desde: "a", hasta: "b", rutina: "c", ejercicio: "d", limite: 1)),
            (.leerRecords, LeerRecordsInput(ejercicio: "a")),
            (.leerRutinas, LeerRutinasInput(rutina: "a", tipo: "b")),
            (.leerSemana, LeerSemanaInput(fecha: "a")),
            (.leerCambios, LeerCambiosInput(estado: "a", limite: 1)),
            (.crearRutina, CrearRutinaInput(nombre: "a", nombreEn: "b", tipo: "c", dias: [1], minutos: 5, ejercicios: [], nota: "d")),
            (.modificarRutina, ModificarRutinaInput(rutina: "a", nombre: "b", nombreEn: "c", tipo: "d", dias: [1], minutos: 5, cambios: [], nota: "e")),
            (.moverPlan, MoverPlanInput(desde: 1, hasta: 2, rutina: "a", siOcupado: "b", nota: "c")),
            (.registrarSesion, RegistrarSesionInput(rutina: "a", nombre: "b", tipo: "c", inicio: "d", minutos: 1, esfuerzo: "e", nota: "f", ejercicios: [])),
            (.empezarSesion, EmpezarSesionInput(rutina: "a")),
            (.deshacerCambio, DeshacerCambioInput(cambioId: "a")),
        ]
        for (name, sample) in samples {
            let object = try #require(try JSONSerialization.jsonObject(with: ToolCodec.encode(AnyEncodable(sample))) as? [String: Any])
            let schema = Set(CenitToolCatalog.definition(name).input.propertyNames)
            #expect(Set(object.keys) == schema, "\(name.rawValue): \(Set(object.keys).symmetricDifference(schema))")
        }
        let set = try #require(try JSONSerialization.jsonObject(with: ToolCodec.encode(SerieIn(tipo: "a", lado: "b", pesoKg: 1, pesoLb: 1, reps: 1,
                                                                                              segundos: 1, rpe: 1, dropsKg: [1], veces: 1))) as? [String: Any])
        #expect(Set(set.keys) == Set(Schemas.setInput.propertyNames))
    }

    @Test("Los ejemplos de docs/agentes-herramientas.md se decodifican")
    func documentedExamples() throws {
        let decoder = ToolCodec.decoder()
        _ = try decoder.decode(CrearRutinaInput.self, from: Data("""
        {"nombre": "Viaje", "tipo": "full", "dias": [2, 5], "ejercicios": [
          {"ejercicio": "sentadilla con copa", "series": [{"peso_kg": 20, "reps": 12, "veces": 3}]},
          {"ejercicio": "plank", "series": [{"tipo": "timed", "segundos": 45, "veces": 3}]}],
         "nota": "Rutina corta para el hotel"}
        """.utf8))
        _ = try decoder.decode(ModificarRutinaInput.self, from: Data("""
        {"rutina": "Empuje B", "cambios": [{"accion": "series", "ejercicio": "press banca", "series": [{"peso_kg": 102.5, "reps": 5, "veces": 4}]}]}
        """.utf8))
        _ = try decoder.decode(MoverPlanInput.self, from: Data(#"{"desde": 4, "hasta": 5, "si_ocupado": "intercambiar"}"#.utf8))
        _ = try decoder.decode(RegistrarSesionInput.self, from: Data("""
        {"rutina": "Pierna", "inicio": "2026-10-21T18:30:00-06:00", "minutos": 50, "esfuerzo": "hard",
         "ejercicios": [{"ejercicio": "squat", "series": [{"peso_kg": 110, "reps": 5, "veces": 3}]}]}
        """.utf8))
        _ = try decoder.decode(DeshacerCambioInput.self, from: Data(#"{"cambio_id": "6F9619FF-8B86-D011-B42D-00C04FC964FF"}"#.utf8))
    }
}

@MainActor
@Suite("Adaptador OpenAI")
struct OpenAIAdapterTests {
    @Test("Exporta una función por herramienta y ejecuta tool_calls en orden")
    func exportAndRun() throws {
        let tools = try #require(try JSONSerialization.jsonObject(with: Data(OpenAITools.toolsJSON(english: true).utf8)) as? [[String: Any]])
        #expect(tools.count == CenitToolName.allCases.count)
        let first = try #require(tools.first?["function"] as? [String: Any])
        #expect(first["name"] as? String == "leer_historial")
        #expect((first["parameters"] as? [String: Any])?["type"] as? String == "object")

        let message = Data("""
        {"role": "assistant", "content": null, "tool_calls": [
          {"id": "call_1", "type": "function", "function": {"name": "leer_semana", "arguments": "{}"}},
          {"id": "call_2", "type": "function", "function": {"name": "mover_plan", "arguments": "{\\"desde\\": 4, \\"hasta\\": 5}"}}
        ]}
        """.utf8)
        let calls = OpenAITools.toolCalls(fromMessage: message)
        #expect(calls.map(\.function.name) == ["leer_semana", "mover_plan"])
        let backend = FakeBackend(now: today)
        let replies = OpenAITools.run(calls, on: CenitToolbox(backend: backend, actor: agent))
        #expect(replies.map(\.toolCallId) == ["call_1", "call_2"])
        #expect(replies.allSatisfy { $0.content.contains("\"ok\":true") })
        #expect(backend.storedRoutines.first { $0.id == "empuje-b" }?.dias == [5])
        let encoded = try #require(String(data: try JSONEncoder().encode(replies[0]), encoding: .utf8))
        #expect(encoded.contains("\"tool_call_id\""))
    }
}
