import SwiftUI
import CenitDesign

// MARK: - La hoja que sale una sola vez

/// «Lo nuevo en Curlift»: hasta tres cosas, con la parte de la app que cambió moviéndose arriba. Van una tras otra hasta que
/// tocas alguna.
struct NewsSheet: View {
    let items: [NewsItem]
    /// Va a la explicación completa en «Cómo usar Curlift».
    var onTopic: (String) -> Void
    var onAll: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    /// La persona ya tocó o deslizó: las novedades dejan de pasar solas.
    @State private var isTouched = false

    private var shown: [NewsItem] { Array(items.prefix(NewsBook.most)) }

    var body: some View {
        // Con letra muy grande, abajo se queda solo el botón: lo demás baja con el contenido.
        let isLarge = typeSize.isAccessibilitySize
        CenitSheetScreen(Text("Lo nuevo en Curlift")) {
            NewsList(items: shown, stage: isLarge ? GuideLayout.smallestStage : Self.stage, playsThrough: true, isTouched: $isTouched, onTopic: onTopic)
            if isLarge { more }
        } footer: {
            CapsuleButton(.primary, fullWidth: true) { dismiss() } label: { Text("Ir a entrenar") }
                .accessibilityIdentifier("novedades.entrenar")
            if !isLarge { more }
        }
        .onScrollPhaseChange { _, phase in if phase == .interacting { isTouched = true } }
    }

    @ViewBuilder private var more: some View {
        let count = items.count - shown.count
        if count > 0 {
            Button(action: onAll) {
                (count == 1 ? Text("Hay una más en Novedades") : Text("Hay \(count) más en Novedades")).cenitText(.supporting)
                    .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
        }
    }

    private static let stage: CGFloat = 300
}

/// El escenario y los renglones: el mismo en la hoja y en el lugar fijo.
private struct NewsList: View {
    let items: [NewsItem]
    let stage: CGFloat
    /// Pasa sola a la siguiente al terminar cada una.
    var playsThrough = false
    @Binding var isTouched: Bool
    var onTopic: (String) -> Void

    /// El escenario sale un poco: su contenido queda a ras del texto.
    private static var outdent: CGFloat { -12 }
    @State private var open: String?
    @State private var player: GuidePlayer?
    @State private var tried: GuideTopic?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var speaks

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let player, let open {
                GuideStageView(player: player, height: stage).guideScene(open)
                    .padding(.horizontal, Self.outdent)
            } else {
                Color.clear.frame(height: stage)
            }
            ForEach(items) { item in
                NewsRow(item: item, isOpen: item.id == open, onOpen: { isTouched = true; show(item) },
                        onTry: { isTouched = true; player?.stop(); tried = GuideBook.shared.topic(item.topic) }, onTopic: { onTopic(item.topic) })
            }
        }
        // Tocar en cualquier parte la detiene, también donde no hay nada que tocar.
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { isTouched = true })
        .onAppear { if open == nil, let first = items.first { load(first) } }
        // Terminó de enseñarse: sigue la que está abajo. La última se queda quieta.
        .onChange(of: player?.rounds ?? 0) { _, rounds in
            guard playsThrough, rounds > 0, let next = NewsPace.next(after: open, in: items.map(\.id), isTouched: isTouched || player?.isTouched == true,
                                                                     reduceMotion: reduceMotion, speaks: speaks) else { return }
            show(items[next])
        }
        .sheet(item: $tried) { GuideTryView(topic: $0, back: Text("Volver a Novedades")) }
    }

    private func show(_ item: NewsItem) {
        guard item.id != open else { return }
        withAnimation(GuideRelay.moves(reduceMotion: reduceMotion)) { load(item) }
    }

    private func load(_ item: NewsItem) {
        player?.stop()
        open = item.id
        player = GuideScript.of(item.topic).map { GuidePlayer($0, rounds: 1) }
    }
}

/// Cuándo pasa sola a la siguiente novedad.
enum NewsPace {
    /// El lugar de la que sigue. Ninguna si ya la tocaron, si pidieron reducir el movimiento o si VoiceOver la está leyendo.
    static func next(after open: String?, in ids: [String], isTouched: Bool, reduceMotion: Bool, speaks: Bool) -> Int? {
        guard !isTouched, !reduceMotion, !speaks, let index = ids.firstIndex(where: { $0 == open }), ids.indices.contains(index + 1) else { return nil }
        return index + 1
    }
}

