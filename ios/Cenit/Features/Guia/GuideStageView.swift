import SwiftUI
import CenitDesign

// El escenario donde se mueve una pieza, y lo que comparten todas.

// MARK: Dónde está cada cosa que se toca

private struct GuideSpots: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private struct GuideHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct GuidePanelHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension EnvironmentValues {
    /// Un ensayo escondido para medir: no dice dónde están sus botones ni mueve sus figuras.
    @Entry var guideRehearses = false
}

private struct GuideSpot: ViewModifier {
    let keys: [String]
    @Environment(\.guideRehearses) private var rehearses

    func body(content: Content) -> some View {
        // Se suma a lo de adentro: una tarjeta que se toca también trae sus propios botones.
        content.transformAnchorPreference(key: GuideSpots.self, value: .bounds) { spots, anchor in
            guard !rehearses else { return }
            for key in keys { spots[key] = anchor }
        }
    }
}

extension View {
    /// Aquí llega el dedo cuando la guía toca esa tecla.
    func guideSpot(_ keys: String...) -> some View { modifier(GuideSpot(keys: keys)) }

    /// Se toca: con el dedo de la guía o con el tuyo.
    func guideTap(_ key: String, _ stage: GuideStage) -> some View {
        Button { stage.tap(key) } label: { contentShape(Rectangle()) }
            .buttonStyle(.cenitPress)
            .guideSpot(key)
    }

    /// Se arrastra.
    func guideDrag(_ key: String, _ stage: GuideStage) -> some View {
        contentShape(Rectangle())
            .highPriorityGesture(DragGesture(minimumDistance: GuideStageView.dragStart)
                .onChanged { stage.player?.dragged(key, by: $0.translation) }
                .onEnded { _ in stage.player?.dropped(key) }, isEnabled: !stage.isStill)
            .guideSpot(key)
    }
}

// MARK: El escenario

/// La pieza de un tema, a la medida de su lugar: si con letra grande no cabe, se encoge completa en lugar de cortarse.
struct GuideStageView: View {
    let player: GuidePlayer
    var height: CGFloat
    var isStill = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var tallest: CGFloat = 0
    @State private var panelHeight: CGFloat = 0

    static let dragStart: CGFloat = 4
    /// Lo que se asoma arriba de una hoja.
    private static let peek: CGFloat = 12
    /// Lo más que se encoge una pieza.
    private static let smallest: CGFloat = 0.58
    private static let glow = (reach: CGFloat(1.1), alpha: 0.2)

    private var margin: CGFloat { CenitSpacing.cardPadding }
    // En Pruébalo la hoja ya se desplaza. Deja crecer la pieza sin achicar sus botones.
    private var stageHeight: CGFloat { player.mode == .free ? max(height, tallest + 2 * margin, panelHeight + Self.peek) : height }
    private var stage: GuideStage { GuideStage(player: player, tone: player.script.tone, isStill: isStill) }

    /// El ancho sale de su lugar de este momento, nunca de uno guardado: guardado, al cerrar el Duo la pieza se quedaba con el de abierto.
    var body: some View {
        GeometryReader { place in
            drawing(width: place.size.width, height: stageHeight)
                .frame(width: place.size.width, height: stageHeight)
                .onChange(of: place.size.width, initial: true) { _, wide in player.width = wide - 2 * margin }
        }
        .frame(height: stageHeight)
        .onPreferenceChange(GuidePanelHeight.self) { [panelHeight = $panelHeight] in panelHeight.wrappedValue = $0 }
        .allowsHitTesting(!isStill)
        .accessibilityHidden(isStill)
        // Es un dibujo de la app a escala: con letra más grande sus piezas se cortan, y la explicación de abajo ya crece.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        // Un texto que cambia por otro, cambia: no se encima mientras se funde. Los números ruedan como en la app.
        .contentTransition(.identity)
        .trainingType(player.script.tone.type)
        .onAppear {
            player.reduceMotion = reduceMotion
            player.start()
        }
        .onChange(of: reduceMotion) { _, reduced in
            player.reduceMotion = reduced
            if reduced, player.isAuto { player.stop(); player.start() }
        }
        .onDisappear { player.stop() }
        .onChange(of: scenePhase) { _, phase in
            player.reduceMotion = reduceMotion
            if phase == .active { player.start() } else { player.stop() }
        }
    }

