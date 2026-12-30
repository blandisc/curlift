import SwiftUI
import CenitCore
import CenitDesign

/// Reemplazar un ejercicio: arriba «Busca cualquier ejercicio» en toda la biblioteca; debajo, tres parecidos del mismo
/// músculo con lo que hay en tu gimnasio, con su figura. Al elegir uno, abajo: «Solo hoy» o «También en la rutina».
struct ReplaceSheet: View {
    let model: SessionModel
    let slot: String

    @State private var query = ""
    @State private var chosen: Alternative?
    /// Los parecidos (se calculan una vez, no en cada dibujo).
    @State private var alternatives: [Alternative] = []
    @State private var found: [Alternative] = []
    /// Cuántos parecidos se ven (tres).
    static let shown = 3
    @FocusState private var searching: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let name = model.session.exercise(slot)?.name ?? ""
        CenitSheetScreen(Text("Cambiar \(name.inSentence)"), fit: .large, background: CenitColor.background,
                         showsFooter: chosen != nil && !searching) {
            EmptyView()
        } content: {
            ForEach(Self.parts, id: \.self) { part in
                switch part {
                case .search: searchField
                case .alternatives: alternativeList
                }
            }
        } footer: {
            // Mientras escribes, el teclado manda: los botones salen hasta que eliges uno.
            if let chosen, !searching {
                VStack(spacing: CenitSpacing.item) {
                    if let explanation = Self.estimateExplanation(chosen.suggestion.source) {
                        Text(explanation).cenitText(.supporting).fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(Self.scopes(offersAlways: model.canReplaceInRoutine(slot: slot)), id: \.self) { scope in
                        Button { apply(chosen, scope: scope) } label: { Text(Self.title(scope)) }
                            .buttonStyle(.cenitCapsule(scope == .today ? .primary : .secondary, size: .primary, fullWidth: true))
                    }
                }
            }
        }
        .task {
            let base = model.alternatives(for: slot, reason: .busy)
            alternatives = base
            guard let refined = await model.refinedAlternatives(for: slot, reason: .busy), !refined.isEmpty,
                  !Task.isCancelled else { return }
            let merged = refined + base.filter { candidate in !refined.contains { $0.key == candidate.key } }
            guard chosen == nil, merged != alternatives else { return }
            withAnimation(InsightMotion.reveal(reduceMotion: reduceMotion)) { alternatives = merged }
        }
        .onChange(of: query) { _, text in
            found = model.searchAlternatives(for: slot, query: text)
            chosen = nil // lo elegido ya no está en la lista que ves
        }
    }

    // MARK: Partes

    enum Part: Hashable { case search, alternatives }

    /// El buscador arriba y los parecidos debajo; el alcance se elige después, abajo (`scopes`).
    static let parts: [Part] = [.search, .alternatives]

    /// Lo que se ofrece al elegir. «También en la rutina» solo si el ejercicio está en la rutina.
    static func scopes(offersAlways: Bool) -> [ReplaceScope] { offersAlways ? [.today, .always] : [.today] }

    static func title(_ scope: ReplaceScope) -> LocalizedStringResource {
        switch scope {
        case .today: "Solo hoy"
        case .always: "También en la rutina"
        }
    }

    private var searchField: some View {
        HStack(spacing: CenitSpacing.item) {
            Image(systemName: "magnifyingglass").foregroundStyle(CenitColor.secondaryLabel).accessibilityHidden(true)
            TextField(text: $query, prompt: Text("Busca cualquier ejercicio")) { Text("Buscar ejercicio") }
                .cenitFont(.bodyText)
                .focused($searching)
                .submitLabel(.search)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, CenitSpacing.cardPadding)
        .frame(minHeight: CenitButtonHeight.minTapTarget)
        .background(CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        // Toda la cápsula abre el teclado, no solo el texto.
        .contentShape(Rectangle())
        .onTapGesture { searching = true }
    }

    @ViewBuilder
    private var alternativeList: some View {
        let searchingText = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let visible = searchingText ? found : Array(alternatives.prefix(Self.shown))
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text(searchingText ? "Resultados" : "Mismo músculo, lo que tienes en tu gimnasio").cenitText(.meta)
            if visible.isEmpty {
                Text(searchingText ? "No hay ejercicios con ese nombre." : "No hay sustitutos en tu biblioteca para este caso.")
                    .cenitText(.supporting)
            } else {
                SeparatedRows {
                    ForEach(visible) { alternative in row(alternative) }
                }
            }
        }
    }

    private func apply(_ alternative: Alternative, scope: ReplaceScope) {
        model.replace(slot, with: alternative, scope: scope, reason: .busy)
        dismiss.closingKeyboard()
    }

    // MARK: Sustitutos

    private func row(_ alternative: Alternative) -> some View {
        Button {
            searching = false
            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { chosen = alternative }
        } label: {
            // Con letra de accesibilidad el peso va debajo del nombre y sin imagen, para que el nombre no se parta.
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.rowInset))
            layout {
                if !typeSize.isAccessibilitySize { ExerciseThumb(size: .superset, key: alternative.key) }
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(alternative.name).cenitFont(.bodyText)
                    Text(alternative.equipment).cenitText(.supporting)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: CenitSpacing.line) {
                    Text(Self.load(alternative, sets: model.pendingWorkingSets(of: slot))).cenitText(.rowNumber) // el número de una fila, como "100 × 6" en Historial
                    if let source = Self.source(alternative) {
                        Text(source).cenitText(.meta)
                    }
                }
                .fixedSize()
                if chosen == alternative { CheckMark(isOn: true).accessibilityHidden(true) }
            }
            .cenitListRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(chosen == alternative ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(model.canReplaceInRoutine(slot: slot)
                           ? Text("Lo eliges; abajo, solo hoy o también en la rutina") : Text("Solo hoy"))
    }

    /// "60 kg", o "3 × 15" sin peso (peso corporal), con las series que faltan de verdad (antes siempre "3 ×").
    static func load(_ alternative: Alternative, sets: Int = 3) -> String {
        if let seconds = alternative.timedSeconds {
            return String(localized: "\(max(1, sets)) × \(SessionText.seconds(seconds))")
        }
        if alternative.isBodyweight || alternative.suggestion.weight == nil {
            return String(localized: "\(max(1, sets)) × \(alternative.suggestion.reps)", comment: "Series por reps de un sustituto sin peso")
        }
        return SessionText.mass(alternative.suggestion.weight ?? 0, bodyweight: false)
    }

    static func estimateExplanation(_ source: SubstituteSource) -> String? {
        switch source {
        case .lineageRatio: String(localized: "Estimación basada en tus marcas de ejercicios similares. Ajusta el peso en la primera serie.")
        case .curatedRatio: String(localized: "Estimación basada en la equivalencia entre ejercicios. Ajusta el peso en la primera serie.")
        case .ownHistory, .noData: nil
        }
    }

    /// "tu historial" o "estimado".
    static func source(_ alternative: Alternative) -> String? {
        if alternative.isBodyweight { return nil }
        return switch alternative.suggestion.source {
        case .ownHistory: String(localized: "tu historial")
        case .lineageRatio, .curatedRatio: String(localized: "estimado")
        case .noData: String(localized: "elige un peso")
        }
    }
}
