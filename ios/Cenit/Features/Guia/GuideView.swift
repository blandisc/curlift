import SwiftUI
import CenitDesign

/// «Cómo usar Curlift»: por lo que quieres hacer. Cada bloque lleva a su capítulo; ahí cada tema se explica con la parte de
/// la app de la que habla, moviéndose sola, y se puede tocar.
struct GuideView: View {
    var onBack: () -> Void
    var onTopic: (GuideTopic) -> Void

    @State private var isSearching = false
    private let book = GuideBook.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CenitPushedHeader(Text("Cómo usar Curlift"), backLabel: Text("Volver"), onBack: onBack)
                    .padding(.horizontal, CenitSpacing.screenMargin)
                    .padding(.bottom, CenitSpacing.headerGap)
                searchButton.padding(.horizontal, GuideLayout.margin)
                ForEach(book.groups.filter { $0.id != GuideGroup.tricks && !book.topics(in: $0.id).isEmpty }) { group in
                    GuideCoverBlock(group: group) { open(group) }
                }
                tricks
                if SupportMail.url != nil {
                    let ask = String(localized: "¿Algo más? Escríbenos a \(SupportMail.address).")
                    Text(verbatim: ask)
                        .cenitText(.meta)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .guideWholeWords(ask, .meta)
                        .padding(GuideLayout.margin)
                }
            }
            .padding(.bottom, CenitSpacing.screenBottom)
            .frame(maxWidth: CenitWidth.today)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(DemoClock.scrollTarget == "fondo" ? .bottom : .top)
        .scrollIndicators(.hidden)
        .foregroundStyle(CenitColor.label)
        .cenitBalancedEdges()
        .cenitPushedPage()
        .ownHeader()
        .guideSearch(isPresented: $isSearching, onTopic: onTopic)
    }

    private static let title: CGFloat = 48
    private static let searchHeight: CGFloat = 54

    private func open(_ group: GuideGroup) {
        if let first = book.topics(in: group.id).first { onTopic(first) }
    }

    private var searchButton: some View {
        Button { isSearching = true } label: {
            HStack(spacing: CenitSpacing.item) {
                Image(systemName: "magnifyingglass").cenitIcon(.inButton)
                Text("¿Qué quieres hacer?").cenitFont(.bodyText)
                Spacer(minLength: 0)
            }
            .foregroundStyle(CenitColor.secondaryLabel)
            .padding(.horizontal, CenitSpacing.controlPadding)
            .frame(minHeight: Self.searchHeight)
            .background(CenitFill(), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.cenitPress)
        .accessibilityIdentifier("guia.buscar")
    }

    /// El último bloque va al revés: es la lista corta de lo que casi nadie descubre solo.
    @ViewBuilder
    private var tricks: some View {
        if let group = book.groups.first(where: { $0.id == GuideGroup.tricks }) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: group.title.here).guideDisplay(Self.title).accessibilityAddTraits(.isHeader)
                Text(verbatim: group.subtitle.here).cenitFont(.supporting).opacity(CenitAlpha.guide).padding(.bottom, CenitSpacing.controlPadding)
                ForEach(book.topics(in: group.id)) { topic in
                    Button { onTopic(topic) } label: {
                        HStack(spacing: CenitSpacing.group) {
                            Text(verbatim: topic.title.here).cenitFont(.cardTitle).multilineTextAlignment(.leading)
                                .guideWholeWords(topic.title.here, .cardTitle)
                            Image(systemName: "chevron.right").cenitIcon(.chevron)
                        }
                        .padding(.vertical, CenitSpacing.item)
                        .frame(minHeight: Self.searchHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cenitPress)
                    .overlay(alignment: .top) { Rectangle().fill(CenitColor.onPrimaryAction.opacity(CenitAlpha.tint)).frame(height: CenitStroke.separator) }
                }
            }
            .foregroundStyle(CenitColor.onPrimaryAction)
            .padding(.horizontal, GuideLayout.margin)
            .padding(.vertical, CenitSpacing.screenBottom)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CenitColor.primaryAction)
            .padding(.top, CenitSpacing.block)
        }
    }
}

extension GuideGroup {
    static let tricks = "trucos"
}