    private func drawing(width: CGFloat, height: CGFloat) -> some View {
        let room = max(0, height - 2 * margin), inner = max(0, width - 2 * margin)
        let scale = tallest > room && tallest > 0 ? max(Self.smallest, room / tallest) : 1
        return ZStack {
            RadialGradient(colors: [player.script.tone.color.opacity(Self.glow.alpha), .clear], center: .top, startRadius: 0,
                           endRadius: height * Self.glow.reach)
            if inner > 0 {
                content(player.piece, width: inner / scale)
                    .fixedSize(horizontal: false, vertical: true)
                    .scaleEffect(scale)
                    .frame(width: inner, height: room)
                    .allowsHitTesting(!player.piece.showsSheet)
                    .accessibilityHidden(player.piece.showsSheet)
                GuideSheetLayer(isOpen: player.piece.showsSheet, scene: player.piece.sheetScene, width: width, room: height - Self.peek,
                                canGrow: player.mode == .free, onClose: { stage.tap("cierra") }) { AnyView(Self.sheet(player.piece, stage)) }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .overlayPreferenceValue(GuideSpots.self) { spots in
            GeometryReader { proxy in
                GuideFinger(finger: player.finger, place: spots[player.finger.key].map { proxy[$0] })
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .background(alignment: .top) { if inner > 0 { rehearsal(width: inner) } }
        .clipShape(RoundedRectangle(cornerRadius: CenitRadius.card, style: .continuous))
        .contentShape(Rectangle())
    }

    private func content(_ piece: any GuidePiece, width: CGFloat) -> some View {
        AnyView(Self.main(piece, stage)).frame(width: width)
    }

    /// Todos los momentos de la demostración, escondidos: la pieza reserva el alto del más grande y no brinca a media explicación.
    private func rehearsal(width: CGFloat) -> some View {
        let states = GuidePlayer.rehearsal(player.script, width: width)
        return ZStack {
            ForEach(states.indices, id: \.self) { index in
                AnyView(Self.main(states[index], GuideStage(player: nil, tone: player.script.tone, isStill: true)))
                    .frame(width: width)
                    .fixedSize(horizontal: false, vertical: true)
                    .background { GeometryReader { Color.clear.preference(key: GuideHeight.self, value: $0.size.height) } }
            }
        }
        .environment(\.guideRehearses, true)
        .hidden()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .onPreferenceChange(GuideHeight.self) { [tallest = $tallest] in tallest.wrappedValue = $0 }
    }

    private static func main<Piece: GuidePiece>(_ piece: Piece, _ stage: GuideStage) -> any View { piece.main(stage) }
    private static func sheet<Piece: GuidePiece>(_ piece: Piece, _ stage: GuideStage) -> any View { piece.sheet(stage) }
}

/// El dedo que toca la pieza. Si lo que tocó ya no está, se queda donde estaba.
private struct GuideFinger: View {
    let finger: GuidePlayer.Finger
    let place: CGRect?
    @State private var last: CGPoint?

    private static let size: CGFloat = 46
    private static let pressed: CGFloat = 0.78
    private static let fill = 0.32

    var body: some View {
        let point = place.map { CGPoint(x: $0.midX, y: $0.midY) } ?? last ?? .zero
        Circle()
            .fill(.white.opacity(Self.fill)) // diseño: libre — el dedo es blanco en claro y en oscuro
            .overlay { Circle().strokeBorder(.white, lineWidth: CenitStroke.now) }
            .cenitShadow(.elevated)
            .frame(width: Self.size, height: Self.size)
            .scaleEffect(finger.isDown ? Self.pressed : 1)
            .position(point)
            .offset(finger.offset)
            .opacity(finger.isShown && (place ?? last.map { CGRect(origin: $0, size: .zero) }) != nil ? 1 : 0)
            .onChange(of: place.map { CGPoint(x: $0.midX, y: $0.midY) }, initial: true) { _, new in if let new { last = new } }
    }
}

/// Una hoja de la app, dibujada dentro del escenario: sube, y lo de atrás se oscurece.
private struct GuideSheetLayer<Content: View>: View {
    let isOpen: Bool
    /// Cuál se ve: al pasar de una a otra, la primera sale antes.
    let scene: String
    let width: CGFloat
    let room: CGFloat
    let canGrow: Bool
    let onClose: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            CenitColor.scrim.opacity(isOpen ? 1 : 0)
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)
                .allowsHitTesting(isOpen)
                .accessibilityHidden(true)
                .zIndex(0)
            if isOpen {
                // Encima de lo oscurecido también mientras baja: sin su lugar fijo, al cerrarse se oscurecía ella.
                GuideSheetPanel(scene: scene, width: width, room: room, canGrow: canGrow) { content }
                    .accessibilityAction(.escape, onClose)
                    .zIndex(1)
                    .transition(.asymmetric(insertion: .identity, removal: reduceMotion ? .identity : .move(edge: .bottom)))
            }
        }
    }
}

/// La hoja entra ya medida y con su fondo: su texto nunca se ve encima de lo de atrás.
private struct GuideSheetPanel<Content: View>: View {
    let scene: String
    let width: CGFloat
    let room: CGFloat
    let canGrow: Bool
    @ViewBuilder let content: Content
    @State private var natural: CGFloat = 0
    @State private var isUp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static var smallest: CGFloat { 0.58 }

