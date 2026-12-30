import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import CenitCore
import CenitDesign
import CenitImport

/// Importar plan v3: de dónde viene, con tu IA, desde otra app y revisa tu plan. Se abre a pantalla completa desde Hoy y
/// Entrenar. Nada se guarda sin pasar por "Revisa tu plan".
struct ImportFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: ImportModel
    private let programSink: any ProgramSink
    private let onSaved: (ImportSaveResult) -> Void

    /// - Parameters:
    ///   - programSink: dónde va el programa de un plan con semanas (en la app, `EnrollingProgramSink`).
    init(model: ImportModel, programSink: any ProgramSink = PendingProgramSink(), onSaved: @escaping (ImportSaveResult) -> Void = { _ in }) {
        _model = State(initialValue: model)
        self.programSink = programSink
        self.onSaved = onSaved
    }

    /// Ancho de lectura en tamaño regular (iPad, iPhone Duo abierto).
    static let regularWidth: CGFloat = CenitWidth.form

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                ImportHeader(model: model, onCancel: { dismiss.closingKeyboard() })
                Group {
                    switch model.step {
                    case .origin: ImportOriginStep(model: model)
                    case .ai: ImportAIStep(model: model, scroll: proxy)
                    case .file: ImportFileStep(model: model, scroll: proxy)
                    case .review: ImportReviewStep(model: model, programSink: programSink, onSaved: { result in
                        onSaved(result)
                        dismiss.closingKeyboard()
                    })
                    }
                }
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            }
            .padding(.horizontal, CenitSpacing.screenMargin)
            .padding(.top, CenitSpacing.item)
            .padding(.bottom, CenitSpacing.screenBottom)
            .frame(maxWidth: sizeClass == .regular ? Self.regularWidth : .infinity)
            .frame(maxWidth: .infinity)
            .animation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion), value: model.step)
        }
        .id(model.step)
        // `-cenitScroll fondo`: las capturas de la parte de abajo.
        .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
        }
        .cenitBalancedEdges()
        .cenitScreenBackground(ground: true)
        .foregroundStyle(CenitColor.label)
    }
}

// MARK: - Cabecera

/// "Cancelar" o "Atrás" y la barra de tres pasos (traer, revisar, guardar).
private struct ImportHeader: View {
    let model: ImportModel
    var onCancel: () -> Void

    /// La barra de pasos del diseño: 96 de ancho, tres tramos de 4.
    private static let barWidth: CGFloat = 96
    /// El alto de cada tramo de la barra.
    private static let barHeight: CGFloat = 4

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con letra de accesibilidad el botón y la barra no caben en una línea: van uno sobre otro.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.item))
            : AnyLayout(ZStackLayout())
        return layout {
            HStack {
                // Como el resto de la app: atrás es el redondo con chevrón; cerrar, el redondo con equis.
                if model.step == .origin || model.isShared {
                    RoundIconButton(Text("Cerrar la importación"), systemImage: CenitSymbol.close, action: onCancel)
                } else {
                    RoundIconButton(Text("Atrás"), systemImage: "chevron.left") { model.back() }
                }
                Spacer()
            }
            .frame(minHeight: CenitButtonHeight.compact)
            // Una rutina que te pasaron no tiene pasos: se revisa y se guarda.
            if !model.isShared { HStack(spacing: CenitSpacing.line) {
                ForEach(0..<3, id: \.self) { index in
                    RoundedRectangle(cornerRadius: CenitRadius.tick)
                        .fill(index <= model.progressIndex ? CenitColor.label : CenitColor.Chart.track.color)
                        .frame(height: Self.barHeight)
                }
            }
            .frame(width: Self.barWidth)
            .accessibilityElement()
            .accessibilityLabel(Text(ImportText.stepLabel(model.progressIndex))) }
        }
    }
}

/// Título grande y la línea de apoyo de cada paso.
struct ImportTitle: View {
    let title: Text
    let subtitle: Text

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            title.cenitText(.screenTitle).accessibilityAddTraits(.isHeader)
            subtitle.cenitText(.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, CenitSpacing.inline)
    }
}

/// Un paso numerado ("1  Traes el plan").
private struct NumberedRow<Detail: View>: View {
    let number: Int
    let title: Text
    var titleWeight: Font.Weight? = nil
    var detail: Detail

    init(number: Int, title: Text, titleWeight: Font.Weight? = nil, @ViewBuilder detail: () -> Detail) {
        self.number = number
        self.title = title
        self.titleWeight = titleWeight
        self.detail = detail()
    }