enum GuideLayout {
    static let margin: CGFloat = 20
    static let stage: CGFloat = 348
    static let tryStage: CGFloat = 350
    static let tallestStage: CGFloat = 450
    /// Lo menos que mide el escenario en una pantalla baja, y cuánto de la pantalla ocupa.
    static let smallestStage: CGFloat = 230
    static let stageShare: CGFloat = 0.46
    /// Desde este ancho, el escenario va a un lado de la lista.
    static let sideBySide: CGFloat = 640

    static func stage(in size: CGSize, isSide: Bool) -> CGFloat {
        isSide ? min(size.height - margin, tallestStage) : min(stage, max(smallestStage, size.height * stageShare))
    }
}

/// Las letras grandes de la portada, más altas que cualquier título de la app.
private struct GuideDisplay: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 48
    let base: CGFloat
    private static let tracking: CGFloat = -0.045
    private static let largest: CGFloat = 1.5

    func body(content: Content) -> some View {
        let points = base * min(Self.largest, size / 48)
        content.font(.system(size: points, weight: .bold)).tracking(points * Self.tracking) // diseño: libre — la portada
            .lineSpacing(0)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    fileprivate func guideDisplay(_ size: CGFloat) -> some View { modifier(GuideDisplay(base: size)) }

    /// Un dibujo más ancho que la pantalla sigue de largo y se corta en la orilla, sin ensanchar la página.
    fileprivate func guideRunsOff() -> some View { frame(minWidth: 0, maxWidth: .infinity, alignment: .leading) }
}

// MARK: - Los bloques de la portada

private struct GuideCoverBlock: View {
    let group: GuideGroup
    let onOpen: () -> Void

    private static let subtitleTop = CenitSpacing.inline

    var body: some View {
        // El dibujo es adorno: se toca el bloque completo y VoiceOver lee su título.
        Button(action: onOpen) {
            let isWatch = group.id == "reloj"
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: Self.subtitleTop) {
                    HStack(spacing: CenitSpacing.item) {
                        Text(verbatim: group.title.here).cenitFont(.screenTitle).foregroundStyle(CenitColor.label)
                            .guideWholeWords(group.title.here, .screenTitle)
                        Image(systemName: "chevron.right").cenitIcon(.inButton)
                    }
                    Text(verbatim: group.subtitle.here).cenitFont(.bodyText).foregroundStyle(CenitColor.secondaryLabel)
                        .guideWholeWords(group.subtitle.here, .bodyText)
                    Text("Ejemplo").cenitText(.meta).guideWholeWords(String(localized: "Ejemplo"), .meta)
                        .padding(.top, CenitSpacing.item)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, GuideLayout.margin)
                .padding(.trailing, GuideLayout.margin)
                .padding(.trailing, isWatch ? CenitWatchDrawing.size.width : 0)
                .padding(.trailing, isWatch ? CenitSpacing.item : 0)
                if !isWatch {
                    GuideCoverDrawing(group: group.id).allowsHitTesting(false).padding(.top, CenitSpacing.inline)
                }
            }
            .frame(maxWidth: .infinity, minHeight: isWatch ? Self.watchBlock : 0, alignment: .topLeading)
            .overlay(alignment: .topTrailing) {
                if isWatch { GuideCoverDrawing(group: group.id).allowsHitTesting(false).padding(.trailing, GuideLayout.margin) }
            }
            .padding(.top, CenitSpacing.block)
            .clipped()
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(group.title.here). \(group.subtitle.here)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("guia.\(group.id)")
    }

    private static let watchBlock = CenitWatchDrawing.size.height
}

private struct GuideCoverDrawing: View {
    let group: String
    @State private var player = GuideCoverDrawing.demo

    private static var demo: GuidePlayer {
        GuidePlayer(GuideScript.of("anotar") ?? GuideScript(tone: .type(.empuje), piece: GuideSession(), beats: []), mode: .guide)
    }

    private static let stage: CGFloat = 338
    private static let shape: CGFloat = 62
    private static let bar: CGFloat = 120
    private static let small: CGFloat = 0.62
    private static let ring: CGFloat = 6
    private static let time: CGFloat = 178
    private static let timeHeight: CGFloat = 132
    private static let coverHeight: CGFloat = 178
    private static let chart: CGFloat = 150
    private static let day: CGFloat = 26

