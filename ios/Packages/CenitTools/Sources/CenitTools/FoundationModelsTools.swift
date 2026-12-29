#if canImport(FoundationModels)
import Foundation
import FoundationModels

/// Las herramientas como `Tool` de Foundation Models: el modelo del teléfono las llama con argumentos
/// `@Generable` y recibe el mismo JSON que un modelo externo. No hay lógica aquí: cada argumento se vuelve la entrada
/// estable y pasa por `CenitToolbox.call`, con su validación, su registro y su confirmación.
///
/// El modelo local tiene poco contexto: dale solo las herramientas que la tarea necesita (`tools(_:only:)`).
public enum CenitFoundationModelsTools {
    /// Todas o algunas, listas para `LanguageModelSession(tools:)`.
    public static func tools(_ toolbox: CenitToolbox, only names: [CenitToolName]? = nil, log: ToolCallLog? = nil) -> [any Tool] {
        let all: [any Tool] = [
            FoundationModelsTool<LeerHistorialArgs>(toolbox: toolbox, tool: .leerHistorial, log: log),
            FoundationModelsTool<LeerRecordsArgs>(toolbox: toolbox, tool: .leerRecords, log: log),
            FoundationModelsTool<LeerRutinasArgs>(toolbox: toolbox, tool: .leerRutinas, log: log),
            FoundationModelsTool<LeerProgramaArgs>(toolbox: toolbox, tool: .leerPrograma, log: log),
            FoundationModelsTool<LeerSemanaArgs>(toolbox: toolbox, tool: .leerSemana, log: log),
            FoundationModelsTool<LeerCambiosArgs>(toolbox: toolbox, tool: .leerCambios, log: log),
            FoundationModelsTool<CrearRutinaArgs>(toolbox: toolbox, tool: .crearRutina, log: log),
            FoundationModelsTool<ModificarRutinaArgs>(toolbox: toolbox, tool: .modificarRutina, log: log),
            FoundationModelsTool<MoverPlanArgs>(toolbox: toolbox, tool: .moverPlan, log: log),
            FoundationModelsTool<RegistrarSesionArgs>(toolbox: toolbox, tool: .registrarSesion, log: log),
            FoundationModelsTool<EmpezarSesionArgs>(toolbox: toolbox, tool: .empezarSesion, log: log),
            FoundationModelsTool<DeshacerCambioArgs>(toolbox: toolbox, tool: .deshacerCambio, log: log),
        ]
        guard let names else { return all }
        return all.filter { tool in names.contains { $0.rawValue == tool.name } }
    }

    /// Instrucciones cortas para la sesión del modelo local.
    public static let instructions = """
    Eres el asistente de Curlift, una app de gimnasio. Usa las herramientas para leer o cambiar los datos de la persona; no \
    inventes números. Los pesos vienen en kilos. Los días de la semana van de 1 (lunes) a 7 (domingo). Si una herramienta \
    responde un cambio con estado proposed, dile a la persona que tiene que confirmarlo en Curlift. Responde en español, corto.
    """
}

/// Lo que llamó el modelo, en orden (para pruebas y diagnóstico).
@MainActor
public final class ToolCallLog {
    public private(set) var calls: [(name: String, arguments: String, response: String)] = []
    public init() {}
    public var names: [String] { calls.map(\.name) }
    func append(_ name: String, _ arguments: String, _ response: String) { calls.append((name, arguments, response)) }
}

/// Los argumentos de un modelo local: se vuelven la entrada estable (`Codable`) de la herramienta.
public protocol FoundationModelsArguments: Generable, Sendable {
    var input: any Encodable { get }
}

public struct FoundationModelsTool<Arguments: FoundationModelsArguments>: Tool {
    public let toolbox: CenitToolbox
    public let tool: CenitToolName
    public let log: ToolCallLog?

    public var name: String { tool.rawValue }
    public var description: String { CenitToolCatalog.definition(tool).descriptionES }

    @concurrent
    public func call(arguments: Arguments) async throws -> String {
        let json = String(data: ToolCodec.encode(AnyEncodable(arguments.input)), encoding: .utf8) ?? "{}"
        return await MainActor.run {
            let response = toolbox.call(tool.rawValue, arguments: json)
            log?.append(tool.rawValue, json, response)
            return response
        }
    }
}

