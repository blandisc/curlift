import Foundation
import CenitCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// El modelo de Apple en el teléfono. Nada sale del iPhone.
///
/// Recibe los datos ya decididos (`InsightFacts`) y la plantilla del mismo idioma como base, y la dice mejor: corto, en el
/// idioma de la app y con salida `@Generable`. Una sesión nueva por pedido (sin historial que se mezcle); las que se
/// pre-calientan se guardan por tipo e idioma y se usan una vez.
///
/// Si el modelo no está (sin Apple Intelligence, idioma no soportado, el simulador sin el servicio), devuelve nil y
/// `Insights` se queda con la plantilla.
public actor FoundationModelsInsights: InsightsProvider {
    public init() {}

    public nonisolated var source: InsightSource { .localModel }

    /// El último error del modelo (diagnóstico y pruebas). Nil si la última llamada salió bien.
    public private(set) var lastError: String?

    /// El modelo está listo en este equipo (puede que el servicio no exista igual: el simulador adelgazado dice que sí).
    public nonisolated static var isAvailable: Bool {
        #if canImport(FoundationModels)
        SystemLanguageModel.default.availability == .available
        #else
        false
        #endif
    }

    public nonisolated static func supports(_ context: InsightContext) -> Bool {
        #if canImport(FoundationModels)
        isAvailable && SystemLanguageModel.default.supportsLocale(context.locale)
        #else
        false
        #endif
    }

    #if canImport(FoundationModels)
    private struct WarmKey: Hashable {
        var kind: InsightKind
        var language: InsightLanguage
    }

    private var warm: [WarmKey: LanguageModelSession] = [:]

    /// Respuestas cortas y estables (la misma entrada, el mismo texto: va bien con la caché).
    private static let options = GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 180)

    public func prewarm(_ kind: InsightKind, context: InsightContext) async {
        guard Self.supports(context) else { return }
        let key = WarmKey(kind: kind, language: context.language)
        guard warm[key] == nil else { return }
        let session = LanguageModelSession(instructions: InsightInstructions.text(kind, context.language))
        session.prewarm()
        warm[key] = session
    }

    private func session(_ kind: InsightKind, _ context: InsightContext) -> LanguageModelSession {
        warm.removeValue(forKey: WarmKey(kind: kind, language: context.language))
            ?? LanguageModelSession(instructions: InsightInstructions.text(kind, context.language))
    }

    private func prompt(_ facts: [String], base: String?, _ context: InsightContext) -> String {
        let es = context.language == .es
        var text = (es ? "Datos:\n" : "Facts:\n") + facts.joined(separator: "\n")
        if let base { text += (es ? "\nTexto base: " : "\nBase text: ") + base }
        return text
    }

    private func sentence(_ kind: InsightKind, facts: [String], base: String, context: InsightContext) async -> String? {
        guard Self.supports(context) else { return nil }
        let session = session(kind, context)
        do {
            let response = try await session.respond(to: prompt(facts, base: base, context), generating: GeneratedSentence.self,
                                                     options: Self.options)
            lastError = nil
            return response.content.text
        } catch {
            lastError = String(describing: error)
            return nil
        }
    }

    public func progression(_ input: ProgressionInsightInput, context: InsightContext) async -> String? {
        await sentence(.progression, facts: InsightFacts.progression(input, context),
                       base: TemplateInsights().progressionText(input, context: context), context: context)
    }

    public func workoutSummary(_ input: WorkoutInsightInput, context: InsightContext) async -> String? {
        await sentence(.workoutSummary, facts: InsightFacts.workoutSummary(input, context),
                       base: TemplateInsights().workoutSummaryText(input, context: context), context: context)
    }

    public func stagnation(_ input: StagnationInsightInput, context: InsightContext) async -> String? {
        await sentence(.stagnation, facts: InsightFacts.stagnation(input, context),
                       base: TemplateInsights().stagnationText(input, context: context), context: context)
    }

    /// El modelo elige por nombre entre los candidatos (un esquema dinámico con `anyOf`: no puede escribir otro) y se
    /// traduce a claves.
    public func alternatives(_ input: AlternativesInsightInput, context: InsightContext) async -> [String]? {
        guard Self.supports(context), !input.candidates.isEmpty else { return nil }
        let names = input.candidates.map(\.name)
        let choice = DynamicGenerationSchema(name: "Ejercicio", anyOf: names)
        let root = DynamicGenerationSchema(name: "Eleccion", properties: [
            .init(name: "ejercicios", description: "Los ejercicios elegidos, el mejor primero",
                  schema: DynamicGenerationSchema(arrayOf: choice, minimumElements: 1, maximumElements: max(1, input.limit))),
        ])
        let session = session(.alternatives, context)
        do {
            let schema = try GenerationSchema(root: root, dependencies: [])
            let response = try await session.respond(to: prompt(InsightFacts.alternatives(input, context), base: nil, context),
                                                     schema: schema, options: Self.options)
            let chosen = try response.content.value([String].self, forProperty: "ejercicios")
            lastError = nil
            return chosen.compactMap { name in input.candidates.first { $0.name == name }?.key }
        } catch {
            lastError = String(describing: error)
            return nil
        }
    }

    public func quickNotes(_ input: NotesInsightInput, context: InsightContext) async -> [String]? {
        guard Self.supports(context) else { return nil }
        let session = session(.quickNotes, context)
        let base = TemplateInsights().quickNotesList(input, context: context).joined(separator: " | ")
        do {
            let response = try await session.respond(to: prompt(InsightFacts.notes(input, context), base: base, context),
                                                     generating: GeneratedNotes.self, options: Self.options)
            lastError = nil
            return response.content.notes
        } catch {
            lastError = String(describing: error)
            return nil
        }
    }
    #else
    public func progression(_ input: ProgressionInsightInput, context: InsightContext) async -> String? { nil }
    public func workoutSummary(_ input: WorkoutInsightInput, context: InsightContext) async -> String? { nil }
    public func stagnation(_ input: StagnationInsightInput, context: InsightContext) async -> String? { nil }
    public func alternatives(_ input: AlternativesInsightInput, context: InsightContext) async -> [String]? { nil }
    public func quickNotes(_ input: NotesInsightInput, context: InsightContext) async -> [String]? { nil }
    #endif
}