    var body: some View {
        let scale = !canGrow && natural > room && natural > 0 ? max(Self.smallest, room / natural) : 1
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: CenitSpacing.group) { content }.guideScene(scene)
        }
        .padding(CenitSpacing.cardPadding)
        .frame(width: width / scale)
        .fixedSize(horizontal: false, vertical: true)
        .background(CenitColor.sheet, in: UnevenRoundedRectangle(topLeadingRadius: CenitRadius.card, topTrailingRadius: CenitRadius.card,
                                                                 style: .continuous))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall in
            natural = tall
            guard !isUp else { return }
            withAnimation(reduceMotion ? nil : CenitMotion.settle) { isUp = true }
        }
        .preference(key: GuidePanelHeight.self, value: canGrow ? natural : 0)
        .scaleEffect(scale, anchor: .bottom)
        .frame(width: width, height: natural * scale, alignment: .bottom)
        .offset(y: isUp ? 0 : room)
    }
}

// MARK: - Los cambios de escena

/// Lo que se va sale antes de que entre lo nuevo: nunca hay dos textos en el mismo lugar. Es la única entrada y salida de la guía
/// y de Novedades.
enum GuideRelay {
    /// Lo que tarda en irse, cuánto espera lo que llega y lo que tarda en verse, en segundos.
    static let leaves = 0.1, enters = 0.18
    /// Lo que tarda lo demás en recorrerse a su nuevo lugar.
    static let settles = 0.24

    /// En el mismo lugar: sale uno y entra el otro.
    static var swap: AnyTransition { transition(after: leaves) }
    /// En un lugar que apenas se está abriendo: además espera a que lo demás se recorra.
    static var arrival: AnyTransition { transition(after: leaves + settles) }
    /// Una pantalla completa con su fondo, que tapa lo de atrás.
    static var cover: AnyTransition { .move(edge: .bottom) }

    /// Lo que se recorre espera a que salga lo que se va.
    static func moves(reduceMotion: Bool) -> Animation { CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion).delay(leaves) }

    private static func transition(after wait: Double) -> AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeOut(duration: enters).delay(wait)), removal: .opacity.animation(.easeOut(duration: leaves)))
    }
}

extension View {
    /// Una escena: cuando cambia `id`, sale completa y luego entra la nueva.
    func guideScene(_ id: some Hashable) -> some View { self.id(id).transition(GuideRelay.swap) }

    /// Lo que se recorre cuando cambia `value` espera a que salga lo que se va.
    func guideWaits(_ value: some Equatable) -> some View {
        transaction(value: value) { $0.animation = $0.animation?.delay(GuideRelay.leaves) }
    }
}

// MARK: - Palabras completas

/// Con la letra más grande, una palabra larga no se parte: baja solo lo necesario para caber en su renglón.
enum GuideWords {
    /// El tamaño más grande, hasta el de la persona, en el que cabe completa la palabra más larga.
    static func size(for text: String, _ style: CenitTextStyle, width: CGFloat, upTo wanted: DynamicTypeSize) -> DynamicTypeSize {
        guard width > 0 else { return wanted }
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        return DynamicTypeSize.allCases.reversed().first { $0 <= wanted && widest(words, style, $0) <= width } ?? .xSmall
    }