// MARK: - Argumentos

@Generable(description: "Filtro del historial")
public struct LeerHistorialArgs: FoundationModelsArguments {
    @Guide(description: "Primer día, AAAA-MM-DD") public var desde: String?
    @Guide(description: "Último día, AAAA-MM-DD") public var hasta: String?
    @Guide(description: "Nombre de la rutina") public var rutina: String?
    @Guide(description: "Nombre del ejercicio") public var ejercicio: String?
    @Guide(description: "Cuántas sesiones", .range(1...50)) public var limite: Int?

    public var input: any Encodable { LeerHistorialInput(desde: desde, hasta: hasta, rutina: rutina, ejercicio: ejercicio, limite: limite) }
}

@Generable(description: "De qué ejercicio son los récords")
public struct LeerRecordsArgs: FoundationModelsArguments {
    @Guide(description: "Nombre del ejercicio, por ejemplo press banca; vacío para todos") public var ejercicio: String?
    public var input: any Encodable { LeerRecordsInput(ejercicio: ejercicio) }
}

@Generable(description: "Qué rutinas leer")
public struct LeerRutinasArgs: FoundationModelsArguments {
    @Guide(description: "Nombre de una rutina; vacío para todas") public var rutina: String?
    @Guide(description: "Tipo", .anyOf(["empuje", "tiron", "pierna", "full", "rapido"])) public var tipo: String?
    public var input: any Encodable { LeerRutinasInput(rutina: rutina, tipo: tipo) }
}

@Generable(description: "Sin argumentos")
public struct LeerProgramaArgs: FoundationModelsArguments {
    @Guide(description: "Déjalo vacío") public var nada: String?
    public var input: any Encodable { EmptyInput() }
}

@Generable(description: "Qué semana leer")
public struct LeerSemanaArgs: FoundationModelsArguments {
    @Guide(description: "Cualquier día de la semana, AAAA-MM-DD; vacío para esta semana") public var fecha: String?
    public var input: any Encodable { LeerSemanaInput(fecha: fecha) }
}

@Generable(description: "Qué cambios leer")
public struct LeerCambiosArgs: FoundationModelsArguments {
    @Guide(description: "Estado", .anyOf(["proposed", "applied", "rejected", "undone"])) public var estado: String?
    @Guide(description: "Cuántos", .range(1...50)) public var limite: Int?
    public var input: any Encodable { LeerCambiosInput(estado: estado, limite: limite) }
}

@Generable(description: "Una serie")
public struct SerieArgs: Sendable {
    @Guide(description: "Tipo de serie", .anyOf(["warmup", "normal", "failure", "drop", "amrap", "unilateral", "timed"]))
    public var tipo: String?
    @Guide(description: "Peso en kilos") public var pesoKg: Double?
    @Guide(description: "Repeticiones", .range(0...100)) public var reps: Int?
    @Guide(description: "Segundos, solo en series por tiempo") public var segundos: Int?
    @Guide(description: "RPE de 1 a 10") public var rpe: Double?
    @Guide(description: "Cuántas series iguales", .range(1...20)) public var veces: Int?

    var input: SerieIn { SerieIn(tipo: tipo, pesoKg: pesoKg, reps: reps, segundos: segundos, rpe: rpe, veces: veces) }
}

@Generable(description: "Un ejercicio con sus series")
public struct EjercicioArgs: Sendable {
    @Guide(description: "Nombre del ejercicio") public var ejercicio: String
    public var series: [SerieArgs]
}

@Generable(description: "Una rutina nueva")
public struct CrearRutinaArgs: FoundationModelsArguments {
    public var nombre: String
    @Guide(description: "Tipo", .anyOf(["empuje", "tiron", "pierna", "full", "rapido"])) public var tipo: String
    @Guide(description: "Días de la semana, 1 = lunes … 7 = domingo") public var dias: [Int]?
    public var ejercicios: [EjercicioArgs]
    @Guide(description: "Una frase para el registro") public var nota: String?