#if canImport(FoundationModels)
@Generable(description: "Una o dos frases cortas para la persona")
struct GeneratedSentence {
    @Guide(description: "One or two short sentences, at most 30 words, in the language of the instructions. Keep every number exactly as given.")
    var text: String
}

@Generable(description: "Notas rápidas para el ejercicio de hoy")
struct GeneratedNotes {
    @Guide(description: "Short first-person gym notes of 2 to 6 words each, in the language of the instructions", .count(3))
    var notes: [String]
}
#endif

/// Las instrucciones de cada tipo, en el idioma de la app. Cortas: el modelo del teléfono tiene poco contexto.
public enum InsightInstructions {
    public static func text(_ kind: InsightKind, _ language: InsightLanguage) -> String {
        let es = language == .es
        let common = es
            ? "Eres el asistente de Curlift, una app de gimnasio. Responde en español, en segunda persona, corto y claro. Usa solo los números de los datos, tal cual. Nunca cambies un peso, unas reps ni una regla: la app ya decidió."
            : "You are the assistant in Curlift, a gym app. Answer in English, in second person, short and clear. Use only the numbers in the facts, exactly as written. Never change a weight, reps or a rule: the app already decided."
        let task: String = switch kind {
        case .progression: es
            ? "Explica en una o dos frases por qué la app decidió esto para el ejercicio, a partir de la serie de la vez pasada y la regla. Puedes mejorar el texto base, sin cambiar lo que dice."
            : "Explain in one or two sentences why the app decided this for the exercise, from last time's sets and the rule. You may improve the base text without changing what it says."
        case .workoutSummary: es
            ? "Resume la sesión en una o dos frases: lo más importante (récords o lo que faltó) y cómo le fue contra la vez pasada. Tono de entrenador, sin exagerar."
            : "Summarize the session in one or two sentences: the main thing (records or what was missed) and how it compares with last time. Coach tone, no hype."
        case .stagnation: es
            ? "El ejercicio lleva varias sesiones sin mejorar. Escribe una o dos frases con una sugerencia práctica (una semana más ligera, cambiar de variante, descansar más o dormir mejor). No des pesos nuevos."
            : "The exercise hasn't improved in several sessions. Write one or two sentences with a practical suggestion (a lighter week, a different variation, more rest or better sleep). Don't give new weights."
        case .alternatives: es
            ? "Elige de la lista los ejercicios que mejor reemplazan al de hoy según el motivo. Solo de la lista, el mejor primero."
            : "Pick from the list the exercises that best replace today's one for the given reason. Only from the list, best first."
        case .quickNotes: es
            ? "Propón tres notas rápidas en primera persona que la persona querría guardar de este ejercicio hoy, según lo que pasó en su serie. De 2 a 6 palabras cada una."
            : "Suggest three quick first-person notes the person would want to save about this exercise today, based on how the set went. 2 to 6 words each."
        }
        return common + " " + task
    }
}
