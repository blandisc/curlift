import SwiftUI
import SwiftData
import UIKit
import CenitCore
import CenitDesign
import CenitMotion

/// Una apertura de la ficha, compartida entre el destino compacto y la columna del Duo.
@Observable
final class FichaReading {
    var tab: FichaTab?
    var range: FichaRange = .threeMonths
    var showsAllHistory = false
    var showsAllAlternatives = false
    var alternative: FichaTarget?
    var showsRecords = false
}

/// La Ficha del ejercicio: cerrar, de dónde viene y ···; nombre y detalle con el ícono del ejercicio; el video de técnica
/// (o, sin red o sin video, la figura en dos fases); desde una rutina, lo que toca hoy en ella; tus marcas, la evolución (la
/// línea lila, que se desliza) y el historial en tarjetas con relieve; tu nota; y cómo se hace, músculos y alternativas en
/// renglones que se abren. La misma desde la sesión, la Biblioteca y la rutina.
struct FichaView: View {
    let key: String
    let origin: FichaOrigin
    /// Cerrar (X). Nil: no hay X (la ficha va a un lado de la lista en ancho regular).
    var onClose: (() -> Void)?
    /// Entró de lado: flecha para regresar en vez de la equis.
    var onBack: (() -> Void)?
    /// Si viene de la sesión: reemplazar, editar y la nota se hacen allá.
    var session: FichaSessionHooks?
    /// Al ocultar el ejercicio. Nil: la ficha avisa con deshacer.
    var onHidden: ((String) -> Void)?

    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @Query private var matches: [Exercise]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]
    @Query(sort: \Routine.createdAt) private var routines: [Routine]

    @State private var actions = ExerciseActions()
    @State private var reading: FichaReading
    private var range: FichaRange { reading.range }
    @State private var phase: ExerciseFigure.Phase = .start
    @State private var playing = true
    /// Las capturas (`-cenitScreen`) dejan la figura quieta en la fase de inicio, como el diseño.
    @State private var frozen = false
    static let alternativesShown = 3
    private struct AlternativeKey: Equatable {
        let exercise: String
        let saves: Int
        let sessions: Int
        let unit: MassUnit
        let locale: String
    }
    @State private var alternativesMemo = RenderMemo<AlternativeKey, [FichaAlternative]>()
    /// El día bajo el dedo en la Evolución (nil: el cambio del periodo).
    @State private var scrubbed: Date?
    /// Un video de apoyo tocado en Técnica: sube al lugar grande.
    @State private var videoPick: String?
    @State private var scrollToTop = false
    /// El video que está arriba (para marcarlo en «Videos»).
    @State private var heroVideo: String?
    @Environment(\.cenitLandscape) private var landscape
    /// Lo que el sistema ocupa a los lados (la columna de la hora en el Duo cerrado): la portada y la barra de pestañas
    /// pasan por debajo hasta la orilla; el texto y los botones se quedan fuera de esa columna.
    @State private var sides = EdgeInsets()
    /// La barra de pestañas ya se quedó pegada arriba.
    @State private var tabsPinned = false
    /// Editar la rutina de donde se abrió (las series se cambian ahí).
    @State private var editor: RoutineEditorTarget?
    /// Sin internet, los videos dejan su lugar a la figura y la búsqueda en YouTube se apaga.
    @State private var reach = NetworkReach()
    /// Video (0) o figura (1) en la tarjeta de arriba; lo cambia el ícono junto al nombre.
    @State private var cardPage = 0
    /// Hay un Apple Watch con Cénit y cuenta reps: se lee al abrir, no en cada dibujo.
    @State private var watchCounts = false

    init(key: String, origin: FichaOrigin, reading: FichaReading = FichaReading(), onClose: (() -> Void)? = nil, session: FichaSessionHooks? = nil,
         onHidden: ((String) -> Void)? = nil, onBack: (() -> Void)? = nil) {
        _reading = State(initialValue: reading)
        self.key = key
        self.onBack = onBack
        self.origin = origin
        self.onClose = onClose
        self.session = session
        self.onHidden = onHidden
        _matches = Query(filter: #Predicate<Exercise> { $0.key == key })
    }

    var body: some View {
        Group {
            if let exercise = matches.first {
                let data = FichaData(exercise: exercise,
                                     workouts: ExerciseHistoryIndex.counted(workouts, liveStart: app.session?.session.startedAt), now: app.now)
                content(data)
                    .trainingType(data.type)
            } else {
                Color.clear
            }
        }
        .cenitBalancedEdges()
        .cenitScreenBackground(ground: session == nil)
        // Los círculos grises (el ícono junto al nombre, la figura sin red, los botones de arriba) van sobre el gris de la
        // ficha: con el relleno de página se distinguen en claro.
        .environment(\.cenitOnPage, true)
        .foregroundStyle(CenitColor.label)
        .ownHeader()
        .exerciseActions(actions, origin: origin, session: session, onHidden: onHidden)
        .fullScreenCover(item: $editor) { RoutineEditorView(target: $0) }
        .modifier(FichaDestinations(key: key, reading: reading))
        .onAppear(perform: openDemo)
        .onAppear { reach.start() }
        .onAppear { watchCounts = WatchStatus.current == .paired && WatchOptions.stored().countsReps }
        .onDisappear { reach.stop() }
    }

    private func content(_ data: FichaData) -> some View {
        let shown = currentTab(data)
        return ScrollViewReader { proxy in
        ScrollView {
            // Tercera pasada: la portada de orilla a orilla con el nombre encima y los botones flotando; luego los tres
            // datos y las pestañas, que se quedan arriba al bajar.
            LazyVStack(alignment: .leading, spacing: CenitSpacing.group, pinnedViews: [.sectionHeaders]) {
                // Los botones en su fila, el nombre y, debajo, el video como tarjeta. Nada flota encima del video y nada se
                // mueve al reproducirlo.
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    // En la sesión es una hoja y se cierra jalando; el nombre sube junto a sus botones.
                    if session == nil {
                        topBar(showsLine: false)
                            .padding(.top, onClose == nil ? Self.topAir : Self.sheetTopAir)
                    }
                    cardTitle(data)
                        .padding(.top, session == nil ? 0 : CenitSpacing.block)
                        .padding(.bottom, CenitSpacing.item)
                    hero(data, rounded: true)
                }
                .fichaMargins(sides)
                .id("arriba")
                // Lo tuyo en una frase, no tres números sueltos.
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    statsLine(data)
                    // Con datos, el renglón de arriba ya trae su aire (se toca); sin datos hay que dárselo.
                    watchLine(data).padding(.top, data.marks.isEmpty ? CenitSpacing.item : 0)
                }
                .fichaMargins(sides)
                Section {
                    Group {
                        switch shown {
                        case .technique: technique(data)
                        case .progress: progress(data)
                        case .history: history(data, all: true)
                        }
                    }
                    .fichaMargins(sides)
                    Color.clear.frame(height: 1).id("fondo") // diseño: libre — ancla invisible para -cenitScroll fondo
                } header: {
                    // Sin franja de otro tono: sobre la página, solo la raya lila y la línea fina. Ya pegada arriba
                    // lleva el fondo liso, para que lo que pasa debajo no se lea a través.
                    FichaTabBar(selection: tabBinding(data), compact: true)
                        .fichaMargins(sides)
                        // Pegada arriba, el fondo sube hasta la orilla de la pantalla: lo de abajo no se asoma
                        // entre la hora y las pestañas.
                        .background {
                            if tabsPinned { Rectangle().fill(CenitColor.background).ignoresSafeArea(edges: .top) }
                        }
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY <= 1 } action: { tabsPinned = $0 }
                        .sensoryFeedback(.selection, trigger: shown)
                        .id("pestanas")
                }
            }
            .padding(.bottom, Self.bottomAir)
            .frame(maxWidth: columnWidth)
            .frame(maxWidth: .infinity)
            .environment(\.fichaSides, sides)
        }
        .scrollIndicators(.hidden)
        // La portada llega a las dos orillas aunque la hora ocupe una columna a un lado (Duo cerrado).
        .ignoresSafeArea(.container, edges: sizeClass == .regular ? [] : .horizontal)
        .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { sides = sizeClass == .regular ? EdgeInsets() : EdgeInsets(top: 0, leading: $0.leading, bottom: 0, trailing: $0.trailing) }
        .onChange(of: scrollToTop) { _, now in
            guard now else { return }
            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { proxy.scrollTo("arriba", anchor: .top) }
            scrollToTop = false
        }
        .task {
            // `-cenitScroll pestanas | masvideos | fondo`: para capturar por tramos.
            guard let target = DemoClock.scrollTarget, ["pestanas", "masvideos", "fondo"].contains(target) else { return }
            try? await Task.sleep(for: .milliseconds(300))
            proxy.scrollTo(target, anchor: target == "fondo" ? .bottom : target == "masvideos" ? .center : .top)
        }
        }
    }

    /// Con el Duo abierto, el ancho de lectura; acostado, uno menor para que el video, tu última vez y las pestañas quepan a
    /// la vez.
    private var columnWidth: CGFloat {
        guard sizeClass == .regular else { return .infinity }
        return landscape ? CenitWidth.today : RoutinesView.regularWidth
    }

    // MARK: Pestañas

    private func currentTab(_ data: FichaData) -> FichaTab {
        reading.tab ?? FichaTab.initial(origin: origin, everDone: !data.marks.isEmpty, override: LaunchFlags.string("cenitFichaTab"))
    }

    private func tabBinding(_ data: FichaData) -> Binding<FichaTab> {
        Binding(get: { currentTab(data) }, set: { select($0) })
    }

    private func select(_ target: FichaTab) {
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { reading.tab = target }
    }

    /// Técnica: cómo se hace, músculos, YouTube y alternativas, ya abiertos.
    @ViewBuilder
    private func technique(_ data: FichaData) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.block) {
            if let guide = data.guide {
                // La pestaña ya dice «Técnica»; los pasos empiezan directo.
                howTo(guide).padding(CenitSpacing.cardPadding).cenitRaisedCard()
            }
            moreVideos(data)
            CenitSection(Text("Músculos")) {
                muscles(data).padding(CenitSpacing.cardPadding).cenitRaisedCard()
            }
            // Cambiar de pestaña o empujar una ficha no requiere releer todo el catálogo.
            let cacheKey = AlternativeKey(exercise: data.exercise.key, saves: ModelSaves.revision,
                                          sessions: workouts.count, unit: WeightDisplay.unit, locale: AppLanguage.locale.identifier)
            let items = alternativesMemo.value(for: cacheKey) {
                data.alternatives(context: context, workouts: workouts)
            }
            CenitSection(Text("Alternativas")) {
                VStack(spacing: 0) {
                    // Tres bastan para decidir; el resto, con «Ver todas».
                    alternatives(reading.showsAllAlternatives ? items : Array(items.prefix(Self.alternativesShown)))
                    if items.count > Self.alternativesShown {
                        RowSeparator()
                        Button(reading.showsAllAlternatives ? "Ver menos" : "Ver todas (\(items.count))") {
                            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { reading.showsAllAlternatives.toggle() }
                        }
                        .buttonStyle(.plain)
                        .cenitFont(.supporting)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, alignment: .leading)
                        .padding(.horizontal, CenitSpacing.rowInset)
                    }
                    if !items.isEmpty { RowSeparator() }
                    youTube(data)
                }
                .padding(.vertical, CenitSpacing.inline)
                .cenitRaisedCard()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ficha.tecnica")
    }

    /// Los videos de apoyo, lado a lado: al tocar uno sube arriba y se reproduce (la ficha vuelve al principio).
    @ViewBuilder
    private func moreVideos(_ data: FichaData) -> some View {
        let videos = ExerciseVideos.curated(data.exercise.key)
        if reach.isOnline, !videos.isEmpty {
            // Todos, con el que está arriba marcado; al tocar otro sube y suena. El crédito de cada canal vive aquí.
            CenitSection(Text("Videos")) {
                ScrollView(.horizontal) {  // diseño: libre — fila de miniaturas 16:9 de los videos, no hay receta de carrusel con miniatura
                    HStack(alignment: .top, spacing: CenitSpacing.group) {
                        ForEach(videos) { video in
                            FichaVideoTile(video: video, isCurrent: video.id == (heroVideo ?? videos.first?.id)) {
                                // La tarjeta compacta usa cardPage y puede estar fuera del área visible.
                                cardPage = 0
                                videoPick = video.id
                                scrollToTop = true
                            }
                            .frame(width: Self.videoTile)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
            .id("masvideos")
        }
    }

    /// Progreso: lo de hoy en la rutina, tus marcas, la evolución y tu nota.
    private func progress(_ data: FichaData) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.block) {
            if let routine = fromRoutine { inRoutine(routine) }
            CenitSection(Text("Tus marcas")) {
                // Sin caja: «Tus marcas» y «Evolución» ya no son dos cajas grises iguales seguidas.
                marks(data)
                    // La misma orilla que el título de la sección.
                    .padding(.horizontal, CenitSpacing.inline)
            }
            if !data.exercise.measure.isTimed { evolution(data) }
            note(data)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ficha.progreso")
    }

    // MARK: Los tres datos

    /// Tocarla lleva a tu progreso.
    @ViewBuilder
    private func statsLine(_ data: FichaData) -> some View {
        if data.marks.isEmpty {
            Text("Aún no lo haces. Tus marcas aparecen después de tu primera serie.")
                .cenitFont(.supporting)
                .foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("ficha.sinDatos")
        } else {
            Button { select(.progress) } label: {
                Text(Self.statsSentence(data))
                    .cenitFont(.supporting)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cenitPress)
            .accessibilityHint(Text("Abre tu progreso"))
            .accessibilityIdentifier("ficha.datos")
        }
    }

    /// Si tu reloj cuenta las reps de este ejercicio. Solo con Cénit en tu Apple Watch y con «Contar reps» encendido; nunca
    /// en la sesión.
    @ViewBuilder
    private func watchLine(_ data: FichaData) -> some View {
        if watchCounts, session == nil, !origin.isSession, let counting = WatchCounting(data.exercise) {
            HStack(alignment: .firstTextBaseline, spacing: CenitSpacing.item) {
                Image(systemName: "applewatch").cenitIcon(.inButton).foregroundStyle(CenitColor.secondaryLabel).accessibilityHidden(true)
                Text(Self.watchSentence(counting))
                    .cenitFont(.supporting)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ficha.reloj")
        }
    }

    static func watchSentence(_ counting: WatchCounting) -> AttributedString {
        var line = AttributedString(counting.title)
        line.foregroundColor = CenitColor.label
        line.append(AttributedString(" · \(counting.reason)"))
        return line
    }

    static func statsSentence(_ data: FichaData) -> AttributedString {
        var last = AttributedString(data.lastValue ?? "—")
        last.foregroundColor = data.lastIsRecord ? CenitColor.Topic.record : CenitColor.label
        last.font = CenitTextStyle.supporting.font.weight(.semibold)
        if data.lastIsRecord {
            var star = AttributedString(" ★")
            star.foregroundColor = CenitColor.Topic.record
            last.append(star)
        }
        var line = last
        line.append(AttributedString(String(localized: " la última vez", comment: "Ficha: «34 × 10 la última vez»")))
        if let change = data.monthChange, abs(change) > 0.005 {
            let percent = abs(change).formatted(.percent.precision(.fractionLength(0)))
            var trend = AttributedString(change > 0
                ? String(localized: " · subiste \(percent) en 30 días", comment: "Ficha: cambio de fuerza en 30 días")
                : String(localized: " · bajaste \(percent) en 30 días", comment: "Ficha: cambio de fuerza en 30 días"))
            // El porcentaje en blanco: la frase tiene dos cosas tuyas que resaltar, no una.
            if let range = trend.range(of: percent) {
                trend[range].foregroundColor = CenitColor.label
                trend[range].font = CenitTextStyle.supporting.font.weight(.semibold)
            }
            line.append(trend)
        }
        return line
    }

    // MARK: Arriba

    /// El aire sobre los botones de arriba: la hoja de la sesión no tiene barra de estado encima.
    static let topAir = CenitSpacing.group
    /// Como hoja, la manija va arriba al centro: los botones bajan para que la manija no choque con ellos.
    static let sheetTopAir = CenitSpacing.sheetGap

    private var topBar: some View { topBar(showsLine: true) }

    private func topBar(showsLine: Bool) -> some View {
        HStack(spacing: CenitSpacing.group) {
            if let onBack {
                RoundIconButton(Text("Atrás"), systemImage: "chevron.left") { onBack() }
                    .accessibilityIdentifier("ficha.atras.\(key)")
            } else if let onClose {
                RoundIconButton(Text("Cerrar"), systemImage: CenitSymbol.close) { onClose() }
            } else {
                Color.clear.frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round).accessibilityHidden(true)
            }
            Text(verbatim: showsLine ? origin.line : "")
                .cenitFont(.supporting)
                .foregroundStyle(CenitColor.secondaryLabel)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            optionsButton
        }
    }

    private var optionsButton: some View {
        RoundIconButton(Text("Opciones"), systemImage: "ellipsis") { actions.sheet = .menu(key) }
    }

    // MARK: Arriba: el video o la figura

    /// Bajo el nombre: con videos escogidos y red, los videos; si no, la figura animada.
    @ViewBuilder
    private func hero(_ data: FichaData, rounded: Bool) -> some View {
        switch FichaTop.decide(videos: ExerciseVideos.curated(data.exercise.key), online: reach.isOnline) {
        case .videos(let videos):
            // Arriba solo el principal; los de apoyo van en Técnica («Más videos»).
            FichaVideos(videos: videos, name: data.exercise.localizedName, showsExtras: false, pick: $videoPick,
                        current: $heroVideo, label: nil, rounded: rounded,
                        floatingBar: !rounded && onClose == nil, card: true, shown: $cardPage) {
                figure(data, compact: true)
            }
            .id(data.exercise.key)
        case .figure(let offlineNote):
            // Sin videos: la figura en su caja de portada y el nombre debajo (encima taparía los controles de la figura).
            VStack(alignment: .leading, spacing: CenitSpacing.stack) {
                figure(data)
                    .padding(.top, rounded ? 0 : Self.figureTop)
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    title(data)
                    if offlineNote {
                        Text("Cuando te conectes a internet, aquí verás videos de YouTube que explican la técnica")
                            .cenitFont(.meta)
                            .foregroundStyle(CenitColor.secondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .fichaMargins(rounded ? nil : sides)
            }
        }
    }

    // MARK: La figura

    @ViewBuilder
    private func figure(_ data: FichaData, compact: Bool = false) -> some View {
        let exercise = data.exercise
        let size = compact ? Self.carouselFigure : Self.figureSize
        VStack(spacing: CenitSpacing.group) {
            Group {
                if let photo = exercise.photoData.flatMap(UIImage.init(data:)) {
                    Image(uiImage: photo).resizable().scaledToFill()
                        .frame(width: size, height: size)
                        .cenitClip(Circle())
                        .accessibilityLabel(Text("Tu foto de \(exercise.localizedName)"))
                } else if let name = exercise.imageName {
                    Image(name).resizable().scaledToFill()
                        .frame(width: size, height: size)
                        .cenitClip(Circle())
                        .accessibilityLabel(Text(exercise.localizedName))
                } else {
                    ExerciseFigure(pose: exercise.pose, phase: shownPhase(exercise), artwork: exercise.artwork)
                        .frame(width: size, height: size)
                        .accessibilityElement()
                        .accessibilityAddTraits(.isImage)
                        .accessibilityLabel(Text(phaseLabel(exercise)))
                }
            }
            .frame(maxWidth: .infinity, minHeight: compact ? size : Self.figureBox)
            if exercise.photoData == nil, exercise.imageName == nil,
               ExerciseFigure.isAnimated(exercise.pose, artwork: exercise.artwork) {
                HStack(spacing: CenitSpacing.group) {
                    let nextPhase = shownPhase(exercise) == .start
                    let playback = playing ? Text("Pausar animación") : Text("Reproducir animación")
                    let step = nextPhase ? Text("Final") : Text("Inicio")
                    RoundIconButton(reduceMotion ? step : playback,
                                    systemImage: reduceMotion ? (nextPhase ? "forward.end.fill" : "backward.end.fill")
                                        : (playing ? "pause.fill" : CenitSymbol.play)) {
                        if reduceMotion {
                            // Sin movimiento: cada toque cambia de fase, sin animar.
                            let shown = shownPhase(exercise)
                            playing = false
                            phase = shown == .start ? .end : .start
                        } else {
                            playing.toggle()
                        }
                    }
                    HStack(spacing: CenitSpacing.inline) {
                        ForEach(ExerciseFigure.Phase.allCases, id: \.self) { value in
                            Capsule()
                                .fill(value == shownPhase(exercise) ? CenitColor.label : CenitColor.tertiaryLabel)
                                .frame(width: value == shownPhase(exercise) ? Self.phaseOn : Self.phaseOff, height: Self.phaseOff)
                        }
                    }
                    .accessibilityHidden(true)
                    Text(phaseCaption(exercise))
                        .cenitFont(.meta)
                        .foregroundStyle(CenitColor.secondaryLabel)
                }
                .frame(maxWidth: .infinity)
                .task(id: playing && !reduceMotion && !frozen) {
                    guard playing, !reduceMotion, !frozen else { return }
                    // La figura del maniquí va a ritmo de una rep (unos 2 s ida y vuelta) con un fundido largo; el
                    // dibujo de respaldo, como antes.
                    let figura = exercise.artwork != nil
                    let espera = figura ? ExerciseArtwork.repSeconds / 2 : Self.phaseSeconds
                    let fundido = figura ? ExerciseArtwork.repSeconds * 0.4 : 0.4
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(espera))
                        if Task.isCancelled { break }
                        withAnimation(.easeInOut(duration: fundido)) { phase = phase == .start ? .end : .start }
                    }
                }
            }
        }
    }

    /// Con Reduce Motion, una fase quieta salvo que se toque: la figura del maniquí se queda en el inicio; el dibujo
    /// de respaldo, en el final (inventario §5.1).
    private func shownPhase(_ exercise: Exercise) -> ExerciseFigure.Phase {
        guard reduceMotion && playing && !frozen else { return phase }
        return exercise.artwork != nil ? .start : .end
    }

    /// "Inicio" o "Final"; el dibujo de respaldo avisa que es provisional.
    private func phaseCaption(_ exercise: Exercise) -> String {
        let fase = shownPhase(exercise) == .start ? String(localized: "Inicio") : String(localized: "Final")
        return exercise.artwork != nil ? fase : String(localized: "\(fase) · ilustración provisional")
    }

    private func phaseLabel(_ exercise: Exercise) -> String {
        if exercise.artwork != nil { return ExerciseImage.figureLabel(exercise.localizedName) }
        guard ExerciseFigure.isAnimated(exercise.pose) else { return exercise.localizedName }
        return shownPhase(exercise) == .start ? String(localized: "Inicio: mancuernas a los lados del pecho")
            : String(localized: "Final: brazos extendidos sobre el pecho")
    }

    /// El nombre grande y debajo músculo y equipo (sin el ícono, el video ya está arriba). Nunca se corta. Tres niveles con
    /// trabajo distinto: la etiqueta de color (músculo · equipo), el nombre grande y cómo se hace.
    private func cardTitle(_ data: FichaData) -> some View {
        // El ícono va a la altura del nombre (antes quedaba con la descripción y se veía suelto).
        HStack(alignment: .center, spacing: CenitSpacing.group) {
            cardTitleText(data)
            // Video ↔ figura con un ícono; muestra a dónde vas.
            if hasVideos(data) {
                RoundIconButton(cardPage == 0 ? Text("Ver la figura") : Text("Ver el video"),
                                systemImage: cardPage == 0 ? "figure.strengthtraining.traditional" : "film") {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { cardPage = cardPage == 0 ? 1 : 0 }
                }
                .sensoryFeedback(.selection, trigger: cardPage)
                .accessibilityIdentifier("ficha.verFigura")
            }
            if session != nil { optionsButton }
        }
    }

    private func hasVideos(_ data: FichaData) -> Bool {
        if case .videos = FichaTop.decide(videos: ExerciseVideos.curated(data.exercise.key), online: reach.isOnline) { return true }
        return false
    }

    private func cardTitleText(_ data: FichaData) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            TrainingSummaryText(data.eyebrow)
                // Un solo acento en la ficha: el dorado es del récord; la etiqueta va en gris.
                .cenitFont(.meta, weight: .semibold)
                .foregroundStyle(CenitColor.secondaryLabel)
            Text(data.exercise.localizedName)
                .cenitFont(.displayTitle, weight: .bold)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("ficha.nombre")
            if !data.detailWithoutEyebrow.isEmpty {
                TrainingSummaryText(data.detailWithoutEyebrow)
                    .cenitFont(.supporting)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func title(_ data: FichaData) -> some View {
        // Con la sangría de los títulos de sección (`CenitSectionHeader`): nombre, datos, pestañas y secciones empiezan
        // en la misma línea.
        VStack(alignment: .leading, spacing: CenitSpacing.inline) {
            Text(data.exercise.localizedName)
                .cenitFont(.displayTitle, weight: .semibold)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("ficha.nombre")
            TrainingSummaryText(data.detail)
                .cenitFont(.supporting)
                .foregroundStyle(CenitColor.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, CenitSpacing.inline)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Tus marcas

    @ViewBuilder
    private func marks(_ data: FichaData) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            if data.marks.isEmpty {
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text("Todavía no lo has hecho").cenitFont(.cardTitle)
                    Text("Tus marcas aparecen después de tu primera serie.").cenitFont(.supporting)
                        .foregroundStyle(CenitColor.secondaryLabel)
                }
            } else {
                if !data.exercise.measure.isTimed, let record = data.recordLine {
                    // Tocar el récord abre Tus récords de este ejercicio.
                    Button { reading.showsRecords = true } label: {
                        HStack(spacing: CenitSpacing.item) {
                            Image(systemName: "star.fill").accessibilityHidden(true)
                            Text(record).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").cenitFont(.chartLabel, weight: .semibold).accessibilityHidden(true)
                        }
                        .cenitFont(.supporting, weight: .semibold, numeric: true)
                        // El dorado de los récords en toda la app.
                        .foregroundStyle(data.recordIsToday ? CenitColor.Topic.record : CenitColor.label)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.minTapTarget, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cenitPress)
                    .accessibilityHint(Text("Abre tus récords de este ejercicio"))
                }
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    if data.exercise.measure.isTimed {
                        if let best = data.recordValue {
                            Text(best).cenitFont(.displayTitle, weight: .bold, numeric: true)
                                .foregroundStyle(CenitColor.Progress.strong.color)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Mayor duración de una serie").cenitText(.supporting)
                        } else {
                            Text("Aún no has registrado una serie por tiempo.").cenitText(.supporting)
                        }
                    } else if let oneRepMax = data.oneRepMax {
                        let number = Text(MassText.number(oneRepMax)).font(CenitTextStyle.heroNumber.font).monospacedDigit()
                            .foregroundStyle(CenitColor.Progress.strong.color)
                        let caption = Text("\(MassText.symbol()) · tu 1RM estimado").font(CenitTextStyle.bodyText.font.weight(.regular))
                            .foregroundStyle(CenitColor.secondaryLabel)
                        Text("\(number) \(caption)")
                            .accessibilityLabel(Text(oneRepMaxAccessibility(data)))
                        Text("Peso estimado para una repetición a partir de tus series.")
                            .cenitText(.meta)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if let best = data.bestSet {
                        let number = Text(verbatim: best).font(CenitTextStyle.heroNumber.font).monospacedDigit()
                            .foregroundStyle(CenitColor.Progress.strong.color)
                        let caption = Text("tu mejor serie").font(CenitTextStyle.bodyText.font.weight(.regular))
                            .foregroundStyle(CenitColor.secondaryLabel)
                        Text("\(number) \(caption)")
                    } else if let reps = data.marks.mostReps?.value.reps {
                        let number = Text(reps.formatted()).font(CenitTextStyle.heroNumber.font).monospacedDigit()
                        let caption = Text("reps · tu mejor serie").font(CenitTextStyle.bodyText.font.weight(.regular))
                            .foregroundStyle(CenitColor.secondaryLabel)
                        Text("\(number) \(caption)")
                    }

                }
                if let oneRepMax = data.oneRepMax, let heaviest = data.marks.heaviest?.value.weight, heaviest > 0 {
                    StrengthRuler(maxWeight: heaviest, oneRepMax: oneRepMax)
                        .padding(.bottom, CenitSpacing.item)
                }
                if !data.exercise.measure.isTimed { figures(data) }
            }
        }
    }

    private func oneRepMaxAccessibility(_ data: FichaData) -> String {
        guard let band = data.marks.oneRepMax else { return "" }
        return String(localized: "Tu 1RM estimado: \(MassText.whole(band.central)), entre \(MassText.whole(band.low)) y \(MassText.whole(band.high))")
    }

    @ViewBuilder
    private func figures(_ data: FichaData) -> some View {
        let items = [data.mostReps, data.bestVolume].compactMap { $0 }
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.group))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.group))
        layout {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                    Text(item.value).cenitFont(.cardTitle, numeric: true, rounded: true)
                    Text(item.caption).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Evolución

    @ViewBuilder
    private func evolution(_ data: FichaData) -> some View {
        if !data.sessions.isEmpty {
            @Bindable var controls = reading
            let evolution = data.evolution(range)
            let points = evolution.points.map { IndexPoint(date: $0.date, value: $0.value) }
            CenitSection(Text("Evolución")) {
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    if typeSize.isAccessibilitySize {
                        Picker(selection: $controls.range) {
                            ForEach(FichaRange.allCases, id: \.self) { Text($0.title).tag($0) }
                        } label: { Text("Evolución") }
                        .pickerStyle(.menu)
                        .tint(CenitColor.label)
                        .sensoryFeedback(.selection, trigger: range)
                    } else {
                        // Un toque suave al cambiar el rango.
                        SegmentedCapsule(selection: $controls.range, options: FichaRange.allCases.map { .init($0, title: Text($0.title)) })
                            .sensoryFeedback(.selection, trigger: range)
                    }
                    if evolution.isEmpty {
                        CenitEmptyState(systemImage: "chart.line.uptrend.xyaxis", title: Text("Sin sesiones en este periodo"))
                    } else if points.count >= 2, let first = points.first, let last = points.last, last.date > first.date {
                        // La línea lila de Tu fuerza: mantener y deslizar dice el peso de ese día.
                        VStack(alignment: .leading, spacing: CenitSpacing.item) {
                            StrengthStrandsChart(average: points, strands: [], lit: nil, scrubbed: scrubbed)
                                .frame(height: Self.chartHeight)
                                .chartScrubber(points: points, scrubbed: $scrubbed)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(Text(data.evolutionAccessibility(evolution)))
                                .accessibilityAddTraits(.isImage)
                            HStack {
                                TrainingSummaryText("\(HoyStrengthCard.day(first.date)) · \(MassText.string(first.value))")
                                Spacer(minLength: CenitSpacing.item)
                                TrainingSummaryText(String(localized: "Hoy · \(MassText.string(last.value))"))
                            }
                            .cenitText(.meta, numeric: true)
                            .accessibilityHidden(true)
                        }
                    } else {
                        EvolutionBars(values: evolution.points.map(\.value),
                                      accessibilityLabel: Text(data.evolutionAccessibility(evolution)))
                            .frame(height: Self.barsHeight, alignment: .bottom)
                    }
                    StagnationSentence(input: data.stagnation) { suggestion in
                        Text([data.evolutionNote(evolution), suggestion].compactMap { $0 }.joined(separator: " "))
                            .cenitFont(.meta)
                            .foregroundStyle(CenitColor.secondaryLabel)
                            .fixedSize(horizontal: false, vertical: true)
                            .contentTransition(.opacity)
                    }
                }
                .padding(CenitSpacing.cardPadding)
                .cenitRaisedCard()
            } trailing: {
                changeText(data, evolution, points: points)
            }
            .onChange(of: range) { scrubbed = nil }
        }
    }

    /// "+6 kg en 3 meses" en lila; al deslizar, "30 kg · 22 oct".
    private func changeText(_ data: FichaData, _ evolution: ExerciseProgress.Evolution, points: [IndexPoint]) -> some View {
        let shown = scrubbed.flatMap { date in points.first { $0.date == date } }
        return Text(shown.map { "\(MassText.string($0.value)) · \(HoyStrengthCard.day($0.date))" } ?? data.change(evolution, range: range))
            .cenitFont(.supporting, weight: .semibold, numeric: true)
            .foregroundStyle(shown != nil || evolution.change > 0 ? CenitColor.Progress.strong.color : CenitColor.secondaryLabel)
            .contentTransition(.numericText())
    }

    // MARK: Músculos

    private func muscles(_ data: FichaData) -> some View {
        let exercise = data.exercise
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.group))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        return VStack(alignment: .leading, spacing: CenitSpacing.group) {
            layout {
                MuscleMap(primary: Set([exercise.muscle.zone].compactMap { $0 }),
                          secondary: Set(exercise.secondaryMuscles.compactMap(\.zone)),
                          frontLabel: Text(data.mapLabel(front: true)), backLabel: Text(data.mapLabel(front: false)))
                    .frame(width: Self.mapColumn)
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    legend(data.primaryName, primary: true)
                    ForEach(exercise.secondaryMuscles, id: \.self) { legend($0.localizedName, primary: false) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func legend(_ name: String, primary: Bool) -> some View {
        HStack(spacing: CenitSpacing.item) {
            Circle()
                .fill(primary ? AnyShapeStyle(TypeColor()) : AnyShapeStyle(TypeColor().opacity(CenitOpacity.next.rawValue)))
                .frame(width: Self.legendDot, height: Self.legendDot)
            Text(name).cenitFont(.supporting)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(primary ? Text("\(name), principal") : Text("\(name), secundario"))
    }

    // MARK: Historial

    @ViewBuilder
    private func history(_ data: FichaData, all: Bool) -> some View {
        let rows = data.historyRows
        if rows.isEmpty {
            if all {
                CenitEmptyState(systemImage: "clock.arrow.circlepath", title: Text("Sin sesiones todavía"),
                                message: Text("Cada vez que lo hagas, aquí queda la fecha y tus series."))
            }
        } else if all {
            // En su pestaña, sin repetir «Historial» encima: la pestaña ya lo dice.
            historyCard(rows)
        } else {
            CenitSection(Text("Historial")) {
                VStack(spacing: 0) {
                    // En su pestaña, todas; en la columna del Duo, las últimas con «Ver todo».
                    let shown = all || reading.showsAllHistory ? rows : Array(rows.prefix(Self.historyRows))
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { RowSeparator() }
                        historyRow(row)
                    }
                }
                .padding(.vertical, CenitSpacing.inline)
                .cenitRaisedCard()
            } trailing: {
                if !all, rows.count > Self.historyRows {
                    Button {
                        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { reading.showsAllHistory.toggle() }
                    } label: {
                        Text(reading.showsAllHistory ? "Ver menos" : "Ver todo").cenitTouchTarget(text: .meta)
                    }
                    .buttonStyle(.plain)
                    .cenitText(.meta)
                }
            }
        }
    }

    private func historyCard(_ rows: [FichaHistoryRow]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { RowSeparator() }
                historyRow(row)
            }
        }
        .padding(.vertical, CenitSpacing.inline)
        .cenitRaisedCard()
    }

    private func historyRow(_ row: FichaHistoryRow) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline))
            : AnyLayout(HStackLayout(spacing: CenitSpacing.group))
        return layout {
            Text(row.label)
                .cenitFont(.supporting, weight: .medium)
                .foregroundStyle(CenitColor.secondaryLabel)
                .frame(minWidth: typeSize.isAccessibilitySize ? nil : Self.dateColumn, alignment: .leading)
            // Sin puntos sin leyenda: las series ya se leen en el resumen; solo si quedó incompleta lo dice.
            if row.pending > 0 {
                Text("\(row.done) de \(row.done + row.pending) series")
                    .cenitFont(.meta, numeric: true)
                    .foregroundStyle(CenitColor.secondaryLabel)
            }
            // Lo que cambió contra la sesión anterior (solo si subió o bajó) y tu mejor día con la estrella dorada.
            if let change = row.change, abs(change) > 0.01 {
                Text(MassText.string(change, sign: true))
                    .cenitFont(.meta, numeric: true)
                    .foregroundStyle(change > 0 ? CenitColor.label : CenitColor.secondaryLabel)
            }
            HStack(spacing: CenitSpacing.inline) {
                Text(row.summary)
                    .cenitFont(.supporting, weight: .semibold, numeric: true)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(row.isBest ? CenitColor.Topic.record : CenitColor.label)
                if row.isBest {
                    Image(systemName: "star.fill").font(CenitTextStyle.meta.font).foregroundStyle(CenitColor.Topic.record)
                        .accessibilityLabel(Text("Tu mejor sesión"))
                }
            }
            .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
        }
        .cenitListRow()
        .padding(.horizontal, CenitSpacing.rowInset)
        .accessibilityElement(children: .combine)
    }

    // MARK: Cómo se hace

    private func howTo(_ guide: LibraryCatalog.Guide) -> some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            ForEach(Array(guide.steps.enumerated()), id: \.offset) { index, step in
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.inline))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CenitSpacing.item))
                layout {
                    Text((index + 1).formatted())
                        .cenitFont(.supporting, weight: .semibold, numeric: true)
                        .foregroundStyle(CenitColor.label)
                        .frame(width: stepColumn, height: stepColumn)
                        .background(CenitColor.fill, in: Circle())
                    Text(step).fixedSize(horizontal: false, vertical: true)
                }
                .cenitFont(.bodyText)
                .padding(.horizontal, CenitSpacing.inline)
                .accessibilityElement(children: .combine)
            }
            if let mistakes = guide.mistakes {
                RowSeparator()
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    Text("Errores comunes")
                        .cenitFont(.supporting, weight: .semibold)
                        .accessibilityAddTraits(.isHeader)
                    Text(mistakes)
                        .cenitFont(.supporting)
                        .foregroundStyle(CenitColor.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, CenitSpacing.inline)
            }
        }
    }

    // MARK: Tu nota

    private func note(_ data: FichaData) -> some View {
        let text = data.note(routines: routines, origin: origin)
        return CenitSection(Text("Tu nota")) {
            Text(text ?? String(localized: "Sin nota. Escribe algo para la próxima vez."))
                .cenitFont(.bodyText)
                .foregroundStyle(text == nil ? CenitColor.secondaryLabel : CenitColor.label)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CenitSpacing.cardPadding)
                .cenitRaisedCard()
        } trailing: {
            Button("Editar") {
                if let session { session.note() } else { actions.sheet = .note(key) }
            }
            .buttonStyle(.plain)
            .cenitText(.meta)
            .cenitTouchTarget(text: .meta)
            .accessibilityLabel(Text("Editar tu nota"))
        }
    }

    // MARK: Alternativas

    @ViewBuilder
    private func alternatives(_ items: [FichaAlternative]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { RowSeparator() }
                        Button {
                            reading.alternative = FichaTarget(key: item.key, group: LibraryGroup(matches.first?.muscle ?? .chest))
                        } label: {
                            CenitAdaptiveRow {
                                VStack(alignment: .leading, spacing: CenitSpacing.line) {
                                    Text(item.name).cenitFont(.bodyText)
                                    TrainingSummaryText(item.meta).cenitFont(.meta).foregroundStyle(CenitColor.secondaryLabel)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Text(item.load)
                                    .cenitFont(.supporting, numeric: true)
                                    .foregroundStyle(CenitColor.secondaryLabel)
                            }
                            .cenitListRow()
                            .padding(.horizontal, CenitSpacing.rowInset)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint(Text("Abre su ficha"))
                        .accessibilityIdentifier("ficha.alternativa.\(item.key)")
                }
            }
        }
    }

    // MARK: Lo de tu rutina

    /// El detalle mantiene la identidad aunque la persona renombre la rutina.
    private var fromRoutine: Routine? { origin.sourceRoutine(in: routines) }

    /// Lo que toca hoy en la rutina, como su tarjeta en el detalle: un punto por serie, el peso y las reps, lo que sube y la
    /// última vez; "3 series" lleva a Editar la rutina.
    @ViewBuilder
    private func inRoutine(_ routine: Routine) -> some View {
        let detail = RoutineDetailData(routine: routine, routines: routines, workouts: workouts, now: app.now)
        if let row = origin.sourceRow(in: detail, exerciseKey: key) {
            CenitSection(Text("Hoy en \(routine.localizedName)")) {
                // Renglones simples, ícono y texto: nada de tarjeta dentro de tarjeta ni cápsulas.
                VStack(spacing: 0) {
                    Button { editor = .edit(routine.key) } label: {
                        HStack(spacing: CenitSpacing.group) {
                            Image(systemName: "list.bullet").cenitIcon(.inButton).foregroundStyle(CenitColor.secondaryLabel)
                                .accessibilityHidden(true)
                            TrainingSummaryText("\(String(localized: "\(row.sets) series")) · \(row.target)")
                                .cenitFont(.bodyText, numeric: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right").cenitIcon(.chevron).foregroundStyle(CenitColor.tertiaryLabel)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, CenitSpacing.rowInset)
                        .frame(minHeight: CenitButtonHeight.row)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cenitPress)
                    .accessibilityHint(Text("Cambia las series en Editar"))
                    if let up = row.up {
                        RowSeparator()
                        HStack(spacing: CenitSpacing.group) {
                            Image(systemName: "arrow.up.right").cenitIcon(.inButton).accessibilityHidden(true)
                            Text(up).cenitFont(.bodyText, weight: .semibold, numeric: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .foregroundStyle(CenitColor.Progress.strong.color)
                        .padding(.horizontal, CenitSpacing.rowInset)
                        .frame(minHeight: CenitButtonHeight.row)
                    }
                    if let last = row.last {
                        RowSeparator()
                        HStack(spacing: CenitSpacing.group) {
                            Image(systemName: "clock.arrow.circlepath").cenitIcon(.inButton)
                                .foregroundStyle(CenitColor.secondaryLabel).accessibilityHidden(true)
                            Text(last).cenitText(.supporting, numeric: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, CenitSpacing.rowInset)
                        .frame(minHeight: CenitButtonHeight.row)
                    }
                }
                .padding(.vertical, CenitSpacing.inline)
                .cenitRaisedCard()
            }
        }
    }

    // MARK: Buscar más en YouTube

    /// Los videos escogidos ya van arriba; aquí queda solo la búsqueda. Sin internet: apagada.
    @ViewBuilder
    private func youTube(_ data: FichaData) -> some View {
        let search = ExerciseVideos.searchURL(name: data.exercise.localizedName)
        linkRow(Text("Buscar más en YouTube"), value: reach.isOnline ? nil : Text("Sin conexión"), url: search)
            .disabled(!reach.isOnline)
    }

    /// Un renglón que sale de Cénit: el título, un valor opcional y ↗.
    private func linkRow(_ title: Text, value: Text?, url: URL) -> some View {
        Button { openURL(url) } label: {
            HStack(spacing: CenitSpacing.group) {
                title.cenitFont(.bodyText).frame(maxWidth: .infinity, alignment: .leading)
                if let value { value.cenitText(.meta) }
                Image(systemName: CenitSymbol.external)
                    .cenitIcon(.chevron)
                    .foregroundStyle(CenitColor.tertiaryLabel)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CenitSpacing.rowInset)
            .frame(minHeight: CenitButtonHeight.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityHint(Text("Abre YouTube"))
    }

    // MARK: Medidas

    private static let figureSize: CGFloat = 240
    /// FA: la figura dentro del carrusel, a la altura del video.
    private static let carouselFigure: CGFloat = 150
    private static let figureBox: CGFloat = 250
    private static let phaseOn: CGFloat = 22
    private static let phaseOff: CGFloat = 6
    private static let phaseSeconds = 1.4
    private static let barsHeight: CGFloat = 130
    /// La línea de la Evolución, del alto de Tu fuerza.
    private static let chartHeight: CGFloat = HoyStrengthCard.chartHeight
    private static let mapColumn: CGFloat = 140
    private static let legendDot: CGFloat = 10
    private static let historyRows = 4
    private static let dateColumn: CGFloat = 92
    @ScaledMetric(relativeTo: .subheadline) private var stepColumn: CGFloat = 30
    /// El ancho de una miniatura en «Videos» (16:9): asoma la tercera para invitar a deslizar.
    private static let videoTile: CGFloat = 176
    /// Como hoja, la portada baja lo de la manija y los botones.
    private static let sheetHeroTop: CGFloat = CenitSpacing.xxl + CenitSpacing.l  // diseño: libre — aire bajo la barra de la hoja, sin rol equivalente
    /// Sin videos, la figura baja lo de los botones de arriba.
    private static let figureTop: CGFloat = CenitSpacing.xxl * 2  // diseño: libre — aire de la figura sin conexión, sin rol equivalente
    /// El aire al final: lo último pasa la barra de pestañas flotante.
    private static let bottomAir: CGFloat = 64

    /// `-cenitScreen ficha-menu-sesion | ficha-menu-biblioteca`: abre el menú ···; las fichas, quietas en la fase de inicio.
    private func openDemo() {
        guard let demo = DemoScreen.fromLaunchArguments(), demo.isLibrary else { return }
        frozen = true
        guard demo == .fichaMenuSesion || demo == .fichaMenuBiblioteca, actions.sheet == nil else { return }
        // Después de que la ficha termina de presentarse (una hoja no se presenta mientras otra entra).
        Task {
            try? await Task.sleep(for: .milliseconds(demo == .fichaMenuSesion ? 2000 : 900))
            actions.sheet = .menu(key)
        }
    }
}

/// Las pestañas de la ficha (tercera pasada): texto con una raya lila bajo la elegida y una línea fina debajo de todas. Son
/// pestañas de contenido (cambian lo que se ve abajo), no un selector de opciones: por eso no son el segmentado de
/// iOS.
struct FichaTabBar: View {
    @Binding var selection: FichaTab
    /// En una columna, un selector compacto en cápsula (no texto del tamaño de un título).
    var compact = false
    @Namespace private var underline
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if compact, !typeSize.isAccessibilitySize { capsules } else { lined }
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var capsules: some View {
        HStack(spacing: 0) {
            ForEach(FichaTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { selection = tab }
                } label: {
                    Text(tab.title)
                        .cenitFont(.supporting, weight: selection == tab ? .semibold : .regular)
                        .foregroundStyle(selection == tab ? CenitColor.label : CenitColor.secondaryLabel)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: CenitButtonHeight.filter)
                        .background {
                            if selection == tab {
                                Capsule().fill(CenitColor.cardFrame).matchedGeometryEffect(id: "pastilla", in: underline)
                            }
                        }
                        .cenitTouchTarget(height: CenitButtonHeight.filter)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == tab ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(CenitStroke.hairline)
        .background(CenitColor.fill, in: Capsule())
        // Pegada arriba al bajar: con su aire, no a ras de la orilla.
        .padding(.vertical, CenitSpacing.inline)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ficha.pestanas")
    }

    private var lined: some View {
        // Con letra muy grande las tres no caben: se deslizan de lado en vez de cortarse.
        ScrollView(.horizontal) { tabs }  // diseño: libre — pestañas que se deslizan con letra muy grande
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .overlay(alignment: .bottom) {
                Rectangle().fill(CenitColor.separator).frame(height: CenitStroke.separator)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ficha.pestanas")
    }

    private var tabs: some View {
        HStack(spacing: CenitSpacing.l) {  // diseño: libre — separación entre pestañas de texto
            ForEach(FichaTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { selection = tab }
                } label: {
                    Text(tab.title)
                        .cenitFont(.bodyText, weight: .semibold)
                        .foregroundStyle(selection == tab ? CenitColor.label : CenitColor.secondaryLabel)
                        .fixedSize()
                        .padding(.bottom, CenitSpacing.group)
                        .overlay(alignment: .bottom) {
                            if selection == tab {
                                Capsule().fill(CenitColor.Progress.strong.color)
                                    .frame(height: CenitStroke.now)
                                    .matchedGeometryEffect(id: "raya", in: underline)
                            }
                        }
                    .padding(.top, CenitSpacing.group)
                    .frame(minHeight: CenitButtonHeight.minTapTarget, alignment: .bottom)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == tab ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.leading, CenitSpacing.inline)
    }
}

extension EnvironmentValues {
    /// Lo que el sistema ocupa a cada lado de la ficha de una columna (la columna de la hora en el Duo cerrado).
    @Entry var fichaSides = EdgeInsets()
}

extension View {
    /// El margen de la pantalla más lo que ocupa el sistema a cada lado (nil: sin margen, en la columna del Duo abierto).
    func fichaMargins(_ sides: EdgeInsets?) -> some View {
        modifier(FichaPageMargins(sides: sides))
    }
}

private struct FichaPageMargins: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontal
    @Environment(\.verticalSizeClass) private var vertical
    let sides: EdgeInsets?

    func body(content: Content) -> some View {
        let rail = sides ?? EdgeInsets()
        let margins = BalancedEdgesMath.pageMargins(rail: rail, compactPortrait: horizontal == .compact && vertical != .compact)
        content.padding(sides == nil ? EdgeInsets() : margins).padding(rail)
    }
}

/// Aísla los enlaces de navegación de las consultas SwiftData y del contenido que se desplaza.
private struct FichaDestinations: ViewModifier {
    let key: String
    let reading: FichaReading
    @State private var alternative: FichaTarget?
    @State private var showsRecords = false

    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $alternative) { target in
                FichaDestination(route: .exercise(target), isOpen: reading.alternative != nil)
            }
            .navigationDestination(isPresented: $showsRecords) {
                FichaDestination(route: .records(key), isOpen: reading.showsRecords)
            }
            .onChange(of: reading.alternative, initial: true) { _, target in alternative = target }
            .onChange(of: reading.showsRecords, initial: true) { _, active in showsRecords = active }
            .onChange(of: alternative) { old, new in
                if new == nil, old == reading.alternative { reading.alternative = nil }
            }
            .onChange(of: showsRecords) { _, active in
                if !active { reading.showsRecords = false }
            }
    }
}

/// Un destino que se quita él mismo, también si cambia lo que se está leyendo (ver `ClosesItself`).
private struct FichaDestination: View {
    let route: FichaDestinationPage.Route
    let isOpen: Bool

    var body: some View {
        ClosesItself { close in
            FichaDestinationPage(route: route, back: close)
                .equatable()
                .onChange(of: isOpen) { _, isOpen in if !isOpen { close() } }
        }
    }
}

/// El contenido de cada destino observa sus propios datos. Evita recrear las consultas y
/// toda la página si SwiftUI solo volvió a construir la acción de regreso de la misma pila.
private struct FichaDestinationPage: View, Equatable {
    fileprivate enum Route {
        case exercise(FichaTarget)
        case records(String)
    }

    let route: Route
    let back: () -> Void

    private enum Identity: Equatable, Sendable {
        case exercise(ObjectIdentifier)
        case records(String)
    }
    private nonisolated let identity: Identity

    init(route: Route, back: @escaping () -> Void) {
        self.route = route
        self.back = back
        switch route {
        case .exercise(let target): identity = .exercise(ObjectIdentifier(target.reading))
        case .records(let key): identity = .records(key)
        }
    }

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.identity == rhs.identity
    }

    @ViewBuilder var body: some View {
        switch route {
        case .exercise(let target):
            FichaView(key: target.key, origin: .library(target.group), reading: target.reading, onBack: back)
        case .records(let key):
            RecordsView(period: .all, exerciseKey: key, onBack: back)
        }
    }
}