    public var input: any Encodable {
        CrearRutinaInput(nombre: nombre, tipo: tipo, dias: dias,
                         ejercicios: ejercicios.map { EjercicioIn(ejercicio: $0.ejercicio, series: $0.series.map(\.input)) }, nota: nota)
    }
}

@Generable(description: "Un cambio a un ejercicio de la rutina")
public struct CambioArgs: Sendable {
    @Guide(description: "Acción", .anyOf(["agregar", "quitar", "series", "mover", "reemplazar", "nota"])) public var accion: String
    @Guide(description: "Nombre del ejercicio") public var ejercicio: String
    public var series: [SerieArgs]?
    @Guide(description: "Posición desde 1") public var posicion: Int?
    @Guide(description: "En reemplazar, el ejercicio nuevo") public var por: String?
    public var nota: String?
}

@Generable(description: "Cambios a una rutina")
public struct ModificarRutinaArgs: FoundationModelsArguments {
    @Guide(description: "Nombre de la rutina") public var rutina: String
    public var nombre: String?
    @Guide(description: "Tipo", .anyOf(["empuje", "tiron", "pierna", "full", "rapido"])) public var tipo: String?
    @Guide(description: "Días de la semana, 1 = lunes … 7 = domingo") public var dias: [Int]?
    public var minutos: Int?
    public var cambios: [CambioArgs]?
    public var nota: String?

    public var input: any Encodable {
        ModificarRutinaInput(rutina: rutina, nombre: nombre, tipo: tipo, dias: dias, minutos: minutos,
                             cambios: cambios?.map {
                                 CambioEjercicioIn(accion: $0.accion, ejercicio: $0.ejercicio, series: $0.series?.map(\.input),
                                                   posicion: $0.posicion, por: $0.por, nota: $0.nota)
                             }, nota: nota)
    }
}

@Generable(description: "Mover una rutina a otro día de la semana")
public struct MoverPlanArgs: FoundationModelsArguments {
    @Guide(description: "Día que se mueve, 1 = lunes … 7 = domingo", .range(1...7)) public var desde: Int?
    @Guide(description: "Día nuevo, 1 = lunes … 7 = domingo", .range(1...7)) public var hasta: Int
    @Guide(description: "Nombre de la rutina") public var rutina: String?
    @Guide(description: "Si el día nuevo ya es de otra rutina", .anyOf(["intercambiar", "quitar", "error"])) public var siOcupado: String?

    public var input: any Encodable { MoverPlanInput(desde: desde, hasta: hasta, rutina: rutina, siOcupado: siOcupado) }
}

@Generable(description: "Una sesión que ya se hizo")
public struct RegistrarSesionArgs: FoundationModelsArguments {
    @Guide(description: "Nombre de la rutina que se hizo") public var rutina: String?
    @Guide(description: "Nombre de la sesión si no es de una rutina") public var nombre: String?
    @Guide(description: "Tipo", .anyOf(["empuje", "tiron", "pierna", "full", "rapido"])) public var tipo: String?
    @Guide(description: "Cuándo empezó: AAAA-MM-DD o AAAA-MM-DDTHH:MM") public var inicio: String
    public var minutos: Int?
    @Guide(description: "Esfuerzo", .anyOf(["easy", "good", "hard", "veryHard", "maxEffort"])) public var esfuerzo: String?
    public var ejercicios: [EjercicioArgs]?

    public var input: any Encodable {
        RegistrarSesionInput(rutina: rutina, nombre: nombre, tipo: tipo, inicio: inicio, minutos: minutos, esfuerzo: esfuerzo,
                             ejercicios: ejercicios?.map { EjercicioHechoIn(ejercicio: $0.ejercicio, series: $0.series.map(\.input)) })
    }
}

@Generable(description: "Qué rutina empezar")
public struct EmpezarSesionArgs: FoundationModelsArguments {
    @Guide(description: "Nombre de la rutina; vacío para la de hoy") public var rutina: String?
    public var input: any Encodable { EmpezarSesionInput(rutina: rutina) }
}

@Generable(description: "Qué cambio deshacer")
public struct DeshacerCambioArgs: FoundationModelsArguments {
    @Guide(description: "El id del cambio") public var cambioId: String
    public var input: any Encodable { DeshacerCambioInput(cambioId: cambioId) }
}
#endif