    /// Lo que mide la palabra más larga, en negrita: es lo más ancho que se escribe.
    static func widest(_ words: [String], _ style: CenitTextStyle, _ size: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        let points = UIFont.preferredFont(forTextStyle: textStyle(style), compatibleWith: traits).pointSize
        let font = UIFont.systemFont(ofSize: points, weight: .bold)
        return words.map { ceil(($0 as NSString).size(withAttributes: [.font: font]).width) }.max() ?? 0
    }

    private static func textStyle(_ style: CenitTextStyle) -> UIFont.TextStyle {
        switch style {
        case .screenTitle: .largeTitle
        case .displayTitle: .title1
        case .sectionTitle: .title2
        case .cardTitle: .title3
        case .supporting: .subheadline
        case .meta: .footnote
        default: .body
        }
    }
}

private struct GuideWholeWords: ViewModifier {
    let text: String
    let style: CenitTextStyle
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .dynamicTypeSize(typeSize.isAccessibilitySize ? GuideWords.size(for: text, style, width: width, upTo: typeSize) : typeSize)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

extension View {
    /// Ocupa el ancho que haya y nunca parte una palabra con un guion.
    func guideWholeWords(_ text: String, _ style: CenitTextStyle) -> some View { modifier(GuideWholeWords(text: text, style: style)) }
}

// MARK: - Lo que se repite en las piezas

/// Los ejercicios de los ejemplos, con el muñeco de la app.
enum GuideExercise: String, CaseIterable, Sendable {
    case dumbbellPress = "db-bench-press"
    case bench = "bench-press"
    case machinePress = "machine-chest-press"
    case pushUp = "push-up"
    case shoulder = "db-shoulder-press"
    case squat = "squat"
    case legPress = "leg-press"
    case romanian = "romanian-deadlift"
    case pulldown = "lat-pulldown"
    case row = "db-row"
    case cableRow = "seated-cable-row"
    case superman = "superman"

    var name: LocalizedStringResource {
        switch self {
        case .dumbbellPress: "Press con mancuernas"
        case .bench: "Press banca"
        case .machinePress: "Press en máquina"
        case .pushUp: "Lagartijas"
        case .shoulder: "Press militar con mancuernas"
        case .squat: "Sentadilla"
        case .legPress: "Prensa"
        case .romanian: "Peso muerto rumano"
        case .pulldown: "Jalón al pecho"
        case .row: "Remo con mancuerna"
        case .cableRow: "Remo en polea baja"
        case .superman: "Superman"
        }
    }

    /// La primera vez y lo que toca hoy en los ejemplos, en kilos.
    var kilograms: Double {
        switch self {
        case .dumbbellPress: 34
        case .bench: 80
        case .machinePress: 45
        case .shoulder: 22
        case .squat: 100
        case .legPress: 140
        case .romanian: 90
        case .pulldown: 50
        case .row: 30
        case .cableRow: 55
        case .pushUp, .superman: 0
        }
    }
}

/// El muñeco de un ejercicio en su círculo.
struct GuideFigure: View {
    let exercise: GuideExercise
    var size: CGFloat = Self.row

    static let row: CGFloat = 40
    static let card: CGFloat = 48
    private static let inset: CGFloat = 0.14

    var body: some View {
        Maniqui(key: exercise.rawValue, moves: false)
            .padding(size * Self.inset)
            .frame(width: size, height: size)
            .background(CenitFill(), in: Circle())
            .clipShape(Circle())
    }
}

/// Un renglón: figura o ícono, lo que es y algo a la derecha.
struct GuideRow<Trailing: View>: View {
    var figure: GuideExercise?
    var icon: String?
    let title: Text
    var detail: Text?
    @ViewBuilder var trailing: Trailing