private struct NewsRow: View {
    let item: NewsItem
    let isOpen: Bool
    let onOpen: () -> Void
    let onTry: () -> Void
    let onTopic: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Con letra muy grande el botón baja: a un lado, partía el título a media palabra.
        let isLarge = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CenitSpacing.group) {
                Button(action: onOpen) {
                    Text(verbatim: item.title.here)
                        .cenitFont(.cardTitle, weight: isOpen ? .bold : nil)
                        .foregroundStyle(isOpen ? CenitColor.label : CenitColor.secondaryLabel)
                        .contentTransition(.identity)
                        .multilineTextAlignment(.leading)
                        .guideWholeWords(item.title.here, .cardTitle)
                        .padding(.vertical, CenitSpacing.inline)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.primary, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cenitPress)
                .accessibilityAddTraits(isOpen ? .isSelected : [])
                if isOpen, !isLarge { tryButton.transition(GuideRelay.arrival) }
            }
            if isOpen {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: item.gain.here).cenitFont(.bodyText).fixedSize(horizontal: false, vertical: true)
                    if isLarge { tryButton.padding(.top, CenitSpacing.group) }
                    Button(action: onTopic) {
                        HStack(spacing: CenitSpacing.inline) {
                            Text("Ver cómo se usa").cenitFont(.supporting, weight: .semibold)
                            Image(systemName: "chevron.right").cenitIcon(.chevron)
                        }
                        .foregroundStyle(CenitColor.secondaryLabel)
                        .frame(minHeight: CenitButtonHeight.minTapTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cenitPress)
                    .accessibilityIdentifier("novedades.tema")
                }
                .transition(GuideRelay.arrival)
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.separator) }
    }

    private var tryButton: some View {
        CapsuleButton(.secondary, size: .compact, action: onTry) { Text("Pruébalo").lineLimit(1) }.fixedSize()
    }
}

// MARK: - El lugar fijo

/// Novedades en Ajustes: todo lo que ha llegado, por versión.
struct NewsView: View {
    var onBack: () -> Void
    var onGuide: () -> Void
    var onTopic: (String) -> Void
    private let book = NewsBook.shared
    private static let stage: CGFloat = 320

    var body: some View {
        CenitDetailScreen(Text("Novedades"), backLabel: Text("Volver"), onBack: onBack) {
            ForEach(book.releases) { release in
                CenitSection(Text(verbatim: release.month.here), subtitle: book.version(of: release).map { Text("Versión \($0)") }) {
                    if release.items.isEmpty {
                        Text("Solo arreglos.").cenitText(.supporting)
                    } else {
                        NewsList(items: release.items, stage: Self.stage, isTouched: .constant(true), onTopic: onTopic)
                    }
                }
            }
            Button(action: onGuide) {
                HStack {
                    VStack(alignment: .leading, spacing: CenitSpacing.line) {
                        Text("Lo de siempre").cenitText(.meta)
                        Text("Cómo usar Curlift").cenitFont(.sectionTitle).foregroundStyle(CenitColor.label)
                    }
                    Spacer(minLength: CenitSpacing.item)
                    Image(systemName: "chevron.right").cenitIcon(.inButton).foregroundStyle(CenitColor.label)
                }
                .frame(minHeight: CenitButtonHeight.session)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
        }
        // Verlas aquí también cuenta: la hoja ya no sale.
        .onAppear { NewsSeen().mark(book.latest) }
    }
}

// MARK: - Cuándo sale

extension View {
    /// Lo nuevo, una sola vez, poco después de ver el Inicio.
    func newsArrival(app: AppModel, isHomeCovered: Bool) -> some View { modifier(NewsArrival(app: app, isHomeCovered: isHomeCovered)) }
}

private struct NewsArrival: ViewModifier {
    let app: AppModel
    let isHomeCovered: Bool
    @Environment(\.scenePhase) private var scenePhase
    /// Lo que cuenta la hoja viaja con ella: con un interruptor aparte se abría vacía.
    @State private var shown: Shown?
    /// A dónde ir cuando la hoja termine de bajar.
    @State private var next: [TuRoute] = []

    private struct Shown: Identifiable {
        let items: [NewsItem]
        var id: [String] { items.map(\.id) }
    }

    /// Primero se ve el Inicio.
    private static let pause = Duration.milliseconds(650)

    func body(content: Content) -> some View {
        content
            .task(id: scenePhase) {
                if scenePhase == .background { app.cameFromOutside = false }
                guard scenePhase == .active, shown == nil, (try? await Task.sleep(for: Self.pause)) != nil else { return }
                arrive()
            }
            .sheet(item: $shown, onDismiss: {
                guard !next.isEmpty else { return }
                app.openTu(at: next)
                next = []
            }) { shown in
                NewsSheet(items: shown.items, onTopic: { go([.guideTopic($0)]) }, onAll: { go([.news]) })
                    .tint(Color.accentColor)
            }
    }

    private func go(_ route: [TuRoute]) {
        next = route
        shown = nil
    }

    private func arrive() {
        let forced = DemoScreen.fromLaunchArguments() == .novedades
        // `-cenitNovedades YES`: los datos de ejemplo cuentan lo nuevo con las mismas reglas que la app de verdad.
        guard forced || app.tellsNews || LaunchFlags.bool("cenitNovedades") else { return }
        let seen = NewsSeen(), book = NewsBook.shared
        let found = NewsGate.items(moment, seen: forced ? 0 : seen.number, in: book)
        guard !found.isEmpty else { return }
        // Se cuenta como vista al salir, no al cerrarla: si apagas el teléfono a la mitad no vuelve a salir.
        if !forced { seen.mark(book.latest) }
        shown = Shown(items: found)
    }

    private var moment: NewsMoment {
        NewsMoment(isWelcoming: app.welcomeRequested, hasSession: app.session != nil, isCovered: isHomeCovered || app.isCovered || Self.hasSheet,
                   cameFromOutside: app.cameFromOutside)
    }

    /// Cualquier hoja abierta desde adentro de una pestaña: la raíz no las conoce una por una.
    private static var hasSheet: Bool {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).contains { $0.rootViewController?.presentedViewController != nil }
    }
}
