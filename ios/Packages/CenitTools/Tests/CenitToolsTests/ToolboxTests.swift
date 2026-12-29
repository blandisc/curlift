import Testing
import Foundation
import CenitCore
@testable import CenitTools

/// Jueves 22 de octubre de 2026 a las 9:41 en Ciudad de México.
let today: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Mexico_City")!
    return calendar.date(from: DateComponents(year: 2026, month: 10, day: 22, hour: 9, minute: 41))!
}()

let agent = AgentActor.externalModel(provider: "deepseek", model: "deepseek-chat")

@MainActor
func json(_ text: String) throws -> [String: Any] {
    try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
}

@MainActor
@Suite("Herramientas: lectura")
struct ToolReadTests {
    @Test("leer_records: peso máximo, más reps y 1RM salen del historial")
    func records() throws {
        let backend = FakeBackend(now: today)
        backend.addBench(today.addingTimeInterval(-7 * 86_400), [(97.5, 6), (97.5, 6)])
        backend.addBench(today.addingTimeInterval(-14 * 86_400), [(95, 8)])
        let tools = CenitToolbox(backend: backend, actor: agent)
        let out = try tools.leerRecords(LeerRecordsInput(ejercicio: "press banca"))
        let bench = try #require(out.records.first)
        #expect(out.unidad == "kg")
        #expect(bench.ejercicioId == "bench-press")
        #expect(bench.sesiones == 2)
        #expect(bench.pesoMaximo?.pesoKg == 97.5)
        #expect(bench.masReps?.reps == 8)
        #expect((bench.unoRm?.centralKg ?? 0) > 100)
    }

    @Test("leer_historial filtra por fechas y ejercicio, de lo más nuevo a lo más viejo")
    func history() throws {
        let backend = FakeBackend(now: today)
        backend.addBench(today.addingTimeInterval(-7 * 86_400), [(97.5, 6)])
        backend.addBench(today.addingTimeInterval(-14 * 86_400), [(95, 8)])
        let tools = CenitToolbox(backend: backend, actor: agent)
        let all = try tools.leerHistorial(LeerHistorialInput(ejercicio: "Bench press"))
        #expect(all.total == 2)
        #expect(all.sesiones.first?.inicio == today.addingTimeInterval(-7 * 86_400))
        let recent = try tools.leerHistorial(LeerHistorialInput(desde: "2026-10-12"))
        #expect(recent.total == 1)
        #expect(throws: ToolError.self) { try tools.leerHistorial(LeerHistorialInput(desde: "ayer")) }
        #expect(throws: ToolError.self) { try tools.leerHistorial(LeerHistorialInput(limite: 0)) }
    }

    @Test("Las salidas van en snake_case, con fechas ISO 8601 y la unidad elegida")
    func outputShape() throws {
        let backend = FakeBackend(now: today)
        backend.unit = .lb
        backend.addBench(today.addingTimeInterval(-7 * 86_400), [(97.5, 6)])
        let tools = CenitToolbox(backend: backend, actor: agent)
        let response = try json(tools.call("leer_historial", arguments: "{\"limite\": 5}"))
        #expect(response["ok"] as? Bool == true)
        let result = try #require(response["resultado"] as? [String: Any])
        #expect(result["unidad"] as? String == "lb")
        let session = try #require((result["sesiones"] as? [[String: Any]])?.first)
        #expect((session["inicio"] as? String)?.hasSuffix("Z") == true)
        #expect(session["terminada_antes"] as? Bool == false)
        let set = try #require(((session["ejercicios"] as? [[String: Any]])?.first?["series"] as? [[String: Any]])?.first)
        #expect(set["peso_kg"] as? Double == 97.5)
    }
}

@MainActor
@Suite("Herramientas: escritura y registro")
struct ToolWriteTests {
    let benchSets = [SerieIn(pesoKg: 60, reps: 8, veces: 3)]

    @Test("crear_rutina de un agente queda propuesta y no se aplica sola")
    func createProposed() throws {
        let backend = FakeBackend(now: today)
        let tools = CenitToolbox(backend: backend, actor: agent)
        let out = try tools.crearRutina(CrearRutinaInput(nombre: "Viaje", tipo: "full", dias: [1],
                                                          ejercicios: [EjercicioIn(ejercicio: "sentadilla", series: benchSets)]))
        #expect(out.cambio.estado == "proposed")
        #expect(out.cambio.requiereConfirmacion)
        #expect(out.cambio.magnitud == "large")
        #expect(backend.storedRoutines.count == 2)
        #expect(out.rutina.ejercicios.first?.ejercicioId == "squat")
        #expect(out.rutina.ejercicios.first?.series.count == 3)
        // Confirmar la aplica: la rutina existe y Pierna pierde el lunes (un día es de una sola rutina).
        _ = try tools.confirmar(UUID(uuidString: out.cambio.id)!)
        #expect(backend.storedRoutines.count == 3)
        #expect(backend.storedRoutines.first { $0.id == "pierna" }?.dias == [])
        // Y se deshace.
        _ = try tools.deshacerCambio(DeshacerCambioInput(cambioId: out.cambio.id))
        #expect(backend.storedRoutines.count == 2)
        #expect(backend.storedRoutines.first { $0.id == "pierna" }?.dias == [1])
    }