    init(_ title: Text, detail: Text? = nil, figure: GuideExercise? = nil, icon: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.detail = detail
        self.figure = figure
        self.icon = icon
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: CenitSpacing.group) {
            if let figure { GuideFigure(exercise: figure) }
            if let icon {
                Image(systemName: icon).cenitIcon(.inRow).foregroundStyle(CenitColor.label)
                    .frame(width: CenitButtonHeight.filter, height: CenitButtonHeight.filter)
                    .background(CenitFill(), in: Circle())
            }
            VStack(alignment: .leading, spacing: CenitSpacing.line) {
                title.cenitFont(.rowTitle).foregroundStyle(CenitColor.label).lineLimit(2).multilineTextAlignment(.leading)
                if let detail { detail.cenitText(.meta, numeric: true).lineLimit(2).multilineTextAlignment(.leading) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .frame(minHeight: CenitButtonHeight.minTapTarget)
        .contentShape(Rectangle())
    }
}

extension GuideRow where Trailing == EmptyView {
    init(_ title: Text, detail: Text? = nil, figure: GuideExercise? = nil, icon: String? = nil) {
        self.init(title, detail: detail, figure: figure, icon: icon) { EmptyView() }
    }
}

/// El título de una pieza con su apoyo.
struct GuideTitle: View {
    let title: Text
    var detail: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.line) {
            title.cenitFont(.cardTitle).foregroundStyle(CenitColor.label)
            if let detail { detail.cenitText(.meta, numeric: true).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Un botón de la app dentro de una pieza.
struct GuideButton: View {
    let key: String
    let title: Text
    var role: CapsuleButtonRole = .primary
    var systemImage: String?
    let stage: GuideStage

    init(_ title: Text, _ key: String, _ stage: GuideStage, role: CapsuleButtonRole = .primary, systemImage: String? = nil) {
        self.title = title
        self.key = key
        self.stage = stage
        self.role = role
        self.systemImage = systemImage
    }

    var body: some View {
        CapsuleButton(role, size: .compact, fullWidth: true) { stage.tap(key) } label: {
            HStack(spacing: CenitSpacing.item) {
                if let systemImage { Image(systemName: systemImage) }
                title
            }
            .lineLimit(1)
            .minimumScaleFactor(CenitShrink.tight)
        }
        .guideSpot(key)
    }
}

/// Lo escogido en una cápsula de opciones.
struct GuideOptions: View {
    /// «modo:» y el valor de cada opción.
    let key: String
    let options: [(value: String, title: Text)]
    let selected: String
    let stage: GuideStage

    var body: some View {
        SegmentedCapsule(selection: Binding(get: { selected }, set: { stage.tap("\(key):\($0)") }),
                         options: options.map { .init($0.value, title: $0.title) })
            // El dedo sabe dónde cae cada opción sin rehacer el control.
            .overlay {
                HStack(spacing: 0) {
                    ForEach(options.indices, id: \.self) { Color.clear.guideSpot("\(key):\(options[$0].value)") }
                }
                .allowsHitTesting(false)
            }
    }
}

/// Lo que ya quedó.
struct GuideCheck: View {
    var body: some View {
        Image(systemName: "checkmark").cenitIcon(.inRow).foregroundStyle(CenitColor.label)
    }
}

/// Una barra que avanza con el color del tipo.
struct GuideBar: View {
    let share: Double
    var color: Color?
    @Environment(\.trainingType) private var type
    private static let height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(CenitFill())
                .overlay(alignment: .leading) {
                    Capsule().fill(color ?? type.color).frame(width: proxy.size.width * min(1, max(0, share)))
                }
        }
        .frame(height: Self.height)
    }
}

enum GuideText {
    static func clock(_ seconds: Double) -> String { SessionText.clock(max(0, seconds.rounded())) }
    static var pounds: Bool { WeightDisplay.unit == .pounds }
    static var symbol: String { MassText.symbol() }

    /// Cargas de ejemplo en múltiplos de cinco libras. El peso corporal conserva décimas.
    static func load(_ kg: Double) -> Double {
        pounds ? (WeightDisplay.unit.value(kg) / 5).rounded() * 5 : kg
    }

    static func body(_ kg: Double) -> String {
        WeightDisplay.unit.value(kg).formatted(.number.precision(.fractionLength(0...1)))
    }

    static func digits(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...2))) }
    static func number(_ kg: Double) -> String { digits(load(kg)) }
    static func shown(_ value: Double) -> String { "\(digits(value)) \(symbol)" }
    static func mass(_ kg: Double) -> String { shown(load(kg)) }
}
