import Foundation
import CenitCore

/// La implementación de prueba: contesta lo que se le diga (o nil, como un modelo que falla) y anota lo que le pidieron.
/// Sirve para probar la caché, la revisión y que la pantalla primero muestra la plantilla.
public final class ScriptedInsights: InsightsProvider, @unchecked Sendable {
    private let lock = NSLock()
    private var _calls: [InsightKind] = []
    private var _prewarmed: [InsightKind] = []

    public var progressionText: String?
    public var summaryText: String?
    public var stagnationText: String?
    public var alternativeKeys: [String]?
    public var notes: [String]?
    /// Espera antes de contestar (para ver la plantilla primero).
    public var delay: Duration = .zero

    public init(progression: String? = nil, summary: String? = nil, stagnation: String? = nil, alternatives: [String]? = nil,
                notes: [String]? = nil) {
        progressionText = progression
        summaryText = summary
        stagnationText = stagnation
        alternativeKeys = alternatives
        self.notes = notes
    }

    public var source: InsightSource { .scripted }

    /// Lo que le pidieron, en orden.
    public var calls: [InsightKind] { lock.withLock { _calls } }
    public var prewarmed: [InsightKind] { lock.withLock { _prewarmed } }

    private func record(_ kind: InsightKind) async {
        lock.withLock { _calls.append(kind) }
        if delay > .zero { try? await Task.sleep(for: delay) }
    }

    public func progression(_ input: ProgressionInsightInput, context: InsightContext) async -> String? {
        await record(.progression)
        return progressionText
    }

    public func workoutSummary(_ input: WorkoutInsightInput, context: InsightContext) async -> String? {
        await record(.workoutSummary)
        return summaryText
    }

    public func stagnation(_ input: StagnationInsightInput, context: InsightContext) async -> String? {
        await record(.stagnation)
        return stagnationText
    }

    public func alternatives(_ input: AlternativesInsightInput, context: InsightContext) async -> [String]? {
        await record(.alternatives)
        return alternativeKeys
    }

    public func quickNotes(_ input: NotesInsightInput, context: InsightContext) async -> [String]? {
        await record(.quickNotes)
        return notes
    }

    public func prewarm(_ kind: InsightKind, context: InsightContext) async {
        lock.withLock { _prewarmed.append(kind) }
    }
}
