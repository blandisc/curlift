import Foundation
import CenitCore

/// Todo lo que la app le pide al modelo, en un solo lugar.
///
/// - `…Template` contesta al instante con la plantilla: es lo primero que se pinta.
/// - La versión `async` pide el texto a quien redacta (Foundation Models en la app), lo revisa con `InsightGuard` y, si no
///   pasa o no hay modelo, devuelve la plantilla. Nunca falla y nunca bloquea la pantalla.
/// - Caché por entrada (la entrada completa más el contexto): pedir lo mismo dos veces no vuelve a llamar al modelo, y
///   dos pedidos iguales al mismo tiempo comparten la llamada.
@MainActor
public final class Insights {
    /// Quien redacta. Nil: solo plantillas (demos, pruebas de pantalla, sin Apple Intelligence).
    public private(set) var writer: (any InsightsProvider)?
    public let templates = TemplateInsights()
    public var context: InsightContext
    /// Cuántas entradas guarda la caché antes de vaciarse.
    public var cacheLimit = 200

    private var cache: [CacheKey: CachedValue] = [:]
    private var pending: [CacheKey: Task<CachedValue, Never>] = [:]
    /// Llamadas reales a quien redacta (para pruebas y diagnóstico).
    public private(set) var writerCalls = 0

    public init(writer: (any InsightsProvider)?, context: InsightContext) {
        self.writer = writer
        self.context = context
    }

    /// Quien redacta llega después de abrir la app: la misma instancia (también la de la sesión abierta) empieza a usarlo.
    public func arrive(_ writer: (any InsightsProvider)?) { self.writer = writer }

    // MARK: Plantillas (al instante)

    public func progressionTemplate(_ input: ProgressionInsightInput) -> InsightText {
        InsightText(templates.progressionText(input, context: context), source: .template)
    }

    public func workoutSummaryTemplate(_ input: WorkoutInsightInput) -> InsightText {
        InsightText(templates.workoutSummaryText(input, context: context), source: .template)
    }

    /// "Levantaste 6 % más que la vez pasada.": solo la comparación con la vez pasada (el Fin con los récords en lista).
    public func workoutComparison(_ input: WorkoutInsightInput) -> String? {
        templates.volumeSentence(input, context: context)
    }

    public func stagnationTemplate(_ input: StagnationInsightInput) -> InsightText {
        InsightText(templates.stagnationText(input, context: context), source: .template)
    }

    public func alternativesTemplate(_ input: AlternativesInsightInput) -> [String] { templates.alternativeKeys(input) }

    public func quickNotesTemplate(_ input: NotesInsightInput) -> [String] { templates.quickNotesList(input, context: context) }

    /// La frase de "Cómo sube" (editor de rutina): solo plantilla; la regla ya lo dice todo y es determinista.
    public func ruleTemplate(_ input: RuleInsightInput) -> InsightText {
        InsightText(templates.ruleText(input, context: context), source: .template)
    }

    // MARK: Lo que ya está en caché (para no parpadear al volver)

    public func cachedProgression(_ input: ProgressionInsightInput) -> InsightText? { cache[CacheKey(.progression(input), context)]?.text }
    public func cachedWorkoutSummary(_ input: WorkoutInsightInput) -> InsightText? { cache[CacheKey(.workoutSummary(input), context)]?.text }
    public func cachedStagnation(_ input: StagnationInsightInput) -> InsightText? { cache[CacheKey(.stagnation(input), context)]?.text }
    public func cachedAlternatives(_ input: AlternativesInsightInput) -> [String]? { cache[CacheKey(.alternatives(input), context)]?.list }
    public func cachedQuickNotes(_ input: NotesInsightInput) -> [String]? { cache[CacheKey(.quickNotes(input), context)]?.list }

    // MARK: Con el modelo

    public func progression(_ input: ProgressionInsightInput) async -> InsightText {
        let context = context
        let template = progressionTemplate(input)
        return await value(CacheKey(.progression(input), context)) { writer in
            let text = await writer.progression(input, context: context)
            let sources = InsightFacts.progression(input, context) + [template.text]
            return InsightGuard.sentence(text, allowedFrom: sources).map { .text(InsightText($0, source: writer.source)) }
        } fallback: { .text(template) }.text ?? template
    }

