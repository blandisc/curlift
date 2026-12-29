import Foundation
import CenitCore
import CenitImport
import CenitInsights

// MARK: - Importar

extension ExternalModelReader {
    /// El lector de Importar sobre el conector: manda las instrucciones de cenit-1 y el texto pegado (rutinas y planes)
    /// por la puerta con permiso. Sin ese permiso, `hasConsent` es falso y no se manda nada.
    public static func connected(_ chat: ConsentedChat, english: Bool = false) -> ExternalModelReader {
        ExternalModelReader(provider: chat.provider.actorProvider, model: chat.provider.model,
                            hasConsent: chat.allowed.contains(.routines)) { prompt throws(PlanReadError) in
            let instructions = prompt.instructions.isEmpty ? ExternalModelReader.instructions(english: english) : prompt.instructions
            let response: ChatResponse
            do throws(ConnectError) {
                response = try await chat.send([.instructions(instructions), .data(prompt.text, [.routines])],
                                               temperature: 0, jsonObject: true)
            } catch {
                throw error.planReadError
            }
            guard let text = response.text else { throw .modelFailed }
            return text
        }
    }
}

// MARK: - Textos de ayuda

/// Los textos de ayuda con un modelo externo, para quien no tiene Apple Intelligence y lo pidió.
///
/// Usa los mismos datos (`InsightFacts`) y las mismas instrucciones que el modelo del teléfono; antes, `DataRedactor`
/// quita lo que no tiene permiso (sin historial no se pide nada; sin salud, ni pulso ni esfuerzo). La revisión de
/// `Insights` (`InsightGuard`) sigue igual: un número que no esté en los datos tumba el texto. Si algo falla, nil, y se
/// queda la plantilla.
public actor ExternalInsights: InsightsProvider {
    public let chat: ConsentedChat
    /// El último error (diagnóstico y pruebas).
    public private(set) var lastError: ConnectError?

    public init(chat: ConsentedChat) {
        self.chat = chat
    }

    public nonisolated var source: InsightSource { .externalModel }

    private func prompt(_ facts: [String], base: String?, _ context: InsightContext) -> String {
        let es = context.language == .es
        var text = (es ? "Datos:\n" : "Facts:\n") + facts.joined(separator: "\n")
        if let base { text += (es ? "\nTexto base: " : "\nBase text: ") + base }
        return text
    }

    private func ask(_ kind: InsightKind, facts: [String], base: String?, categories: Set<DataCategory>,
                     context: InsightContext, json: Bool = false) async -> String? {
        let es = context.language == .es
        var instructions = InsightInstructions.text(kind, context.language)
        instructions += json
            ? (es ? " Contesta solo con un objeto JSON." : " Answer only with a JSON object.")
            : (es ? " Contesta solo con el texto, sin comillas." : " Answer only with the text, without quotes.")
        do {
            let response = try await chat.send([.instructions(instructions), .data(prompt(facts, base: base, context), categories)],
                                               temperature: 0.2, maxTokens: 200, jsonObject: json, english: !es)
            lastError = nil
            return response.text
        } catch {
            lastError = error
            return nil
        }
    }

    private static func clean(_ text: String?) -> String? {
        guard var text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        for quote in ["\"", "“", "«"] where text.hasPrefix(quote) { text.removeFirst() }
        for quote in ["\"", "”", "»"] where text.hasSuffix(quote) { text.removeLast() }
        return text
    }

    private func strings(_ text: String?, key: String) -> [String]? {
        guard let text, let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"),
              let object = try? JSONSerialization.jsonObject(with: Data(text[start...end].utf8)) as? [String: Any],
              let values = object[key] as? [String] else { return nil }
        return values
    }

    public func progression(_ input: ProgressionInsightInput, context: InsightContext) async -> String? {
        guard let input = chat.redactor.progression(input) else { return nil }
        return Self.clean(await ask(.progression, facts: InsightFacts.progression(input, context),
                                    base: TemplateInsights().progressionText(input, context: context), categories: [.history],
                                    context: context))
    }

    public func workoutSummary(_ input: WorkoutInsightInput, context: InsightContext) async -> String? {
        guard let input = chat.redactor.workoutSummary(input) else { return nil }
        return Self.clean(await ask(.workoutSummary, facts: InsightFacts.workoutSummary(input, context),
                                    base: TemplateInsights().workoutSummaryText(input, context: context), categories: [.history],
                                    context: context))
    }

    public func stagnation(_ input: StagnationInsightInput, context: InsightContext) async -> String? {
        guard let input = chat.redactor.stagnation(input) else { return nil }
        return Self.clean(await ask(.stagnation, facts: InsightFacts.stagnation(input, context),
                                    base: TemplateInsights().stagnationText(input, context: context), categories: [.history],
                                    context: context))
    }

    /// Elige por nombre entre los candidatos y se traduce a claves (lo que no esté en la lista se descarta).
    public func alternatives(_ input: AlternativesInsightInput, context: InsightContext) async -> [String]? {
        guard let input = chat.redactor.alternatives(input), !input.candidates.isEmpty else { return nil }
        let es = context.language == .es
        var facts = InsightFacts.alternatives(input, context)
        facts.append(es ? "Formato: {\"ejercicios\": [nombres de la lista, el mejor primero, máximo \(input.limit)]}"
            : "Format: {\"ejercicios\": [names from the list, best first, at most \(input.limit)]}")
        let reply = await ask(.alternatives, facts: facts, base: nil, categories: [.routines, .history], context: context, json: true)
        guard let names = strings(reply, key: "ejercicios") else { return nil }
        return names.compactMap { name in input.candidates.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.key }
    }

    public func quickNotes(_ input: NotesInsightInput, context: InsightContext) async -> [String]? {
        guard let input = chat.redactor.quickNotes(input) else { return nil }
        let es = context.language == .es
        var facts = InsightFacts.notes(input, context)
        facts.append(es ? "Formato: {\"notas\": [\(input.limit) notas]}" : "Format: {\"notas\": [\(input.limit) notes]}")
        let base = TemplateInsights().quickNotesList(input, context: context).joined(separator: " | ")
        return strings(await ask(.quickNotes, facts: facts, base: base, categories: [.history], context: context, json: true), key: "notas")
    }
}
