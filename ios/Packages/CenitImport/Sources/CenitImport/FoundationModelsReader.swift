import Foundation
import CenitCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Texto libre con el modelo de Apple, en el teléfono. No manda nada fuera.
///
/// El modelo genera un `GeneratedPlan` (`@Generable`, el equivalente de cenit-1) y ese valor pasa por el mismo
/// validador que el bloque pegado: las reglas siguen siendo deterministas y todo se revisa antes de guardar.
public struct FoundationModelsReader: PlanReader {
    public init() {}

    public var kind: PlanReaderKind { .localModel }
    public static let modelName = "Apple Foundation Models"

    public func availability() -> PlanReaderAvailability {
        #if canImport(FoundationModels)
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return model.supportsLocale(Locale.current) ? .available : .unavailable(.unsupportedLanguage)
        case .unavailable(.deviceNotEligible): return .unavailable(.deviceNotEligible)
        case .unavailable(.appleIntelligenceNotEnabled): return .unavailable(.notEnabled)
        case .unavailable(.modelNotReady): return .unavailable(.notReady)
        case .unavailable: return .unavailable(.unsupported)
        }
        #else
        return .unavailable(.unsupported)
        #endif
    }

    public func read(_ text: String) async throws(PlanReadError) -> ImportedPlan {
        #if canImport(FoundationModels)
        if case .unavailable(let reason) = availability() { throw .modelUnavailable(reason) }
        let session = LanguageModelSession(instructions: Self.instructions)
        let generated: GeneratedPlan
        do {
            generated = try await session.respond(to: text, generating: GeneratedPlan.self).content
        } catch {
            throw .modelFailed
        }
        return Cenit1.plan(from: generated.cenit1, origin: .freeText(reader: .localModel))
        #else
        throw .modelUnavailable(.unsupported)
        #endif
    }

    static let instructions = """
    Lees planes de entrenamiento de gimnasio escritos como sea (por una persona o por un asistente) y los conviertes \
    en datos. Copia los nombres de los ejercicios tal cual vienen escritos. No inventes pesos ni descansos: si no \
    vienen, déjalos vacíos. Un día es una rutina. Si el texto no dice semanas, usa 1.
    """
}

#if canImport(FoundationModels)
/// El plan como lo genera el modelo. Mismos campos que cenit-1.
@Generable(description: "Un plan de entrenamiento de gimnasio")
struct GeneratedPlan {
    @Guide(description: "Nombre del plan")
    var nombre: String
    @Guide(description: "Semanas del programa; 1 si es un solo día o no lo dice", .range(1...52))
    var semanas: Int
    @Guide(description: "Semanas de descarga, si las dice")
    var descarga: [Int]
    @Guide(description: "Los días o rutinas del plan, en orden")
    var dias: [GeneratedDay]

    var cenit1: LineJSON {
        .object([
            ("formato", .string(Cenit1.formatName)), ("nombre", .string(nombre)), ("semanas", .number(Double(semanas))),
            ("descarga", .array(descarga.map { .number(Double($0)) })), ("dias", .array(dias.map(\.cenit1))),
        ])
    }
}

@Generable(description: "Un día del plan")
struct GeneratedDay {
    @Guide(description: "Nombre del día, por ejemplo Empuje A o Día 1")
    var nombre: String
    @Guide(description: "Tipo de entrenamiento", .anyOf(["empuje", "tiron", "pierna", "full", "rapido"]))
    var tipo: String
    var ejercicios: [GeneratedExercise]

    var cenit1: LineJSON {
        .object([("nombre", .string(nombre)), ("tipo", .string(tipo)), ("ejercicios", .array(ejercicios.map(\.cenit1)))])
    }
}

@Generable(description: "Un ejercicio con sus series")
struct GeneratedExercise {
    @Guide(description: "Nombre del ejercicio tal cual viene escrito")
    var nombre: String
    @Guide(description: "Número de series de trabajo", .range(1...20))
    var series: Int
    @Guide(description: "Reps: un número como \"6\", un rango como \"8-10\", \"AMRAP\" o segundos como \"30 s\"")
    var reps: String
    @Guide(description: "Peso en kilos, solo si viene escrito")
    var pesoKg: Double?
    @Guide(description: "Descanso en segundos, solo si viene escrito")
    var descansoS: Int?
    @Guide(description: "Cómo sube, solo si lo dice", .anyOf(["lineal", "doble", "porcentaje", "reserva", ""]))
    var progresion: String
    @Guide(description: "RPE esperado, solo si viene escrito")
    var rpe: Double?
    @Guide(description: "Nombre del ejercicio con el que va en superserie, o vacío")
    var superserieCon: String

    var cenit1: LineJSON {
        var pairs: [(String, LineJSON.Value)] = [("nombre", .string(nombre)), ("series", .number(Double(series))), ("reps", .string(reps))]
        if let pesoKg { pairs.append(("peso_kg", .number(pesoKg))) }
        if let descansoS { pairs.append(("descanso_s", .number(Double(descansoS)))) }
        if !progresion.isEmpty { pairs.append(("progresion", .string(progresion))) }
        if let rpe { pairs.append(("rpe", .number(rpe))) }
        if !superserieCon.isEmpty { pairs.append(("superserie_con", .string(superserieCon))) }
        return .objectValues(pairs)
    }
}
#endif

extension LineJSON {
    /// Un valor sin línea (lo generó un modelo, no viene de un texto).
    static func objectValues(_ pairs: [(String, LineJSON.Value)]) -> LineJSON {
        LineJSON(.object(pairs.map { (key: $0.0, value: LineJSON($0.1, line: 1)) }), line: 1)
    }

    static func object(_ pairs: [(String, LineJSON)]) -> LineJSON {
        LineJSON(.object(pairs.map { (key: $0.0, value: $0.1) }), line: 1)
    }

    static func string(_ s: String) -> LineJSON { LineJSON(.string(s), line: 1) }
    static func number(_ n: Double) -> LineJSON { LineJSON(.number(n), line: 1) }
    static func array(_ items: [LineJSON]) -> LineJSON { LineJSON(.array(items), line: 1) }
}