    public func workoutSummary(_ input: WorkoutInsightInput) async -> InsightText {
        let context = context
        let template = workoutSummaryTemplate(input)
        return await value(CacheKey(.workoutSummary(input), context)) { writer in
            let text = await writer.workoutSummary(input, context: context)
            let sources = InsightFacts.workoutSummary(input, context) + [template.text]
            return InsightGuard.sentence(text, allowedFrom: sources).map { .text(InsightText($0, source: writer.source)) }
        } fallback: { .text(template) }.text ?? template
    }

    public func stagnation(_ input: StagnationInsightInput) async -> InsightText {
        let context = context
        let template = stagnationTemplate(input)
        return await value(CacheKey(.stagnation(input), context)) { writer in
            let text = await writer.stagnation(input, context: context)
            let sources = InsightFacts.stagnation(input, context) + [template.text]
            return InsightGuard.sentence(text, allowedFrom: sources).map { .text(InsightText($0, source: writer.source)) }
        } fallback: { .text(template) }.text ?? template
    }

    /// Las claves elegidas, siempre de la biblioteca. Si el modelo elige menos de `limit`, se completan con el orden
    /// determinista.
    public func alternatives(_ input: AlternativesInsightInput) async -> [String] {
        let template = alternativesTemplate(input)
        let context = context
        return await value(CacheKey(.alternatives(input), context)) { writer in
            let chosen = InsightGuard.alternatives(await writer.alternatives(input, context: context), candidates: input.candidates,
                                                   limit: input.limit)
            guard !chosen.isEmpty else { return nil }
            let filled = chosen + input.candidates.map(\.key).filter { !chosen.contains($0) }
            return .list(Array(filled.prefix(input.limit)))
        } fallback: { .list(template) }.list ?? template
    }

    /// Notas cortas; si el modelo da menos, se completan con las de la plantilla.
    public func quickNotes(_ input: NotesInsightInput) async -> [String] {
        let template = quickNotesTemplate(input)
        let context = context
        return await value(CacheKey(.quickNotes(input), context)) { writer in
            let notes = InsightGuard.notes(await writer.quickNotes(input, context: context),
                                           allowedFrom: InsightFacts.notes(input, context), limit: input.limit)
            guard !notes.isEmpty else { return nil }
            let lower = Set(notes.map { $0.lowercased() })
            return .list(Array((notes + template.filter { !lower.contains($0.lowercased()) }).prefix(input.limit)))
        } fallback: { .list(template) }.list ?? template
    }

    /// Pre-calienta lo que viene (no espera).
    public func prewarm(_ kinds: [InsightKind]) {
        guard let writer else { return }
        let context = context
        Task.detached(priority: .utility) {
            for kind in kinds { await writer.prewarm(kind, context: context) }
        }
    }

    /// Vacía la caché (por ejemplo, al cambiar de idioma o de unidad).
    public func clearCache() { cache.removeAll() }

    // MARK: Caché

    private enum Entry: Hashable {
        case progression(ProgressionInsightInput)
        case workoutSummary(WorkoutInsightInput)
        case stagnation(StagnationInsightInput)
        case alternatives(AlternativesInsightInput)
        case quickNotes(NotesInsightInput)
    }

    private struct CacheKey: Hashable {
        var entry: Entry
        var context: InsightContext
        init(_ entry: Entry, _ context: InsightContext) {
            self.entry = entry
            self.context = context
        }
    }

    enum CachedValue: Sendable {
        case text(InsightText)
        case list([String])

        var text: InsightText? { if case .text(let t) = self { t } else { nil } }
        var list: [String]? { if case .list(let l) = self { l } else { nil } }
    }

    /// El valor de la caché, o lo pide (una sola vez aunque lo pidan dos) y lo guarda. Sin quien redacte, la plantilla
    /// no se guarda: es instantánea.
    private func value(_ key: CacheKey, ask: @escaping @Sendable (any InsightsProvider) async -> CachedValue?,
                       fallback: @escaping @Sendable () -> CachedValue) async -> CachedValue {
        if let cached = cache[key] { return cached }
        guard let writer else { return fallback() }
        if let running = pending[key] { return await running.value }
        writerCalls += 1
        let task = Task<CachedValue, Never> { await ask(writer) ?? fallback() }
        pending[key] = task
        let result = await task.value
        pending[key] = nil
        if cache.count >= cacheLimit { cache.removeAll() }
        cache[key] = result
        return result
    }
}