    @Test("La persona (actor user) crea y se aplica sin confirmar")
    func createByUser() throws {
        let backend = FakeBackend(now: today)
        let out = try CenitToolbox(backend: backend, actor: .user)
            .crearRutina(CrearRutinaInput(nombre: "Mía", tipo: "pierna", ejercicios: [EjercicioIn(ejercicio: "squat", series: benchSets)]))
        #expect(out.cambio.estado == "applied")
        #expect(backend.storedRoutines.count == 3)
    }

    @Test("modificar_rutina: cambiar series es chico y se aplica; quitar un ejercicio es grande")
    func modify() throws {
        let backend = FakeBackend(now: today)
        let tools = CenitToolbox(backend: backend, actor: agent)
        let small = try tools.modificarRutina(ModificarRutinaInput(rutina: "Empuje B", cambios: [
            CambioEjercicioIn(accion: "series", ejercicio: "press banca", series: [SerieIn(pesoKg: 102.5, reps: 5, veces: 4)]),
        ]))
        #expect(small.cambio.estado == "applied")
        #expect(backend.storedRoutines[0].ejercicios[0].series.allSatisfy { $0.pesoKg == 102.5 && $0.reps == 5 })
        let large = try tools.modificarRutina(ModificarRutinaInput(rutina: "empuje-b", cambios: [
            CambioEjercicioIn(accion: "quitar", ejercicio: "press inclinado"),
        ]))
        #expect(large.cambio.estado == "proposed")
        #expect(backend.storedRoutines[0].ejercicios.count == 2)
        // Deshacer lo chico lo devuelve.
        _ = try tools.deshacerCambio(DeshacerCambioInput(cambioId: small.cambio.id))
        #expect(backend.storedRoutines[0].ejercicios[0].series.allSatisfy { $0.pesoKg == 100 && $0.reps == 6 })
    }

    @Test("«Ponme el press en 4×5» sin decir el peso conserva el que había, nunca lo deja en 0")
    func seriesWithoutWeightKeepIt() throws {
        let backend = FakeBackend(now: today)
        let tools = CenitToolbox(backend: backend, actor: agent)
        _ = try tools.modificarRutina(ModificarRutinaInput(rutina: "Empuje B", cambios: [
            CambioEjercicioIn(accion: "series", ejercicio: "press banca", series: [SerieIn(reps: 5, veces: 4)]),
        ]))
        let series = backend.storedRoutines[0].ejercicios[0].series.filter { $0.tipo != "warmup" }
        #expect(series.count == 4 && series.allSatisfy { $0.pesoKg == 100 && $0.reps == 5 })
    }

    @Test("Más de 3 cambios en una llamada es grande")
    func manyChanges() throws {
        let backend = FakeBackend(now: today)
        let out = try CenitToolbox(backend: backend, actor: agent).modificarRutina(ModificarRutinaInput(
            rutina: "Empuje B", nombre: "Empuje fuerte", tipo: "full", dias: [5],
            cambios: [CambioEjercicioIn(accion: "agregar", ejercicio: "plancha", series: [SerieIn(tipo: "timed", segundos: 45)])]))
        #expect(out.cambio.magnitud == "large")
        #expect(out.cambio.estado == "proposed")
        #expect(backend.storedRoutines[0].nombre == "Empuje B")
    }

