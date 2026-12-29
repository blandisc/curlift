import SwiftUI
import SwiftData
import CenitCore
import CenitConnect
import CenitDesign

/// Chat con tu asistente v1. Se abre desde Tu asistente → "Pregúntale".
///
/// - Arriba: "Pregúntale a Cénit" y quién contesta, con lo que sale del teléfono.
/// - Vacío: la pregunta grande, qué puede ver y cuatro sugerencias que se pueden tocar. Sin modelo, lo dice y lleva a Tu
///   asistente.
/// - Conversación: lo tuyo en globo gris, la respuesta en texto limpio (con streaming), lo que consultó como una línea con
///   su puntito y cada cambio propuesto como la tarjeta de "Por revisar", con Descartar y Aplicar.
/// - Abajo: "Escribe o dicta" (el dictado del teclado) y el botón de enviar.
struct ChatView: View {
    var onBack: () -> Void
    /// Una conversación dada (pruebas); nil, la de esta sesión de la app (`ChatStore`).
    var preset: ChatModel?

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: ChatModel?
    @State private var editingPermissions = false
    @State private var previousProvider: ConnectorProvider?
    @FocusState private var focused: Bool

    /// Entre renglones de la conversación.
    static let rowSpacing: CGFloat = CenitSpacing.group

    private var width: CGFloat { sizeClass == .regular ? TuView.regularWidth : .infinity }

    var body: some View {
        Group {
            if let model {
                content(model)
            } else {
                Color.clear.onAppear { model = preset ?? ChatStore.model(context: context, app: app) }
            }
        }
        .sheet(isPresented: $editingPermissions, onDismiss: {
            if preset == nil {
                let next = ChatStore.model(context: context, app: app)
                if let previousProvider, previousProvider == ConnectorServices.settings.provider,
                   case .external = next.source, next.draft.isEmpty {
                    next.draft = model?.draft ?? ""
                }
                model = next
            }
        }) {
            ExternalModelSheet(settings: ConnectorServices.settings)
        }
        .cenitBalancedEdges()
        .cenitScreenBackground(ground: true)
        .foregroundStyle(CenitColor.label)
        .ownHeader()
    }

