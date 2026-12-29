import SwiftUI
import CenitCore
import CenitInsights

/// La sugerencia de un estancamiento, para pegarla a una frase útil que ya existe (la de "Tu fuerza" en Progreso y la de
/// "Evolución" en la Ficha). La detección es de `StagnationRule` (CenitCore); aquí solo se redacta: primero la plantilla,
/// y si el modelo del teléfono la dice mejor, entra con un fundido.
struct StagnationSentence<Content: View>: View {
    let input: StagnationInsightInput?
    @ViewBuilder var content: (String?) -> Content

    @State private var refined: Refined?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Refined: Equatable {
        var input: StagnationInsightInput
        var text: InsightText
    }

    var body: some View {
        content(text)
            .task(id: input) {
                guard let input else { return }
                let text = await InsightServices.current.stagnation(input)
                guard text != refined?.text else { return }
                withAnimation(InsightMotion.reveal(reduceMotion: reduceMotion)) { refined = Refined(input: input, text: text) }
            }
    }

    /// Lo del modelo si es de esta entrada; si no, lo que ya esté en caché o la plantilla (al instante).
    private var text: String? {
        guard let input else { return nil }
        if let refined, refined.input == input { return refined.text.text }
        let insights = InsightServices.current
        return (insights.cachedStagnation(input) ?? insights.stagnationTemplate(input)).text
    }
}

extension StagnationRule {
    /// Un ejercicio que no se ha hecho en seis semanas ya no cuenta como estancado: se dejó.
    static let recentDays = 42

    /// El estancamiento de un ejercicio si es de ahora (la última sesión es reciente). Solo sesiones terminadas.
    static func current(_ logs: [ExerciseSessionLog], now: Date) -> Stagnation? {
        let finished = logs.filter { $0.pending == 0 && $0.date <= now }
        guard let last = finished.map(\.date).max(), now.timeIntervalSince(last) <= Double(recentDays) * 86_400 else { return nil }
        return detect(finished)
    }
}