    var body: some View {
        switch group {
        case "base":
            GuideStageView(player: player, height: Self.stage, isStill: true)
                .padding(.horizontal, GuideLayout.margin)
        case "entreno": shapes(TrainingType.empuje)
        case "descanso":
            Text(verbatim: "2:00").guideDisplay(Self.time).foregroundStyle(TrainingType.tiron.color).lineLimit(1).fixedSize()
                .dynamicTypeSize(.large)
                .frame(height: Self.timeHeight, alignment: .center)
                .guideRunsOff()
                .padding(.leading, CenitSpacing.group)
                .clipped()
        case "plan":
            HStack(spacing: CenitSpacing.item) {
                ForEach([GuideRoutine.legs, .pull, .full], id: \.self) { routine in
                    VStack(alignment: .leading) {
                        Maniqui(key: routine.figure.rawValue, moves: false).frame(maxWidth: .infinity, maxHeight: .infinity)
                        routine.name.cenitFont(.rowTitle).foregroundStyle(CenitColor.label).lineLimit(2).minimumScaleFactor(CenitShrink.tight)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(CenitSpacing.item)
                    .frame(maxWidth: .infinity, alignment: .bottomLeading)
                    .frame(height: Self.coverHeight, alignment: .bottomLeading)
                    .background(routine.type.tint(.selected), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .padding(.horizontal, GuideLayout.margin)
            .fixedSize(horizontal: false, vertical: true)
        case "progreso":
            GuideLine(values: GuideSeries.bench, color: TrainingType.tiron.color, selected: GuideSeries.bench.count - 1, markColor: CenitColor.Topic.record)
                .frame(height: Self.chart).padding(.horizontal, CenitSpacing.group)
        case "reloj":
            CenitWatchDrawing(.init(title: String(localized: "Serie \(3) de \(4)"), exercise: String(localized: GuideExercise.bench.name),
                                    number: GuideText.mass(60), note: "× 10", button: String(localized: "Hecha"), sets: 4, share: 0.5),
                              color: TrainingType.empuje.color, scale: 1)
        case "datos":
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CenitSpacing.inline), count: 7), spacing: CenitSpacing.inline) {
                ForEach(GuideHistory.december.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                        .fill(GuideHistory.december[index].map { AnyShapeStyle($0.type.color) } ?? AnyShapeStyle(CenitFill()))
                        .frame(height: Self.day)
                }
            }
            .padding(.horizontal, GuideLayout.margin)
        default: assistant
        }
    }

    /// Las siete formas de los tipos de serie, en grande.
    private func shapes(_ type: TrainingType) -> some View {
        HStack(spacing: CenitSpacing.item) {
            Circle().fill(type.color).frame(width: Self.shape * Self.small, height: Self.shape * Self.small)
            Circle().strokeBorder(type.color, lineWidth: Self.ring).frame(width: Self.shape, height: Self.shape)
            half(type, .vertical)
            RoundedRectangle(cornerRadius: Self.shape / 3, style: .continuous).fill(type.color).frame(width: Self.shape, height: Self.shape)
            UnevenRoundedRectangle(topLeadingRadius: CenitRadius.tight, bottomLeadingRadius: Self.shape / 2, bottomTrailingRadius: Self.shape / 2,
                                   topTrailingRadius: CenitRadius.tight).fill(type.color).frame(width: Self.shape, height: Self.shape)
            half(type, .horizontal)
            Capsule().fill(type.color).frame(width: Self.bar, height: Self.shape)
        }
        .fixedSize()
        .padding(.leading, GuideLayout.margin)
        .guideRunsOff()
    }

    private func half(_ type: TrainingType, _ axis: Axis) -> some View {
        Circle().fill(CenitFill())
            .overlay(alignment: axis == .vertical ? .bottom : .leading) {
                Rectangle().fill(type.color).frame(width: axis == .vertical ? Self.shape : Self.shape / 2, height: axis == .vertical ? Self.shape / 2 : Self.shape)
            }
            .clipShape(Circle())
            .frame(width: Self.shape, height: Self.shape)
    }

    private var assistant: some View {
        let ask = Text(GuideAsk.text)
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            ChatBubble(ask, accessibilityLabel: ask).frame(maxWidth: .infinity, alignment: .trailing)
            CenitAdaptiveRow {
                GuideFigure(exercise: GuideAsk.exercise)
                GuideSetsChange()
                Text("Espera tu sí").cenitText(.supporting).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(CenitSpacing.group)
            .background(CenitFill(), in: RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        }
        .padding(.horizontal, GuideLayout.margin)
    }
}

// MARK: - Un capítulo

/// Los temas de un grupo: arriba, la pieza de la app que se mueve; abajo, las preguntas, con una abierta.
struct GuideChapterView: View {
    let topicID: String
    var onBack: () -> Void

    @State private var current: GuideTopic?
    @State private var player: GuidePlayer?
    @State private var tried: GuideTopic?
    @State private var isSearching = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let book = GuideBook.shared

    var body: some View {
        VStack(spacing: 0) {
            if let current, let group = book.groups.first(where: { $0.id == current.group }) {
                header(group)
                GeometryReader { proxy in
                    let isSide = proxy.size.width >= GuideLayout.sideBySide
                    let layout = isSide ? AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.stack)) : AnyLayout(VStackLayout(spacing: 0))
                    layout {
                        if let player {
                            GuideStageView(player: player, height: GuideLayout.stage(in: proxy.size, isSide: isSide))
                                .guideScene(current.id)
                                .padding(.horizontal, GuideLayout.margin)
                        }
                        list(group, current)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(CenitColor.label)
        .cenitBalancedEdges()
        .cenitPushedPage()
        .ownHeader()
        .onAppear { if current == nil, let topic = book.topic(topicID) { show(topic) } }
        #if DEBUG
        // `-cenitGuiaRecorre 3` (pruebas): abre todos los temas, uno cada tres segundos, para revisarlos de corrido.
        .task {
            let pace = LaunchFlags.double("cenitGuiaRecorre")
            guard pace > 0 else { return }
            for topic in book.topics.drop(while: { $0.id != topicID }).dropFirst() {
                guard (try? await Task.sleep(for: .seconds(pace))) != nil else { return }
                open(topic)
            }
        }
        #endif
        .guideSearch(isPresented: $isSearching) { open($0) }
        .sheet(item: $tried, onDismiss: { player?.start() }) { topic in
            GuideTryView(topic: topic, back: Text("Volver a la guía"))
        }
    }

    private func header(_ group: GuideGroup) -> some View {
        HStack(spacing: CenitSpacing.item) {
            RoundIconButton(Text("Volver"), systemImage: "chevron.left", action: onBack)
            Text(verbatim: group.title.here).cenitFont(.rowTitle).lineLimit(2).minimumScaleFactor(CenitShrink.standard).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            RoundIconButton(Text("Buscar"), systemImage: "magnifyingglass") { isSearching = true }
        }
        .padding(.horizontal, CenitSpacing.screenMargin)
        .padding(.top, CenitScreenHeader<EmptyView>.topInset)
        .padding(.bottom, CenitSpacing.item)
    }

    private func list(_ group: GuideGroup, _ current: GuideTopic) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(book.topics(in: group.id)) { topic in
                        GuideQuestion(topic: topic, isOpen: topic.id == current.id, step: player?.step ?? 0, color: player?.script.tone.color ?? CenitColor.label,
                                      onOpen: { open(topic) }, onStep: { player?.jump(to: $0) }, onTry: { player?.stop(); tried = topic })
                            .id(topic.id)
                    }
                    if let next = book.group(after: group.id), let first = book.topics(in: next.id).first {
                        Button { open(first) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                                    Text("Sigue").cenitText(.meta)
                                    Text(verbatim: next.title.here).cenitFont(.sectionTitle).foregroundStyle(CenitColor.label).multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: CenitSpacing.item)
                                Image(systemName: "chevron.right").cenitIcon(.inButton).foregroundStyle(CenitColor.label)
                            }
                            .frame(minHeight: CenitButtonHeight.session)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.cenitPress)
                        .padding(.top, CenitSpacing.stack)
                    }
                }
                .padding(.horizontal, GuideLayout.margin)
                .padding(.bottom, CenitSpacing.screenBottom)
            }
            .scrollIndicators(.hidden)
            .task(id: current.id) {
                // El renglón ya se abrió: la lista sube a donde quedó.
                guard (try? await Task.sleep(for: Self.settles)) != nil else { return }
                withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { proxy.scrollTo(current.id, anchor: .top) }
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.separator) }
    }

    private static let settles = Duration.milliseconds(120)

    private func open(_ topic: GuideTopic) {
        guard topic.id != current?.id else { player?.restart(); return }
        withAnimation(GuideRelay.moves(reduceMotion: reduceMotion)) { show(topic) }
    }

    private func show(_ topic: GuideTopic) {
        player?.stop()
        current = topic
        player = GuideScript.of(topic.id).map { GuidePlayer($0) }
    }
}