    private func content(_ model: ChatModel) -> some View {
        @Bindable var model = model
        return VStack(spacing: 0) {
            header(model)
                .padding(.horizontal, CenitSpacing.screenMargin)
                // El aire de un encabezado de pantalla, para que el atrás no quede bajo el tope de la hoja de Tú.
                .padding(.top, CenitScreenHeader<EmptyView>.topInset)
                .padding(.bottom, CenitSpacing.item)
                .frame(maxWidth: width)
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Self.rowSpacing) {
                        if model.isEmpty {
                            empty(model)
                        } else {
                            ForEach(model.items) { item in row(item, model: model) }
                            if model.isResponding, !model.items.last.isReply {
                                ChatToolLine(Text("Pensando…"))
                                    .transition(.opacity)
                            }
                        }
                    }
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .padding(.bottom, CenitSpacing.group)
                    .frame(maxWidth: width, alignment: .leading)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .bottom)
                    .animation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion), value: model.items)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.bottom)
                .defaultScrollAnchor(.bottom, for: .sizeChanges)
            }
            ChatComposer(text: $model.draft, isSending: model.isResponding || model.engine == nil, focus: $focused,
                         contentWidth: sizeClass == .regular ? TuView.regularWidth : nil) {
                Task { await model.send() }
            }
            .disabled(model.engine == nil)
        }
    }

    // MARK: Arriba

    private func header(_ model: ChatModel) -> some View {
        HStack(alignment: .center, spacing: CenitSpacing.group) {
            RoundIconButton(Text("Atrás"), systemImage: "chevron.left", action: onBack)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            VStack(spacing: 0) {
                Text("Pregúntale a Curlift").cenitFont(.rowTitle).accessibilityAddTraits(.isHeader)
                Text(ChatText.model(model.source)).cenitFont(.chartLabel).foregroundStyle(CenitColor.secondaryLabel)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            if preset == nil, ConnectorServices.externalEnabled, case .external = model.source {
                RoundIconButton(Text("Revisar permisos"), systemImage: "hand.raised") {
                    previousProvider = ConnectorServices.settings.provider
                    editingPermissions = true
                }
                .disabled(model.isResponding)
            } else {
                Color.clear.frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round).accessibilityHidden(true)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
    }

    // MARK: Vacío

    @ViewBuilder
    private func empty(_ model: ChatModel) -> some View {
        let available = model.engine != nil
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            Text(available ? ChatText.emptyTitle : ChatText.unavailableTitle)
                // D2-B: el título más grande de esta pantalla lleva la negrita (el rol va en seminegrita).
                .cenitFont(.displayTitle, weight: .bold)
                .accessibilityAddTraits(.isHeader)
            Text(ChatText.emptySubtitle(model.source))
                .cenitFont(.supporting)
                .foregroundStyle(CenitColor.secondaryLabel)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, CenitSpacing.inline)
        if available {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                ForEach(ChatText.suggestions, id: \.self) { suggestion in
                    Button { Task { await model.send(suggestion) } } label: {
                        Text(suggestion)
                            .cenitFont(.supporting)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .cenitListRow()
                            .padding(.horizontal, CenitSpacing.screenMargin)
                            .background(CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                                .strokeBorder(CenitColor.separator, lineWidth: CenitStroke.separator))
                            .contentShape(RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Se lo pregunta a Curlift"))
                }
            }
        } else {
            Button("Ir a Tu asistente", action: onBack)
                .buttonStyle(.cenitCapsule(.secondary, size: .compact))
                .padding(.top, CenitSpacing.item)
        }
    }

    // MARK: La conversación

    @ViewBuilder
    private func row(_ item: ChatModel.Item, model: ChatModel) -> some View {
        switch item {
        case .user(_, let text):
            ChatBubble(Text(verbatim: text), accessibilityLabel: Text(ChatText.yourMessage(text)))
        case .tools(_, let uses):
            ForEach(ChatText.lines(uses), id: \.self) { line in
                ChatToolLine(Text(line), accessibilityLabel: Text(ChatText.toolLine(line)))
            }
        case .reply(_, let text):
            Text(Self.markdown(text))
                .cenitFont(.bodyText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(ChatText.reply(text)))
        case .change(_, let changeID):
            ChatChangeCard(model: model, changeID: changeID)
        case .problem(_, let text):
            Text(text)
                .cenitFont(.supporting)
                .foregroundStyle(CenitColor.destructive)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Lo que escribe un modelo puede traer negritas o cursivas: se respetan; lo demás, texto tal cual.
    static func markdown(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }
}

private extension Optional where Wrapped == ChatModel.Item {
    var isReply: Bool { if case .reply? = self { true } else { false } }
}

// MARK: - La tarjeta del cambio

/// Un cambio propuesto en la conversación: la misma tarjeta de "Por revisar" de Tu asistente, con Descartar
/// (`PersistentAgentChangeLog.reject`) y Aplicar (`confirm`). Ya resuelto, dice cómo quedó.
struct ChatChangeCard: View {
    let model: ChatModel
    let changeID: UUID

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let card = model.card(changeID) {
            let proposed = model.change(changeID)?.status == .proposed
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(card.byline).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                    if proposed, let attribution = model.attribution(changeID) {
                        Text(attribution).cenitText(.meta)
                    }
                    Text(card.title).cenitFont(.rowTitle)
                    if let detail = card.detail {
                        Text(detail).cenitFont(.supporting).foregroundStyle(CenitColor.secondaryLabel)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                if let problem = model.problems[changeID] {
                    Text(problem).cenitFont(.meta).foregroundStyle(CenitColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if proposed { buttons }
            }
            .padding(CenitSpacing.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CenitColor.card, in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        }
    }

    private var buttons: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
        let motion = CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)
        return layout {
            // Lo que mide: con dos mitades iguales, en el Duo cerrado «Aplicar el cambio» se encogía.
            Button { withAnimation(motion) { model.discard(changeID) } } label: {
                Text("Descartar").frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil)
            }
            .buttonStyle(.cenitCapsule(.secondary, size: .compact, fullWidth: typeSize.isAccessibilitySize))
            .accessibilityHint(Text("No se cambia nada"))
            Button { withAnimation(motion) { model.apply(changeID) } } label: {
                Text("Aplicar el cambio").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cenitCapsule(.primary, size: .compact, fullWidth: true, wraps: true))
            .accessibilityHint(Text("Aplica el cambio en tus rutinas"))
        }
    }
}