    @ScaledMetric(relativeTo: .body) private var numberWidth: CGFloat = 28

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.group) {
            Text(number.formatted())
                .cenitText(.supporting, weight: .semibold, numeric: true)
                .frame(width: numberWidth, alignment: .leading)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                title.cenitFont(.bodyText, weight: titleWeight)
                    .fixedSize(horizontal: false, vertical: true)
                detail
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, CenitSpacing.inline)
        .accessibilityElement(children: .combine)
    }
}

extension NumberedRow where Detail == EmptyView {
    init(number: Int, title: Text) { self.init(number: number, title: title) { EmptyView() } }
}

// MARK: - De dónde viene

private struct ImportOriginStep: View {
    let model: ImportModel
    @Environment(\.dynamicTypeSize) private var typeSize

    /// La tarjeta del diseño mide 176 de alto mínimo.
    @ScaledMetric(relativeTo: .body) private var cardHeight: CGFloat = 176
    /// El círculo del ícono crece con la letra: el ícono se salía de él y de la tarjeta.
    @ScaledMetric(relativeTo: .body) private var symbolCircle: CGFloat = CenitButtonHeight.round

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            ImportTitle(title: Text("Importar plan"), subtitle: Text("Arma una rutina o trae tu historial. Revisa los datos antes de guardar."))
            // Dos columnas del mismo alto (una sola con letra de accesibilidad).
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
                : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.item))
            layout {
                // Sin chispas para la IA: una conversación dice lo que pasa (le pides el plan a tu chat).
                card(symbol: "bubble.left.and.text.bubble.right", title: Text("Con tu IA"),
                     subtitle: Text("Pídele un plan a ChatGPT, Claude o Gemini, o que convierta el que ya tienes")) { model.go(.ai) }
                card(symbol: "arrow.down.doc", title: Text("Otra app"),
                     subtitle: Text("Tu historial y rutinas de Strong o Hevy, en un archivo CSV")) { model.go(.file) }
            }
            .fixedSize(horizontal: false, vertical: true)
            // Del título de sección a su contenido, 12 (`group`); las líneas cortas, sin punto.
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                Text("Así funciona").cenitText(.sectionTitle).accessibilityAddTraits(.isHeader)
                NumberedRow(number: 1, title: Text("Traes el plan")) { detail(Text("De tu IA o de otra app")) }
                NumberedRow(number: 2, title: Text("Curlift lo lee y tú lo revisas")) { detail(Text("Lo que no esté claro te lo pregunta")) }
                NumberedRow(number: 3, title: Text("Guardas lo que elegiste")) { detail(Text("Programa, rutinas o historial")) }
            }
            .padding(.horizontal, CenitSpacing.inline)
        }
    }

    private func detail(_ text: Text) -> some View {
        text.cenitText(.meta).fixedSize(horizontal: false, vertical: true)
    }

    private func card(symbol: String, title: Text, subtitle: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                Image(systemName: symbol)
                    .cenitIcon(.inButton)
                    .frame(width: symbolCircle, height: symbolCircle)
                    .background(CenitColor.fill, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    title.cenitText(.rowTitle)
                    subtitle.cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(CenitSpacing.cardPadding)
            .frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: .infinity, alignment: .topLeading)
            .cenitSurface(.card)
            .contentShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Con tu IA

private struct ImportAIStep: View {
    @Bindable var model: ImportModel
    /// Para llevar a la vista "Leer" al escribir y el error al leer (si no, quedan bajo el teclado o el pliegue).
    let scroll: ScrollViewProxy
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL
    @State private var showsPrompt = false
    @State private var showsEditor = false
    @FocusState private var editorFocused: Bool

    /// Las IA del paso 2: ChatGPT, Claude y Gemini.
    private static let assistants: [(name: String, url: String)] = [
        ("ChatGPT", "https://chatgpt.com/"), ("Claude", "https://claude.ai/new"), ("Gemini", "https://gemini.google.com/app"),
    ]

    @ScaledMetric(relativeTo: .body) private var pasteHeight: CGFloat = 120

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            ImportTitle(title: Text("Con tu IA"), subtitle: Text("ChatGPT, Claude o Gemini arma tu plan. Curlift lo lee."))
            step(1, Text("Copia las instrucciones"), Text("Solo se copian instrucciones. Tu IA recibirá lo que pegues y envíes en su chat.")) {
                promptCard
            }
            step(2, Text("Pégalas en tu IA"),
                 Text("Agrega tu objetivo, tus días y tu equipo. O pega el plan que ya tienes para que lo convierta.")) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CenitSpacing.item) { assistantButtons }
                    VStack(alignment: .leading, spacing: CenitSpacing.item) { assistantButtons }
                }
            }
            step(3, Text("Trae su respuesta"), Text("Copia lo que te responda y vuelve.")) {
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    if showsEditor { editor } else { pasteArea }
                    readStatus.id(Self.statusID)
                }
            }
        }
        .onAppear {
            showsEditor = model.focusEditor || !model.pastedText.isEmpty
            if case .failed = model.readState { reveal(Self.statusID) }
            else if showsEditor && !model.focusEditor { reveal(Self.actionsID) }
        }
        .sheet(isPresented: $showsPrompt) { PromptSheet(prompt: model.prompt, onCopy: copyPrompt) }
        .onChange(of: editorFocused) { _, focused in
            if focused { reveal(Self.actionsID) }
        }
        .onChange(of: model.readState) { _, state in
            if case .failed = state { reveal(Self.statusID) }
        }
    }

    private static let actionsID = "importar.leer"
    private static let statusID = "importar.estado"

    /// Desplaza hasta `id` cuando el teclado ya subió.
    private func reveal(_ id: String) {
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { scroll.scrollTo(id, anchor: .bottom) }
        }
    }

    private func readDraft() {
        editorFocused = false
        let text = model.pastedText
        Task { await model.read(text) }
    }

    private var canRead: Bool {
        !model.pastedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !model.isReading
    }

    private func step<Content: View>(_ number: Int, _ title: Text, _ detail: Text, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.group) {
            Text(number.formatted())
                .cenitFont(.rowNumber)
                .foregroundStyle(CenitColor.secondaryLabel)
                .frame(minWidth: Self.numberColumn, alignment: .leading)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CenitSpacing.group) {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    title.cenitText(.rowTitle).accessibilityAddTraits(.isHeader)
                    detail.cenitText(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                }
                content()
            }
        }
        .padding(.horizontal, CenitSpacing.inline)
    }

    /// La columna del número de cada paso.
    private static let numberColumn: CGFloat = 28

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            Text("Eres mi entrenador. Arma mi plan (o convierte el que te pegue) y entrégalo solo como un bloque de código con este formato: nombre, semanas, días con su tipo y, por ejercicio, series, reps, peso y cómo sube…")
                .cenitText(.meta)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(Text("Vista previa de las instrucciones"))
            ViewThatFits(in: .horizontal) {
                HStack { seeAll; Spacer(minLength: CenitSpacing.item); copyButton }
                VStack(alignment: .leading, spacing: CenitSpacing.item) { copyButton; seeAll }
            }
        }
        .padding(CenitSpacing.cardPadding)
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
    }

    private var seeAll: some View {
        Button { showsPrompt = true } label: {
            Text("Ver todo").cenitText(.supporting)
                .frame(minWidth: CenitButtonHeight.compact, minHeight: CenitButtonHeight.compact)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var copyButton: some View {
        Button(action: copyPrompt) {
            Label {
                if model.promptCopied { Text("Copiadas") } else { Text("Copiar instrucciones") }
            } icon: {
                Image(systemName: model.promptCopied ? "checkmark" : "doc.on.doc")
            }
        }
        .buttonStyle(.cenitCapsule(.primary, size: .compact, wraps: true))
        .sensoryFeedback(.success, trigger: model.promptCopied) { _, new in new }
    }

    @ViewBuilder
    private var assistantButtons: some View {
        ForEach(Self.assistants, id: \.name) { assistant in
            Button {
                if let url = URL(string: assistant.url) { openURL(url) }
            } label: {
                Text(verbatim: assistant.name)
            }
            .buttonStyle(.cenitCapsule(.secondary, size: .compact, wraps: true))
            .accessibilityHint(Text("Abre \(assistant.name)"))
        }
    }

    private var pasteArea: some View {
        VStack(spacing: CenitSpacing.item) {
            // PasteButton de Apple: pega sin el aviso "¿Permitir pegar?" de iOS. Con UIPasteboard, decir que no (o el
            // simulador) devolvía vacío y salía "No encontramos un plan" aunque el plan estuviera copiado.
            PasteButton(payloadType: String.self) { strings in
                let text = strings.joined(separator: "\n")
                Task { await readPasted(text) }
            }
            .labelStyle(.titleOnly)
            .controlSize(.large)
            .buttonBorderShape(.capsule)
            .tint(CenitColor.fill)
            .disabled(model.isReading)
            Button {
                showsEditor = true
                editorFocused = true
            } label: {
                Text("Escribe o pega el plan")
                    .cenitText(.meta)
                    .frame(minHeight: CenitButtonHeight.minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.isReading)
        }
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, minHeight: pasteHeight)
        .overlay {
            RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                .strokeBorder(CenitColor.separator, lineWidth: CenitStroke.hairline)
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            TextEditor(text: $model.pastedText)
                .disabled(model.isReading)
                .focused($editorFocused)
                .onAppear {
                    if model.focusEditor {
                        model.focusEditor = false
                        editorFocused = true
                    }
                }
                .cenitFont(.meta)
                .scrollContentBackground(.hidden)
                .padding(CenitSpacing.group)
                .frame(minHeight: pasteHeight * 1.5)
                .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                .accessibilityLabel(Text("La respuesta de tu IA"))
                // Sobre el teclado: "Leer" siempre a la mano y el botón para bajarlo.
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Button {
                            editorFocused = false
                        } label: {
                            Label { Text("Bajar el teclado") } icon: { Image(systemName: "keyboard.chevron.compact.down") }
                        }
                        Spacer()
                        Button("Leer", action: readDraft)
                            .fontWeight(.semibold)
                            .disabled(!canRead)
                    }
                }
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.item))
                : AnyLayout(HStackLayout(spacing: CenitSpacing.item))
            layout {
                Button("Leer", action: readDraft)
                    .buttonStyle(.cenitCapsule(.primary, size: .compact, wraps: true))
                    .disabled(!canRead)
                Button("Cerrar sin leer") {
                    editorFocused = false
                    showsEditor = false
                }
                .buttonStyle(.cenitCapsule(.secondary, size: .compact, wraps: true))
            }
            .disabled(model.isReading)
            .id(Self.actionsID)
        }
    }

    @ViewBuilder
    private var readStatus: some View {
        switch model.readState {
        case .idle: EmptyView()
        case .reading(let kind):
            HStack(spacing: CenitSpacing.item) {
                ProgressView()
                switch kind {
                case .localModel: Text("Leyendo con Apple Intelligence…")
                case .externalModel: Text("Leyendo con tu proveedor…")
                default: Text("Leyendo…")
                }
            }
            .cenitText(.meta)
            .accessibilityElement(children: .combine)
        case .failed(let error):
            ImportNotice(text: Text(ImportText.readError(error))) {
                if case .modelUnavailable = error {
                    Text("Copia las instrucciones y pégalas en tu IA: así te entrega el plan como Curlift lo lee.")
                        .cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(action: copyPrompt) {
                        if model.promptCopied { Text("Copiadas") } else { Text("Copiar instrucciones") }
                    }
                    .buttonStyle(.cenitCapsule(.primary, size: .compact, wraps: true))
                } else if case .syntax = error {
                    Text("Pídele a tu IA que revise el bloque y vuelve a pegarlo.")
                        .cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func copyPrompt() {
        UIPasteboard.general.string = model.prompt
        model.promptCopied = true
    }

    private func readPasted(_ text: String) async {
        guard !text.isEmpty else {
            model.readState = .failed(.nothingFound)
            return
        }
        await model.read(text)
    }
}

/// Un aviso dentro de un paso: el texto y lo que se puede hacer.
struct ImportNotice<Actions: View>: View {
    let text: Text
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.item) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                text.fixedSize(horizontal: false, vertical: true)
            }
            .cenitFont(.supporting)
            actions
        }
        .padding(CenitSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

/// "Ver todo": las instrucciones completas, para leerlas o copiarlas.
private struct PromptSheet: View {
    let prompt: String
    var onCopy: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        CenitSheetScreen(Text("Las instrucciones"), subtitle: Text("Pégalas en tu IA y agrega tu objetivo, tus días y tu equipo."),
                         fit: .large, background: CenitColor.background, pinned: true) {
            HoySheetClose { dismiss.closingKeyboard() }
        } content: {
            Text(verbatim: prompt)
                .cenitFont(.meta)
                .monospaced()
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(CenitSpacing.cardPadding)
                .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
        } footer: {
            Button {
                onCopy()
                dismiss.closingKeyboard()
            } label: {
                Label("Copiar instrucciones", systemImage: "doc.on.doc")
            }
            .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
        }
    }
}

// MARK: - Desde otra app

private struct ImportFileStep: View {
    @Bindable var model: ImportModel
    let scroll: ScrollViewProxy
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picking = false
    private static let resultID = "importar.archivo.resultado"

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.stack) {
            ImportTitle(title: Text("Desde otra app"), subtitle: Text("Trae tu historial y tus rutinas de Strong o Hevy."))
            SegmentedCapsule(selection: $model.fromApp, options: CSVApp.allCases.map { .init($0, title: Text(verbatim: $0.displayName)) })
                .accessibilityLabel(Text("App de origen"))
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                Text("Exporta tu archivo en \(model.fromApp.displayName)")
                    .cenitText(.rowTitle)
                    .padding(.bottom, CenitSpacing.inline)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(exportSteps.enumerated()), id: \.offset) { index, text in
                    NumberedRow(number: index + 1, title: text)
                }
            }
            .padding(.horizontal, CenitSpacing.inline)
            Group {
                if let file = model.file {
                    picked(file)
                } else if model.needsFileUnit {
                    ImportNotice(text: Text(ImportText.readError(.missingWeightUnit))) {
                        Button("Kilogramos (kg)") { model.chooseFileUnit(.kilograms) }
                            .buttonStyle(.cenitCapsule(.secondary, size: .primary, fullWidth: true, wraps: true))
                        Button("Libras (lb)") { model.chooseFileUnit(.pounds) }
                            .buttonStyle(.cenitCapsule(.secondary, size: .primary, fullWidth: true, wraps: true))
                        chooseAnother
                    }
                } else { pickButton }
            }
            .disabled(model.fileTask != nil)
            .id(Self.resultID)
        }
        .onChange(of: model.fileResult, initial: true) { _, result in
            guard result != nil else { return }
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
                scroll.scrollTo(Self.resultID, anchor: .top)
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText, .text]) { result in
            guard case .success(let url) = result else {
                if case .failure(let error) = result, (error as? CocoaError)?.code != .userCancelled {
                    model.chooseFileUnit(nil)
                    model.file = nil
                    model.fileError = .unknownCSV
                }
                return
            }
            model.pick(url)
        }
    }

    private var exportSteps: [Text] {
        switch model.fromApp {
        case .strong: [Text("Abre Strong y ve a Perfil"), Text("Toca el engrane de Ajustes"), Text("Toca «Exportar datos»"),
                       Text("Guárdalo en Archivos")]
        case .hevy: [Text("Abre Hevy y ve a Perfil"), Text("Toca Ajustes"),
                     Text("Toca «Exportar e importar datos» y luego «Exportar entrenamientos»"), Text("Guárdalo en Archivos")]
        }
    }

    private var pickButton: some View {
        VStack(spacing: CenitSpacing.item) {
            Button { picking = true } label: {
                Label("Elegir el archivo", systemImage: "folder.badge.plus")
            }
            .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
            Text("Se abre Archivos. Elige el CSV que exportaste de \(model.fromApp.displayName).")
                .cenitText(.meta)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            if let error = model.fileError {
                ImportNotice(text: Text(ImportText.readError(error))) { EmptyView() }
            }
        }
    }

    private func picked(_ file: ImportModel.PickedFile) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            HStack(spacing: CenitSpacing.group) {
                Image(systemName: "doc.text")
                    .cenitIcon(.inButton)
                    .frame(width: CenitButtonHeight.compact, height: CenitButtonHeight.compact)
                    .background(CenitColor.card, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(verbatim: file.name).cenitText(.rowTitle).fixedSize(horizontal: false, vertical: true)
                    TrainingSummaryText(ImportText.fileSummary(file.summary)).cenitText(.meta, numeric: true)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .cenitListRow()
            .padding(.horizontal, CenitSpacing.rowInset)
            .background(CenitColor.fill, in: RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
            .accessibilityElement(children: .combine)
            .contextMenu { Button("Elegir otro archivo") { picking = true } }

            if let expected = model.expectedApp {
                Text("Elegiste \(expected.displayName). El archivo tiene formato de \(file.summary.app.displayName).")
                    .cenitText(.meta).fixedSize(horizontal: false, vertical: true)
            }
            // La receta de lista con interruptores (sistema §8: `MonoToggle` en una lista pasa a `CenitListRow(isOn:)`).
            CenitRowGroup(Text("Qué traer")) {
                CenitListRow(Text("Historial"), detail: Text("Tus \(file.summary.workouts) sesiones: récords, progreso y constancia"),
                             isOn: $model.bringHistory)
                    .disabled(file.plan.history.isEmpty)
                CenitListRow(Text("Rutinas"), detail: Text("Las \(file.summary.routines) que haces en \(file.summary.app.displayName)"),
                             isOn: $model.bringRoutines)
                    .disabled(file.plan.routines.isEmpty)
            }
            Button("Revisar") { model.reviewFile() }
                .buttonStyle(.cenitCapsule(.primary, size: .primary, fullWidth: true, wraps: true))
                .disabled(!model.canReviewFile)
            chooseAnother
        }
    }

    private var chooseAnother: some View {
        Button { picking = true } label: {
            Text("Elegir otro archivo").cenitText(.supporting, weight: .semibold)
                .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.compact)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