/// Una pregunta. Abierta, dice los pasos (el que se está viendo va marcado), la nota y «Pruébalo».
private struct GuideQuestion: View {
    let topic: GuideTopic
    let isOpen: Bool
    let step: Int
    let color: Color
    let onOpen: () -> Void
    let onStep: (Int) -> Void
    let onTry: () -> Void

    private static let row: CGFloat = 58
    private static let number: CGFloat = 16
    /// El fondo del paso sale un poco para que su texto quede a ras de la pregunta.
    private static let outdent: CGFloat = -8

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onOpen) {
                HStack(spacing: CenitSpacing.group) {
                    Text(verbatim: topic.title.here)
                        .cenitFont(isOpen ? .sectionTitle : .cardTitle, weight: isOpen ? .bold : nil)
                        .contentTransition(.identity)
                        .foregroundStyle(isOpen ? CenitColor.label : CenitColor.secondaryLabel)
                        .multilineTextAlignment(.leading)
                        .guideWholeWords(topic.title.here, isOpen ? .sectionTitle : .cardTitle)
                    if !isOpen { Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel) }
                }
                .padding(.vertical, CenitSpacing.item)
                .frame(minHeight: Self.row)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
            .accessibilityAddTraits(isOpen ? [.isHeader, .isSelected] : [])
            .accessibilityIdentifier("guia.tema.\(topic.id)")
            if isOpen { answer.transition(GuideRelay.arrival) }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.separator) }
    }

    private var answer: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                ForEach(topic.steps.indices, id: \.self) { index in
                    let isOn = index == step
                    Button { onStep(index) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.group) {
                            if topic.steps.count > 1 {
                                Text(verbatim: "\(index + 1)").cenitFont(.rowNumber).foregroundStyle(isOn ? color : CenitColor.secondaryLabel)
                                    .frame(minWidth: Self.number)
                            }
                            Text(verbatim: topic.steps[index].here).cenitFont(.bodyText)
                                .foregroundStyle(isOn ? CenitColor.label : CenitColor.secondaryLabel)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .guideWholeWords(topic.steps[index].here, .bodyText)
                        }
                        .padding(.horizontal, CenitSpacing.item)
                        .padding(.vertical, CenitSpacing.item)
                        .frame(minHeight: CenitButtonHeight.minTapTarget)
                        .background { if isOn { RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous).fill(CenitFill()) } }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cenitPress)
                    .accessibilityHint(Text("Lo enseña arriba"))
                }
            }
            .padding(.horizontal, Self.outdent)
            if let note = topic.note { Text(verbatim: note.here).cenitText(.supporting).fixedSize(horizontal: false, vertical: true) }
            CapsuleButton(.primary, fullWidth: true, action: onTry) { Text("Pruébalo") }
                .accessibilityIdentifier("guia.pruebalo")
        }
        .padding(.bottom, CenitSpacing.controlPadding)
    }
}