    @Test("mover_plan intercambia si el día nuevo es de otra rutina")
    func moveSwap() throws {
        let backend = FakeBackend(now: today)
        let out = try CenitToolbox(backend: backend, actor: agent).moverPlan(MoverPlanInput(desde: 4, hasta: 1))
        #expect(out.cambio.estado == "applied")
        #expect(backend.storedRoutines.first { $0.id == "empuje-b" }?.dias == [1])
        #expect(backend.storedRoutines.first { $0.id == "pierna" }?.dias == [4])
        #expect(throws: ToolError.self) {
            try CenitToolbox(backend: backend, actor: agent).moverPlan(MoverPlanInput(desde: 1, hasta: 4, siOcupado: "error"))
        }
    }

    @Test("registrar_sesion guarda con origen agent y se deshace")
    func logSession() throws {
        let backend = FakeBackend(now: today)
        let tools = CenitToolbox(backend: backend, actor: agent)
        let out = try tools.registrarSesion(RegistrarSesionInput(rutina: "Pierna", inicio: "2026-10-21T18:30:00-06:00", minutos: 50,
                                                                 esfuerzo: "duro",
                                                                 ejercicios: [EjercicioHechoIn(ejercicio: "squat", series: [SerieIn(pesoLb: 225, reps: 5, veces: 3)])]))
        #expect(out.cambio.estado == "applied")
        #expect(out.sesion.origen == "agente")
        #expect(out.sesion.esfuerzo == "hard")
        let weight = try #require(out.sesion.ejercicios.first?.series.first?.pesoKg)
        #expect(abs(weight - 102.0582) < 0.001)
        #expect(out.sesion.ejercicios.first?.series.allSatisfy { $0.origen == "agent" } == true)
        #expect(backend.storedSessions.count == 1)
        // Misma hora: conflicto.
        #expect(throws: ToolError.self) {
            try tools.registrarSesion(RegistrarSesionInput(rutina: "Pierna", inicio: "2026-10-21T18:30:00-06:00"))
        }
        _ = try tools.deshacerCambio(DeshacerCambioInput(cambioId: out.cambio.id))
        #expect(backend.storedSessions.isEmpty)
    }

    @Test("empezar_sesion sin rutina abre la de hoy y queda en el registro")
    func start() throws {
        let backend = FakeBackend(now: today)
        let out = try CenitToolbox(backend: backend, actor: agent).empezarSesion(EmpezarSesionInput())
        #expect(out.sesion.rutinaId == "empuje-b")
        #expect(backend.log.first?.tool == "empezar_sesion")
        let again = try json(CenitToolbox(backend: backend, actor: agent).call("empezar_sesion", arguments: "{}"))
        #expect((again["error"] as? [String: Any])?["codigo"] as? String == "sesion_abierta")
    }
}

@MainActor
@Suite("Herramientas: errores claros")
struct ToolErrorTests {
    func code(_ name: String, _ arguments: String) throws -> (String?, [String: Any]) {
        let response = try json(CenitToolbox(backend: FakeBackend(now: today), actor: agent).call(name, arguments: arguments))
        #expect(response["ok"] as? Bool == false)
        let error = try #require(response["error"] as? [String: Any])
        #expect((error["mensaje"] as? String)?.isEmpty == false)
        #expect((error["message"] as? String)?.isEmpty == false)
        return (error["codigo"] as? String, error)
    }

    @Test func unknownTool() throws { #expect(try code("borrar_todo", "{}").0 == "herramienta_desconocida") }
    @Test func invalidJSON() throws { #expect(try code("leer_records", "{ejercicio").0 == "json_invalido") }

    @Test func missingField() throws {
        let (codigo, error) = try code("crear_rutina", #"{"nombre": "X", "tipo": "full"}"#)
        #expect(codigo == "json_invalido")
        #expect(error["campo"] as? String == "ejercicios")
    }

    @Test func unknownExercise() throws {
        let (codigo, error) = try code("crear_rutina", #"{"nombre": "X", "tipo": "full", "ejercicios": [{"ejercicio": "lanzamiento de troncos", "series": [{"reps": 5}]}]}"#)
        #expect(codigo == "ejercicio_desconocido")
        #expect(error["campo"] as? String == "ejercicios[0].ejercicio")
    }

    @Test func badType() throws {
        let (codigo, error) = try code("crear_rutina", #"{"nombre": "X", "tipo": "cardio", "ejercicios": [{"ejercicio": "squat", "series": [{"reps": 5}]}]}"#)
        #expect(codigo == "entrada_invalida")
        #expect((error["opciones"] as? [String])?.contains("pierna") == true)
    }

    @Test func badDay() throws {
        #expect(try code("crear_rutina", #"{"nombre": "X", "tipo": "full", "dias": [8], "ejercicios": [{"ejercicio": "squat", "series": [{"reps": 5}]}]}"#).1["campo"] as? String == "dias")
    }

    @Test func missingReps() throws {
        #expect(try code("crear_rutina", #"{"nombre": "X", "tipo": "full", "ejercicios": [{"ejercicio": "squat", "series": [{"peso_kg": 50}]}]}"#).1["campo"] as? String
            == "ejercicios[0].series[0].reps")
    }

    @Test func futureSession() throws {
        #expect(try code("registrar_sesion", #"{"rutina": "Pierna", "inicio": "2027-01-01"}"#).1["campo"] as? String == "inicio")
    }

    @Test func unknownRoutine() throws {
        let (codigo, error) = try code("modificar_rutina", #"{"rutina": "Brazos", "nombre": "Brazos 2"}"#)
        #expect(codigo == "rutina_desconocida")
        #expect((error["opciones"] as? [String])?.contains("Empuje B") == true)
    }

    @Test func nothingToChange() throws {
        #expect(try code("modificar_rutina", #"{"rutina": "Pierna", "nombre": "Pierna"}"#).0 == "entrada_invalida")
    }

    @Test func undoUnknown() throws {
        #expect(try code("deshacer_cambio", #"{"cambio_id": "x"}"#).1["campo"] as? String == "cambio_id")
    }
}