// MARK: - Pruébalo

/// La misma pieza sin nadie que la mueva: es tuya. Nada de lo que hagas aquí se guarda.
struct GuideTryView: View {
    let topic: GuideTopic
    let back: Text
    @State private var player: GuidePlayer?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let path = topic.place.here.components(separatedBy: " › ")
        ScrollView {
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                Button { dismiss.closingKeyboard() } label: {
                    HStack(spacing: CenitSpacing.item) {
                        Image(systemName: "chevron.left").cenitIcon(.inButton)
                        back.cenitFont(.rowTitle)
                    }
                    .frame(minHeight: CenitButtonHeight.minTapTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cenitPress)
                .accessibilityLabel(back)
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    Text(verbatim: path.last ?? "").cenitFont(.displayTitle).guideWholeWords(path.last ?? "", .displayTitle).accessibilityAddTraits(.isHeader)
                    if path.count > 1 { Text(verbatim: path.joined(separator: " › ")).cenitText(.supporting) }
                }
                if let player { GuideStageView(player: player, height: GuideLayout.tryStage) }
                Text("Prueba lo que quieras: aquí no se guarda nada.").cenitText(.supporting)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, GuideLayout.margin)
            .padding(.vertical, CenitSpacing.stack)
            .frame(maxWidth: CenitWidth.form)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(CenitColor.label)
        .cenitTallSheet(background: CenitColor.page, twoHeights: false)
        .onAppear { if player == nil { player = GuideScript.of(topic.id).map { GuidePlayer($0, mode: .free) } } }
    }
}

// MARK: - Buscar

extension View {
    /// La búsqueda de la guía encima de lo que se ve. Al escoger se cierra y avisa cuál.
    func guideSearch(isPresented: Binding<Bool>, onTopic: @escaping (GuideTopic) -> Void) -> some View {
        modifier(GuideSearchLayer(isPresented: isPresented, onTopic: onTopic))
    }
}

private struct GuideSearchLayer: ViewModifier {
    @Binding var isPresented: Bool
    let onTopic: (GuideTopic) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(isPresented)
            .overlay {
                if isPresented {
                    GuideSearchView { topic in
                        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { isPresented = false }
                        if let topic { onTopic(topic) }
                    }
                    .transition(reduceMotion ? .identity : GuideRelay.cover)
                }
            }
            .animation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion), value: isPresented)
    }
}

private struct GuideSearchView: View {
    /// Con nada, «Cancelar».
    let onClose: (GuideTopic?) -> Void
    @State private var query = LaunchFlags.string("cenitGuiaBusca") ?? ""
    @FocusState private var isFocused: Bool
    private let book = GuideBook.shared
    private static let row: CGFloat = 60

    var body: some View {
        let isEmpty = query.trimmingCharacters(in: .whitespaces).isEmpty
        let found = GuideSearch.results(query, in: book)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CenitSpacing.group) {
                SearchField(text: $query, prompt: Text("Mover, récord, reloj…")).focused($isFocused)
                RoundIconButton(Text("Cerrar la búsqueda"), systemImage: CenitSymbol.close) { onClose(nil) }
            }
            .padding(.horizontal, GuideLayout.margin)
            .padding(.vertical, CenitSpacing.group)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if isEmpty {
                        Text("Lo que más se pregunta").cenitText(.meta).padding(.top, CenitSpacing.group)
                        rows(book.mostAsked)
                    } else if found.isEmpty {
                        Text("No encontré eso.").cenitFont(.cardTitle).padding(.top, CenitSpacing.stack)
                        Text("Prueba con una palabra").cenitText(.meta).padding(.top, CenitSpacing.group)
                        rows(["descansar", "peso", "reloj"].compactMap(book.topic))
                    } else {
                        rows(found)
                    }
                }
                .padding(.horizontal, GuideLayout.margin)
                .padding(.bottom, CenitSpacing.screenBottom)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .frame(maxWidth: CenitWidth.today)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(CenitColor.label)
        .cenitBalancedEdges()
        .cenitPushedPage()
        .onAppear { isFocused = query.isEmpty }
    }

    private func rows(_ topics: [GuideTopic]) -> some View {
        ForEach(topics) { topic in
            Button { onClose(topic) } label: {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(verbatim: topic.title.here).cenitFont(.cardTitle).foregroundStyle(CenitColor.label).multilineTextAlignment(.leading)
                    Text(verbatim: book.groups.first { $0.id == topic.group }?.title.here ?? "").cenitText(.supporting)
                }
                .padding(.vertical, CenitSpacing.item)
                .frame(maxWidth: .infinity, minHeight: Self.row, alignment: .leading)
                .contentShape(Rectangle())
                .overlay(alignment: .bottom) { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.separator) }
            }
            .buttonStyle(.cenitPress)
            .accessibilityIdentifier("guia.hallado.\(topic.id)")
        }
    }
}
