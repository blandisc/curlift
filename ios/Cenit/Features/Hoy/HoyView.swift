import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport
import CenitFigures

/// La pestaña Entrenar (Hoy v11, antes "Hoy"): el escenario (el logotipo vivo y el avatar, la semana en pistas, la tarjeta
/// del día y "Empezar ya"), "Cómo vas" y tus rutinas. Nada brinca al elegir un día: la franja se desliza, la tarjeta mide
/// lo mismo y cambia con fundido. Tocar un descanso (hoy o lo que viene) abre el menú del sistema para asignarle una rutina
/// solo esa semana. Debajo de la franja, la meta de la semana en un medidor; en la tarjeta de hoy, el récord a tu alcance.
/// Su `NavigationStack` lleva a Rutinas y programas, el Detalle de rutina, Tu programa, Explorar y, desde Cómo vas, Tu
/// progreso con sus destinos (Historial, Sesión pasada, Tus récords, Peso corporal y Metas).
struct HoyView: View {
    // El contenido de NavigationStack tiene su propio árbol de accesibilidad. Observar las hojas
    // aquí evita recalcular la portada y el historial cada vez que se abre una.
    private struct BehindSheet: ViewModifier {
        let stage: HoyStage?
        let deck: HoyDeckMotion
        @Environment(AppModel.self) private var app
        @Environment(\.scenePhase) private var phase
        @State private var touching = false
        @State private var scrolling = false

        private var idle: Bool {
            phase == .active && app.tab == .entrenar && app.landing == nil && !app.isSessionPresented
                && stage?.panes.isEmpty == true && !touching && !scrolling && deck.destination == nil
        }

        func body(content: Content) -> some View {
            content.accessibilityElement(children: .contain)
                .accessibilityHidden(stage?.panes.isEmpty == false)
                .gesture(HomeTouch { touching = $0 })
                .onScrollPhaseChange { _, phase in scrolling = phase != .idle }
                .task(id: idle ? stage?.facts?.snapshot : nil, priority: .background) {
                    if idle { await stage?.facts?.prepareSheets { idle } }
                }
        }
    }

    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var scheme
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Routine.createdAt) private var routines: [Routine]
    @Query(sort: \Workout.startedAt) private var workouts: [Workout]
    @Query(filter: #Predicate<EnrolledProgram> { $0.endedAt == nil }, sort: \EnrolledProgram.startedAt, order: .reverse)
    private var activePrograms: [EnrolledProgram]
    @Query(sort: \DaySwap.createdAt) private var swaps: [DaySwap]
    @Query private var goals: [WeeklyGoals]
    /// Cuándo terminó "Antes de empezar": lo planeado de antes no sale "sin hacer".
    @Query private var onboarding: [OnboardingState]

    @AppStorage("cenit.hoy.retorno.oculto") private var dismissedReturnDay = ""
    @State private var selectedDay: Int?
    /// Lo que ocupa el sistema a cada lado (la columna de la hora y las pestañas en el Duo cerrado).
    @Environment(\.cenitPageMargins) private var margins
    @State private var sideInsets = EdgeInsets()
    @State private var isLandscape = false
    /// Si la página ya bajó: los círculos se apagaron y ya no se tocan.
    @State private var scrolledUnder = false
    @State private var page = ScrollPosition()
    /// La semana del día elegido (0: esta).
    @State private var weekOffset = 0
    /// Lo que lleva movido el mazo de tarjetas (`HoyDeck`): lo comparten las tarjetas y la entrada.
    @State private var deckMotion = HoyDeckMotion()
    /// Lo que acaba de pasar en el Inicio, con «Deshacer».
    @State private var notice: HoyNotice?
    /// El carrete de semanas: dónde está y qué tan ancho es (para saber si hoy se ve).
    @State private var reel = ScrollPosition(idType: Int.self)
    @State private var reelFrame = ReelFrame()
    /// Lo que mide una semana: todo el ancho de la página, sin la columna del sistema.
    @State private var reelWidth: CGFloat = 0
    /// El día levantado para moverlo (índice de la semana).
    @State private var moving: Int?
    @State private var path: [EntrenarRoute] = []
    /// La semana abierta (se esconde detrás de la fecha y se abre al tocarla).
    @State private var weekShown = false
    /// Cuánto lleva la apertura de la app, de 0 a 1 (`HoyEntryRamp`).
    @State private var opening = HoyOpening()
    /// "Récord posible" guardado: planear la rutina cuesta y la pantalla se redibuja al cambiar de día o abrir algo.
    @State private var reachableMemo = ReachableMemo()
    /// Ya se intentó leer el historial en segundo plano (`WorkoutDigest.warm`): desde ahí se dibuja todo.
    @State private var historyRead = false
    /// Importar plan v3 (desde Explorar), a pantalla completa.
    @State private var importing = false
    /// `-cenitScreen editar-rutina | dias-rutina | dias-rutina-cambio | sube`: el editor abierto sobre Entrenar.
    @State private var demoEditor: RoutineEditorTarget?
    @State private var logging = false
    @State private var logDay: Date?
    @State private var loggedID: PersistentIdentifier?
    @State private var adjusting: Routine?
    @State private var pendingStart: (Routine, Planner.Plan)?
    /// Contraído o extendido, y las hojas que crecen desde sus fichas.
    @State private var mode = HoyModeMotion()
    @Environment(\.hoyStage) private var stage
    /// Crear rutina: el editor vacío (Editar rutina v2).
    @State private var creating = false
    /// Un récord de Tus récords abre la ficha de su ejercicio.
    @State private var ficha: FichaTarget?
    @Query(filter: #Predicate<Workout> { $0.endedAt != nil }, sort: \Workout.startedAt) private var finishedWorkouts: [Workout]

    /// Sin un solo entrenamiento terminado: el primer día.
    static func isFirstDay(_ workouts: [Workout]) -> Bool { workouts.allSatisfy { $0.endedAt == nil } }
    /// La consulta de los terminados ya lo sabe; no se recorre todo.
    private var isFirstDay: Bool { finishedWorkouts.isEmpty }
    /// Con años de historial, lo que lo recorre (récords, consejo y Cómo vas) espera a que se lea en segundo plano; la
    /// portada y la semana salen de inmediato.
    private var isReadingHistory: Bool { !historyRead && (preparingHistory || WorkoutDigest.needsWarming(finishedWorkouts)) }
    /// Se está leyendo o calculando un historial largo: Cómo vas aparece cuando ya está hecho.
    @State private var preparingHistory = false
    @State private var howYouDoMemo = HowYouDoMemo()
    @State private var strandsMemo = StrandsMemo()
    /// Cuántas veces se mostró lo que recorre el historial (pruebas).
    static private(set) var historyShown = 0
    static private(set) var deckRootPasses = 0
    #if DEBUG
    var inspectDeck: ((HoyDeckMotion, Int, @escaping (Int) -> Void) -> Void)?
    #endif
    /// La semana y Cómo vas calculados: elegir un día, abrir la semana, mover o deslizar el carrete no los rehace; solo otro
    /// día, otra semana, otro guardado o otros cambios de día. Lo descartado de la tarjeta del consejo y las semanas ligeras
    /// (`HoyNudge`).
    @AppStorage("cenit.hoy.consejos.ocultos") private var dismissedNudges = ""
    @AppStorage(LightWeek.defaultsKey) private var lightWeeks = Data()
    @State private var noticeMemo = RenderMemo<NudgeKey, HoyNotices>()
    @State private var planMemo = RenderMemo<NudgeKey, HoyLightPlan>()
    @State private var nudgeMemo = RenderMemo<NudgeKey, HoyNudge?>()
    @State private var hoyMemo = RenderMemo<HoyKey, HoyData>()
    @State private var weekMemo = RenderMemo<HoyKey, TrainingWeekData>()
    /// Las demás semanas del carrete: recorren todo el historial y se redibujan al deslizar.
    @State private var otherWeeks = WeekMemo()
    /// Semanas que se pueden ver hacia adelante (del plan).
    static let futureWeeks = 4

    var body: some View {
        NavigationStack(path: $path) {
            // Sin datos, la misma pantalla que con datos, vacía. La semana escondida bajo la fecha, tu primer entrenamiento
            // en lugar de la portada, Cómo vas en su estado vacío y, donde irán tus rutinas, las tres formas de tener la
            // tuya.
            regular
            .modifier(BehindSheet(stage: stage, deck: deckMotion))
            .ownHeader()
            .navigationDestination(for: EntrenarRoute.self) { route in
                // Historial y Récords ya descuentan la barra en su propia lista.
                switch route {
                case .history, .records: destination(route)
                default: destination(route).miniBarClearance()
                }
            }
            // La ficha entra de lado; a pantalla completa salía girada al abrir el Duo.
            .navigationDestination(item: $ficha) { target in
                FichaView(key: target.key, origin: .library(target.group), onBack: { ficha = nil })
            }
        }
        // Lo que falta por llegar del recorrido va encima del Inicio y debajo de las pestañas.
        .overlay { if let landing = app.landing { RecorridoLandingLayer(landing: landing, app: app) } }
        .task(id: app.landing.map(ObjectIdentifier.init)) { await land() }
        .fullScreenCover(isPresented: $importing) {
            ImportFlowView(model: ImportModel(library: { [context] in LibraryExercise.all(in: context) }),
                           programSink: EnrollingProgramSink(now: app.now))
        }
        .fullScreenCover(isPresented: $creating) { RoutineEditorView(target: .new) }
        .fullScreenCover(item: $demoEditor) { RoutineEditorView(target: $0) }
        .sheet(isPresented: $logging, onDismiss: {
            logDay = nil
            guard let id = loggedID else { return }
            loggedID = nil
            app.editsPastSession = id
            path.append(.session(id))
        }) {
            LogForgottenSheet(now: app.now, day: logDay) { loggedID = $0 }
        }
        .sheet(item: $adjusting, onDismiss: {
            guard let (routine, plan) = pendingStart else { return }
            pendingStart = nil
            if !routine.isDeleted { app.start(routine, context: context, preparedPlan: plan) }
        }) { routine in
            HoyShortSheet(routine: routine, now: app.now) { plan in
                pendingStart = (routine, plan)
                adjusting = nil
            }
        }
        .onAppear(perform: openDemo)
        .onAppear(perform: openRequested)
        .onAppear(perform: prepareStage)
        // Otra pantalla encima (Ajustes, la sesión): las hojas del Inicio ya no están.
        .onChange(of: path.isEmpty) { _, isHome in if !isHome { stage?.closeAll() } }
        #if DEBUG
        .task {
            guard let sheet = LaunchFlags.string("cenitHoja"), ["ligera", "adaptar"].contains(sheet) else { return }
            try? await Task.sleep(for: .seconds(2))
            if sheet == "ligera" { stage?.open(.notice, from: nil, tile: "notice") }
            if sheet == "adaptar" { adjusting = weekData(0).days.first { $0.kind == .today }.flatMap { weekData(0).routine($0.routineKey) } }
        }
        #endif
        .onChange(of: app.entrenarRoute) { openRequested() }
    }

    // MARK: Del recorrido

    /// Vienes del recorrido: el Inicio ya está armado debajo, el recorrido se quita y su tarjeta viaja a la de hoy.
    private func land() async {
        guard let landing = app.landing else { return }
        await HoyEntryRamp.ready { historyRead && landing.places.isMeasured }
        // Lo que se midió solo vale en la misma pantalla: si abriste o cerraste el Duo, se funde.
        landing.ready(keeps: app.takeWalkthroughHandoff(screen: landing.screen) != nil)
        guard landing.carries else { return }
        // Hasta que el recorrido se quite; con tope, por si nunca avisa.
        for _ in 0..<150 where !landing.isBare { try? await Task.sleep(for: .milliseconds(16)) }
        guard app.landing === landing else { return }
        #if DEBUG
        FrameMeter.exit("4 viaje")
        #endif
        // Con Reducir movimiento nada viaja (`isStill`): el avance solo reparte los fundidos en orden.
        withAnimation(CenitMotion.animation(CenitMotion.run(RecorridoLanding.seconds), reduceMotion: false), // diseño: libre — solo funde
                      completionCriteria: .logicallyComplete) {
            landing.p = 1
        } completion: { [app] in
            if app.landing === landing { app.landing = nil }
            #if DEBUG
            FrameMeter.exit("5 llegó", ends: true)
            #endif
        }
    }

    private var landingShare: HoyLandingShare {
        guard let landing = app.landing, landing.carries, !landing.isStill else { return HoyLandingShare() }
        return HoyLandingShare(p: landing.p, ahead: landing.goal?.ahead ?? 0, carriesRow: landing.frame?.isLargeType == false)
    }

    /// Lo que mide una pieza, solo mientras el recorrido espera encima.
    private func place(_ set: @escaping (RecorridoLanding, CGRect) -> Void) -> some ViewModifier {
        HoyPlace(isOn: app.landing != nil) { [app] rect in if let landing = app.landing { set(landing, rect) } }
    }

    // MARK: Navegación

    /// Lo que se pidió abrir aquí (Ver todas, una rutina, Explorar; el Primer día; Tú).
    private func openRequested() {
        guard let route = app.entrenarRoute else { return }
        app.entrenarRoute = nil
        // Rutinas y Tu progreso se piden desde arriba: la pila vuelve a ellas (no se cae en lo que quedó abierto).
        path = route == .routines || path.isEmpty ? [route] : path + [route]
    }

    @ViewBuilder
    private func destination(_ route: EntrenarRoute) -> some View {
        switch route {
        case .routines:
            RoutinesView(onRoutine: { path.append(.routine($0)) }, onProgram: { path.append(.program($0)) },
                         onExplore: { path.append(.explore) })
        case .routine(let key):
            RoutineDetailView(routineKey: key)
        case .program(let id):
            ProgramScreen(programID: id, onRoutine: { path.append(.routine($0)) }, onExplore: { path.append(.explore) },
                        onStarted: { path.removeLast(); path.append(.program(nil)) }, onGyms: { path.append(.gyms) })
        case .explore:
            ProgramDeckView(onActive: { path.append(.program(nil)) }, onStarted: { path.removeLast(); path.append(.program(nil)) },
                            onImport: { importing = true })
        case .gyms:
            GymView(onBack: { path.removeLast() })
        case .history:
            HistorialView(onBack: { path.removeLast() }, onOpen: { path.append(.session($0)) })
        case .session(let id):
            if let workout = finishedWorkouts.first(where: { $0.persistentModelID == id }) {
                PastSessionView(workout: workout, onBack: { path.removeLast() }, onDeleted: { path.removeLast() })
            }
        case .records(let period):
            RecordsView(period: period, onBack: { path.removeLast() }, onOpen: openFicha, onOpenSession: { path.append(.session($0)) })
        case .goals:
            GoalsView(onBack: { path.removeLast() })
        }
    }

    private func openFicha(_ key: String) {
        let found = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first
        ficha = FichaTarget(key: key, group: LibraryGroup(found?.muscle ?? .chest))
    }

    /// `-cenitScreen rutinas | rutina | rutina-sin-foto | programa | explorar`: abre la pantalla empujada.
    private func openDemo() {
        guard path.isEmpty else { return }
        switch DemoScreen.fromLaunchArguments() {
        case .rutinas: path = [.routines]
        case .rutina, .fichaRutina: path = [.routines, .routine(Seed.pushKey)]
        case .rutinaSinFoto: path = [.routines, .routine(Seed.pullKey)]
        case .programa, .agregadoTMPrograma: path = [.routines, .program(nil)]
        case .explorar: path = [.routines, .explore]
        case .editarRutina, .diasRutina, .diasRutinaCambio, .sube: if demoEditor == nil { demoEditor = .edit(Seed.pushKey) }
        case .historial, .historialRegistrar: path = [.history]
        case .sesionPasada, .sesionPasadaMenu, .sesionPasadaEditar:
            if let today = finishedWorkouts.last { path = [.history, .session(today.persistentModelID)] }
        case .records: path = [.records(.threeMonths)]
        default: openRoute()
        }
    }

    /// `-cenitRuta historial | rutina:Pierna | sesion:20` (capturas): lo que abre un toque del Inicio, con la semana como está.
    private func openRoute() {
        #if DEBUG
        guard let raw = LaunchFlags.string("cenitRuta") else { return }
        let parts = raw.split(separator: ":").map(String.init)
        switch parts.first {
        case "historial": path = [.history]
        case "rutina": if let routine = routines.first(where: { $0.localizedName == parts.last }) { path = [.routine(routine.key)] }
        case "sesion":
            if let found = finishedWorkouts.last(where: { WeekPlan.calendar.component(.day, from: $0.startedAt) == Int(parts.last ?? "") }) {
                path = [.session(found.persistentModelID)]
            }
        default: break
        }
        #endif
    }

    @ViewBuilder
    private var regular: some View {
        let _ = Self.deckRootPasses += 1
        let swapValues = swaps.map(\.value)
        let goalValues = goals.first.map(TrainingWeekData.GoalValues.init) ?? .init()
        let reading = isReadingHistory
        let key = hoyKey(reading: reading)
        let data = hoyMemo.value(for: key) {
            HoyData(now: app.now, routines: routines, workouts: workouts, program: activePrograms.first,
                    weekOffset: weekOffset, swaps: swapValues, startedAt: onboarding.first?.completedAt, countsRecords: !reading)
        }
        let selected = min(selectedDay ?? (data.isCurrentWeek ? data.todayIndex : 0), max(0, data.days.count - 1))
        // La semana de Cómo vas no depende de la semana que se ve arriba.
        let trainingWeek = weekMemo.value(for: HoyKey(copying: key, weekOffset: 0)) {
            TrainingWeekData(now: app.now, routines: routines, workouts: workouts, goals: goalValues,
                             program: activePrograms.first, swaps: swapValues)
        }
        ScrollViewReader { proxy in
        ScrollView {
            home(data, key: key, selected: selected, reading: reading, week: trainingWeek)
        }
        .scrollPosition($page)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > HoyEntryPlace.fades } action: { _, under in scrolledUnder = under }
        // Arriba oscurece la entrada (su velo); abajo, el sistema.
        .scrollEdgeEffectHidden(true, for: .top)
        .scrollEdgeEffectHidden(!scrolledUnder, for: [.bottom, .horizontal])
        // Con la columna del sistema solo de un lado (Duo cerrado de lado), el contenido se centraba en lo que sobra y se
        // veía corrido. Se deja el mismo margen del otro lado para que quede al centro de la pantalla. Solo acostado: parado
        // y cerrado se queda cargado a la izquierda, con el aire a la derecha para la columna.
        .safeAreaPadding(.leading, isLandscape ? max(0, sideInsets.trailing - sideInsets.leading) : 0)
        .safeAreaPadding(.trailing, isLandscape ? max(0, sideInsets.leading - sideInsets.trailing) : 0)
        .miniBarClearance()
        // Medido por fuera del relleno de arriba: lo que deja el sistema, no lo que se agrega aquí.
        .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { sideInsets = $0 }
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isLandscape = $0 }
        // Cada pantalla recuerda su modo: el Duo cerrado abre contraído; abierto, o en un iPhone normal, extendido.
        .onGeometryChange(for: HoyModeMotion.Screen.self) { proxy in
            let safe = proxy.safeAreaInsets
            return .of(CGSize(width: proxy.size.width + safe.leading + safe.trailing, height: proxy.size.height + safe.top + safe.bottom))
        } action: { mode.move(to: $0) }
        .task {
            // `-cenitScroll fondo | como-vas | rapido` (capturas): al final o con la zona arriba.
            switch DemoClock.scrollTarget ?? DemoScreen.fromLaunchArguments()?.firstDayScroll {
            case "fondo": proxy.scrollTo("fondo", anchor: .bottom)
            case "rapido":
                // Los inicios rápidos al centro (capturas con letra grande, donde quedan abajo de la pantalla).
                try? await Task.sleep(for: .milliseconds(300))
                proxy.scrollTo("rapido", anchor: .center)
            case "como-vas":
                try? await Task.sleep(for: .milliseconds(300))
                proxy.scrollTo("como-vas", anchor: .top)
            case "como-vas-2":
                // Capturas de pantalla completa: el final de Cómo vas (Constancia, Todo tu progreso y Cuerpo).
                try? await Task.sleep(for: .milliseconds(300))
                proxy.scrollTo("como-vas", anchor: .bottom)
            default: break
            }
        }
        }
        .background(alignment: .top) {
            // La luz tenue de la rutina que ves se posa sobre el fondo de la página, y se cruza al pasar de tarjeta.
            if scheme == .dark {
                let (deck, slots, at) = cards(data, selected: selected)
                HoyDeckLight(colors: slots.map { deck.color($0, session: app.session) }, settled: at, motion: deckMotion,
                             strength: Self.routineLight, radius: Self.routineLightRadius)
                    .ignoresSafeArea(edges: [.top, .horizontal])
            }
        }
        .modifier(HoyNoticeToast(notice: $notice))
        .cenitBalancedEdges()
        .cenitStagePage()
        .foregroundStyle(CenitColor.label)
        .sensoryFeedback(.selection, trigger: selectedDay)
        .sensoryFeedback(.impact(weight: .light), trigger: moving)
        .task {
            guard opening.arrived == 0 else { return }
            HoyEntryRamp.played = true
            await HoyEntryRamp.ready { historyRead }
            HoyEntryRamp.start(reduceMotion: reduceMotion)
            withAnimation(CenitMotion.animation(HoyEntryRamp.opening, reduceMotion: reduceMotion)) { opening.arrived = 1 }
            try? await Task.sleep(for: .seconds(1))
            opening.isDone = true
        }
        .task { applyDemo() }
        .task {
            guard !historyRead else { return }
            preparingHistory = WorkoutDigest.needsWarming(finishedWorkouts)
            await WorkoutDigest.warm(context.container)
            if preparingHistory { await prepareHistory() }
            await HoyEntryRamp.finish()
            withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
                preparingHistory = false
                historyRead = true
            }
            Self.historyShown += 1
        }
    }

    // MARK: El Inicio

    /// Las tarjetas de arriba, y cuál está enfrente.
    private func cards(_ data: HoyData, selected: Int) -> (deck: HoyDeckWeek, slots: [HoySlot], at: Int) {
        let deck = HoyDeckWeek(now: data.isCurrentWeek ? data : weekData(0), next: weekOffset == 1 ? data : weekData(1))
        let chosen = data.days.indices.contains(selected) ? HoySlot(day: data.days[selected], week: weekOffset, index: selected) : deck.todaySlot
        let slots = deck.slots(with: chosen)
        return (deck, slots, slots.firstIndex { $0.id == chosen.id } ?? 0)
    }

    /// El Inicio en su orden nuevo: la semana en una línea, el día, un solo aviso y, con calma, cómo vas y tus rutinas. Con
    /// el iPhone Duo abierto y acostado, el día a la izquierda y lo demás a la derecha.
    @ViewBuilder
    private func home(_ data: HoyData, key: HoyKey, selected: Int, reading: Bool, week trainingWeek: TrainingWeekData) -> some View {
        let wide = sizeClass == .regular && isLandscape
        let quick = Self.showsQuickStart(firstDay: isFirstDay, inSession: app.session != nil)
        // Al pie, junto a una columna u otra, los huecos se miden en la suya.
        let lower = wide ? 1 : 0
        let (deck, slots, at) = cards(data, selected: selected)
        let chosen = slots.indices.contains(at) ? slots[at] : deck.todaySlot
        // Detrás del recorrido todavía no hay programa, pero lo habrá: se arma con sus tarjetas, no con la invitación.
        let invites = isFirstDay && routines.isEmpty && !app.isBuiltAhead
        let part = app.homeParts
        let isShort = mode.screen == .short && !wide
        // Lo que hay debajo depende de hoy, no de la tarjeta que se ve: al deslizar, nada de abajo se mueve.
        let resting = deck.today.kind == .rest && !isFirstDay
        // Lo de abajo de la tarjeta se va y regresa siempre igual. Sin depender de la semana: la vista se queda con la que tenía al
        // aparecer, y la primera vez se iba distinto que las demás.
        let yields = HoyDayTurn.piece(reduceMotion: reduceMotion)
        let notice = reading || deck.today.isDoneToday ? nil : noticeDetail(deck.now, key: key)
        VStack(alignment: .leading, spacing: 0) {
            if part >= .entry {
            entry(data, selected: selected, deck: deck, slots: slots, at: at, wide: wide, invites: invites)
                .modifier(place { landing, rect in
                    let name = HoyEntryPlace(top: entryTop, isShort: mode.screen == .short).name(HoyBrand.current.height)
                    landing.places.brand = CGPoint(x: rect.minX, y: rect.minY + name)
                })
                .hoyPiece("entrada").hoyPiece("entrada", column: 1)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { reelWidth = $0 }
                // Arriba de todo lo que pasa por debajo al bajar.
                .zIndex(1)
            }
            if weekShown, reelWidth > 0 {
                week(data, selected: selected)
                    .transition(CenitMotion.transition(.opacity.combined(with: .scale(scale: Self.dropScale, anchor: .top)), reduceMotion: reduceMotion))
                    .hoyPiece("semana abierta")
                    .padding(.vertical, CenitSpacing.group)
            }
            let columns = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.stack))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: CenitSpacing.group))
            columns {
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    VStack(alignment: .leading, spacing: 0) {
                    if part < .day { EmptyView() } else if invites { FirstWorkoutInvite() } else {
                        HoyTop(week: deck, slots: slots, settled: at, motion: deckMotion, goal: goals.first?.setsPerMuscle ?? 10,
                               reachable: deck.today.kind == .today && !reading ? reachableMemo.record(data: deck.now, day: deck.today, now: app.now, workouts: workouts) : nil,
                               records: deck.today.isDoneToday && !reading ? doneRecords(deck.today) : [], notice: $notice,
                               onShow: show, onLand: onLand, onMove: { liftFromMenu($0.index, data: deck.now) }, onAdapt: { adjusting = $0 },
                               onSkip: { skip($0.day, in: deck.now) })
                            .environment(\.hoyCardHeight, isShort ? HoyCardFrame<EmptyView>.short(notice: notice != nil || (reading && showsWaiting(deck.today)), quick: resting && quick) : HoyCardFrame<EmptyView>.height)
                            .modifier(place { landing, rect in
                                landing.places.deck = rect
                                landing.places.count = slots.count
                                // La tarjeta de tu primer día se vuelve la de su rutina: la de hoy o, si hoy no toca, la que se asoma.
                                let next = slots.indices.contains(at + 1) ? slots[at + 1] : nil
                                landing.places.ahead = deck.today.routineKey != landing.model.firstRoutineKey && next?.day.routineKey == landing.model.firstRoutineKey ? 1 : 0
                            })
                            #if DEBUG
                            .onAppear {
                                guard let inspectDeck, slots.count > 1 else { return }
                                inspectDeck(deckMotion, at > 0 ? at - 1 : 1) { land(slots[$0]) }
                            }
                            #endif
                            .hoyPiece("el día").hoyStill("el día")
                            .modifier(HoyArrives(opening: opening, from: 0.22, to: 0.6, rise: Self.cardRise))
                    }
                    logButton(chosen.day)
                    }
                }
                .frame(maxWidth: .infinity)
                // Junto a una columna más alta, la tarjeta no se estira: Empezar queda a la vista.
                .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 0) {
                    if part >= .row {
                    HoyRow(notice: moving == nil ? notice : nil, isWaiting: reading && showsWaiting(deck.today), routines: routines.count,
                           program: HoyProgress.programTile(activePrograms.first, workouts: workouts, now: app.now), motion: mode, hasModes: !reading, onMode: change)
                        .modifier(place { landing, rect in landing.places.row = rect })
                        .modifier(HoyLands(beat: landingShare.row))
                        .hoyPiece("fila", column: lower)
                        .padding(.bottom, HoyRhythm.neighbor)
                        .zIndex(1)
                    }
                    if part >= .zones {
                    if resting, quick { shortcuts(isAbove: true).hoyPiece("atajos", column: lower).transition(yields) }
                    Group {
                        if reading { HoyZoneReading(extended: mode.isExtended) } else {
                            HoyHowYouDo(now: app.now, routines: routines, workouts: workouts, goal: goals.first?.workouts, week: trainingWeek,
                                        program: activePrograms.first, days: deck.now.days,
                                        nextRecord: deck.now.days.first { $0.kind == .today }.flatMap { today in
                                            reachableMemo.record(data: deck.now, day: today, now: app.now, workouts: workouts)
                                        },
                                        todayKey: deck.today.kind == .today ? deck.today.routineKey : nil,
                                        next: HoyData.nextUp(now: app.now, week: deck.now) { deck.next },
                                        motion: mode, onMode: change, strandsMemo: strandsMemo, memo: howYouDoMemo, onRoute: { path.append($0) }, column: lower)
                        }
                    }
                    .modifier(HoyLands(beat: RecorridoLanding.Beat.below))
                    .hoyPiece("zona", column: lower)
                    .id("como-vas")
                    if resting, quick { shortcuts(isAbove: false).transition(yields).id("rapido") }
                    if routines.isEmpty, !app.isBuiltAhead {
                        // Sin rutinas, las formas de tener la tuya. Crear ya está en la portada.
                        FirstDayWays(title: Text("Tus rutinas"), onProgram: { path.append(.explore) }, onImport: { importing = true }, onCreate: nil)
                            .padding(.top, HoyRhythm.section)
                    }
                    }
                }
                .frame(maxWidth: .infinity)
                .modifier(HoyArrives(opening: opening, from: 0.5, to: 0.85, rise: Self.cardRise / 2))
                .id("fondo")
            }
        }
        .environment(\.hoyLanding, landingShare)
        .hoyGaps()
        .padding(margins)
        .padding(.bottom, isShort ? Self.shortEdge : CenitSpacing.screenBottom)
        .frame(maxWidth: sizeClass == .regular ? (wide ? .infinity : CenitWidth.today) : .infinity)
        .frame(maxWidth: .infinity)
        .onChange(of: notice.map { "\($0.title)|\($0.detail)" }, initial: true) { stage?.notice = notice }
    }

    /// Un día que ya pasó, con la semana abierta: se te olvidó registrarlo.
    @ViewBuilder
    private func logButton(_ day: HoyData.Day) -> some View {
        // Su lugar se abre y se cierra recortado: lo de abajo sube mientras se va y nunca se leen los dos encimados.
        VStack(spacing: 0) {
            if weekShown, moving == nil, day.date < WeekPlan.calendar.startOfDay(for: app.now) {
                CapsuleButton(.secondary, fullWidth: true) {
                    logDay = day.date
                    logging = true
                } label: {
                    Text("Registrar el \(day.date.formatted(.dateTime.day().month(.abbreviated)))")
                }
                .padding(.top, CenitSpacing.group)
                .transition(HoyDayTurn.piece(reduceMotion: reduceMotion))
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .cenitClipped()
    }

    /// Los récords de la sesión de hoy, del mismo cálculo que Cómo vas.
    private func doneRecords(_ day: HoyData.Day) -> [HoyDoneRecord] {
        guard let id = day.workoutID else { return [] }
        let progress = howYouDoMemo.progress(now: app.now, routines: routines, workouts: workouts, goal: goals.first?.workouts,
                                             pauses: goals.first?.pauses ?? []).progreso
        return progress.todayRecords.filter { $0.workoutID == id }.map {
            HoyDoneRecord(id: $0.exerciseID, name: progress.name(of: $0.exerciseID), value: progress.value($0),
                          before: progress.mark($0.previous, of: $0.exerciseID))
        }
    }

    private func notices(_ data: HoyData, key: HoyKey) -> HoyNotices {
        var result = HoyNotices()
        if let missed = data.returnDay, let routine = data.routine(missed.routineKey), missed.returnSuggestionID != dismissedReturnDay {
            result.missed = (missed, routine)
        }
        result.nudge = nudge(key, data: data)
        result.program = HoyProgress.programTile(activePrograms.first, workouts: workouts, now: app.now)
        return result
    }

    /// Mientras se lee un historial largo se guarda el lugar del aviso, si la vez pasada había uno.
    private func showsWaiting(_ today: HoyData.Day) -> Bool { app.session == nil && !today.isDoneToday && HoySpace.nudge.remembered > 0 }

    /// Lo que avisa la fila y lo que hace su hoja. Nada con un entrenamiento abierto.
    private func noticeDetail(_ data: HoyData, key: HoyKey) -> HoyNoticeDetail? {
        guard app.session == nil else { return nil }
        let stamp = NudgeKey(hoy: HoyKey(copying: key, weekOffset: 0), dismissed: dismissedNudges, light: lightWeeks, missed: dismissedReturnDay)
        let notices = noticeMemo.value(for: stamp) { self.notices(data, key: key) }
        guard let short = notices.short else { return nil }
        func detail(_ kind: HoyNoticeDetail.Kind) -> HoyNoticeDetail { HoyNoticeDetail(kind: kind, icon: short.icon, title: short.title, detail: short.detail, brief: short.brief, color: short.color) }
        if let missed = notices.missed {
            var notice = detail(.missed(missed.day, missed.routine))
            notice.accept = { [routine = missed.routine] in if !routine.isDeleted { app.start(routine, context: context) } }
            notice.dismiss = { skip(missed.day, in: data) }
            return notice
        }
        func begin(_ key: String) { withAnimation(drop) { lightChanged(LightWeek.begin(key, now: app.now)) } }
        func cancel(_ active: HoyNudge.LightActive) { withAnimation(drop) { lightChanged(LightWeek.cancel(active.key, now: app.now, trained: active.trained)) } }
        switch notices.nudge {
        case .light(let suggestion):
            var notice = detail(.light(planMemo.value(for: stamp) { suggestion.plan(now: app.now, weeks: (0...2).map(weekData)) }, name: suggestion.name, since: String(localized: "Llevas \(suggestion.sessions) sesiones con el mismo peso.", comment: "Semana ligera: por qué se ofrece")))
            notice.accept = { begin(suggestion.key) }
            notice.dismiss = { dismissNudge(suggestion.id) }
            return notice
        case .lightActive(let active):
            let plan = planMemo.value(for: stamp) { active.plan(now: app.now, weeks: (-1...2).map(weekData), routines: routines) }
            var notice = detail(.running(plan, name: active.name))
            notice.dismiss = { cancel(active) }
            return notice
        case .week(let review):
            var notice = detail(.week(review))
            notice.now = app.now
            notice.onLight = begin
            notice.onCancelLight = cancel
            notice.dismiss = { dismissNudge(review.id) }
            return notice
        case nil: return nil
        }
    }

    /// Los inicios rápidos de un descanso, arriba o abajo de la zona.
    private func shortcuts(isAbove: Bool) -> some View {
        // Mientras se lee el historial solo hay un lugar: el de arriba.
        HoyQuickSlot(p: isReadingHistory ? 1 : mode.p, isAbove: isAbove) {
            HoyQuickStart(routines: routines, workouts: workouts, isShort: mode.screen == .short)
        }
    }

    /// Extender o contraer. Al contraer, la página regresa arriba: ahí ya cabe todo.
    private func change(extended: Bool) {
        withAnimation(CenitMotion.animation(HoyStage.curve(), reduceMotion: reduceMotion)) {
            mode.settle(extended: extended)
            if !extended { page.scrollTo(edge: .top) }
        }
    }

    /// Lo que hacen las hojas y no es abrir otra. Lo de Cómo vas lo pone `HoyHowYouDo`.
    private func prepareStage() {
        guard let stage else { return }
        stage.actions.start = { app.start($0, context: context) }
        stage.actions.resume = { app.presentSession() }
        stage.actions.push = { path.append($0) }
        stage.actions.create = { creating = true }
        stage.actions.bringPlan = { importing = true }
        stage.actions.log = { logDay = nil; logging = true }
        stage.actions.show = { date in
            guard let index = weekData(0).days.firstIndex(where: { WeekPlan.calendar.isDate($0.date, inSameDayAs: date) }) else { return }
            withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) {
                page.scrollTo(edge: .top)
                weekOffset = 0
                selectedDay = index == weekData(0).todayIndex ? nil : index
                moving = nil
            }
        }
    }

    /// Dejar pasar una que quedó pendiente: deja de ofrecerse y se dice.
    private func skip(_ day: HoyData.Day, in data: HoyData) {
        withAnimation(drop) {
            if day.date == data.returnDay?.date { dismissedReturnDay = day.returnSuggestionID }
            backToToday()
            notice = HoyNotice(text: String(localized: "Dejaste pasar \(data.routine(day.routineKey)?.localizedName ?? "")", comment: "Inicio: aviso corto, Dejaste pasar Full body"))
        }
    }

    private func dismissNudge(_ id: String) {
        withAnimation(drop) {
            let kept = dismissedNudges.split(separator: "\n").suffix(20) + [Substring(id)]
            dismissedNudges = kept.joined(separator: "\n")
        }
    }

    /// Lo que mueve la semana, el consejo y Cómo vas.
    private func hoyKey(reading: Bool) -> HoyKey {
        HoyKey(now: app.now, weekOffset: weekOffset, routines: routines.count, workouts: workouts.count,
               swaps: swaps.map(\.value), program: activePrograms.first?.persistentModelID,
               startedAt: onboarding.first?.completedAt, goals: goals.first.map(TrainingWeekData.GoalValues.init) ?? .init(),
               reading: reading)
    }

    /// Con años de historial, lo que cuesta se calcula por tramos y con la pantalla libre entre uno y otro; al mostrar Cómo
    /// vas ya está hecho. Todo junto detenía la pantalla más de un segundo.
    private func prepareHistory() async {
        // Ningún tramo corre a media apertura: el que sigue espera a que termine.
        func breathe() async {
            try? await Task.sleep(for: .milliseconds(20))
            await HoyEntryRamp.finish()
        }
        await breathe()
        let data = weekData(0)
        await breathe()
        if let today = data.days.first(where: { $0.kind == .today }) {
            _ = reachableMemo.record(data: data, day: today, now: app.now, workouts: workouts)
            await breathe()
        }
        if app.session == nil {
            if nudge(hoyKey(reading: false), data: data) == nil { HoySpace.nudge.remember(0) }
            await breathe()
        }
        let progress = howYouDoMemo.progress(now: app.now, routines: routines, workouts: workouts, goal: goals.first?.workouts,
                                             pauses: goals.first?.pauses ?? [])
        await breathe()
        _ = strandsMemo.strands(data: progress.progreso, workouts: workouts, now: app.now)
        await breathe()
    }

    /// El consejo del día, calculado una vez mientras no cambie nada de lo que lo mueve.
    private func nudge(_ key: HoyKey, data: HoyData) -> HoyNudge? {
        let today = data.days[data.todayIndex], plannedToday = today.kind == .today
        let reachable = plannedToday ? reachableMemo.record(data: data, day: today, now: app.now, workouts: workouts)?.exerciseID : nil
        return nudgeMemo.value(for: NudgeKey(hoy: HoyKey(copying: key, weekOffset: 0), dismissed: dismissedNudges, light: lightWeeks)) {
            HoyNudge.current(now: app.now, routines: routines, workouts: workouts, goals: key.goals, hasProgram: !activePrograms.isEmpty,
                             plannedToday: plannedToday, reachable: reachable, dismissed: Set(dismissedNudges.split(separator: "\n").map(String.init)))
        }
    }

    private struct NudgeKey: Equatable {
        var hoy: HoyKey
        var dismissed: String
        var light: Data
        var missed = ""
    }

    /// La semana ligera cambia los pesos de hoy: también los del reloj.
    private func lightChanged(_: Void) {
        reachableMemo = ReachableMemo()
        WatchLink.shared.sendPlan()
    }

    /// El nombre tejido, tu foto, la fecha con sus círculos y el hilo que los ensarta hasta la tarjeta. Con la semana
    /// abierta, «Hoy» sale donde estaban los círculos.
    private func entry(_ data: HoyData, selected: Int, deck: HoyDeckWeek, slots: [HoySlot], at: Int, wide: Bool, invites: Bool) -> some View {
        let away = !data.isCurrentWeek || selected != data.todayIndex
            || weekShown && !reelFrame.shows(day: data.todayIndex, ofWeek: 0, firstWeek: Self.firstWeek(data))
        let broke = !invites && deck.today.isDoneToday && !isReadingHistory && !doneRecords(deck.today).isEmpty
        return HoyEntry(asks: moving == nil ? nil : String(localized: "Toca el día al que la mueves"),
                        isOpen: weekShown, isScrolled: scrolledUnder, slots: slots, settled: at,
                        motion: deckMotion, ink: invites ? nil : { HoyTop.ink($0, week: deck, session: app.session, broke: broke) },
                        mark: { HoyTop.mark($0, week: deck, session: app.session) }, opening: opening, wide: wide,
                        // La misma altura que el título de Biblioteca.
                        top: entryTop, isShort: mode.screen == .short,
                        back: away && moving == nil ? weekLabel : nil, onWeek: { fromTop(toggleWeek, onlyClimbs: weekShown) }, onSelect: show, onToday: { fromTop(backToToday) })
    }

    private var entryTop: CGFloat { mode.screen == .short ? Self.shortEdge : CenitScreenHeader<EmptyView>.rootTop(sizeClass) }

    /// El aire de arriba y de abajo en el Duo cerrado.
    static let shortEdge: CGFloat = 20
    /// Lo que sube la tarjeta al abrir la app.
    static let cardRise: CGFloat = 26

    /// La fecha y «Hoy» se quedan a la mano al bajar la página: al tocarlas se sube, para ver lo que cambian. Con la semana ya
    /// abierta (`onlyClimbs`), la fecha solo sube.
    private func fromTop(_ change: () -> Void, onlyClimbs: Bool = false) {
        guard scrolledUnder else { return change() }
        withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) { page.scrollTo(edge: .top) }
        if !onlyClimbs { change() }
    }

    private func toggleWeek() {
        reelFrame = ReelFrame()
        withAnimation(drop) {
            weekShown.toggle()
            if !weekShown {
                weekOffset = 0
                selectedDay = nil
                moving = nil
            }
        }
    }

    /// La fecha bajo el logo: "Jue 22 de oct" (también en el primer día), con mayúscula solo al inicio.
    static func horizonDate(_ date: Date) -> String {
        let text = date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
            .replacingOccurrences(of: ",", with: "")
        return text.prefix(1).uppercased(with: .autoupdatingCurrent) + text.dropFirst()
    }

    /// La luz de la rutina de hoy en el fondo oscuro (como la del sol: plana, sin halo ni brillo).
    static let routineLight: Double = 0.3
    static let routineLightRadius: CGFloat = 420

    /// Con una sesión abierta no hay Empezar ya (ya entrenas, y sus teclas quedaban bajo la barra de la sesión). El primer
    /// día tampoco. Lo vigila `HoyQuickStartSessionTests`.
    static func showsQuickStart(firstDay: Bool, inSession: Bool) -> Bool { !firstDay && !inSession }

    // MARK: Semana

    /// Dónde estás, para VoiceOver en "Volver a hoy".
    private var weekLabel: String {
        switch weekOffset {
        case 0: return String(localized: "Esta semana")
        case -1: return String(localized: "Semana pasada")
        case 1: return String(localized: "La semana que viene")
        case ..<0: return String(localized: "Hace \(-weekOffset) semanas")
        default: return String(localized: "En \(weekOffset) semanas")
        }
    }

    /// La semana más vieja del carrete: la de tu primer entrenamiento.
    static func firstWeek(_ data: HoyData) -> Int { -(data.weekNumber - 1) }

    /// La semana como carrete continuo (pedido): todas las semanas, una tras otra, se deslizan libres con el dedo y se
    /// detienen alineadas a un día (`DaySnap`), sin saltar de semana en semana. Tocar un día de cualquier semana lo elige;
    /// "Volver a hoy" regresa el carrete. Mover un día solo se puede en esta semana.
    private func week(_ data: HoyData, selected: Int) -> some View {
        let names = Dictionary(routines.map { ($0.key, $0.localizedName) }, uniquingKeysWith: { a, _ in a })
        // Deslizar no cambia el día elegido. Al doblar, recupera el primer día visible.
        let first = Self.firstWeek(data)
        let day = reelFrame.leadingDay(selected: weekOffset, first: first, last: Self.futureWeeks)
        return ScrollView(.horizontal) { // diseño: libre — el carrete de semanas va de pantalla en pantalla, no se desvanece
            LazyHStack(spacing: CenitWeekStrip.gap) {
                ForEach(Self.firstWeek(data)...Self.futureWeeks, id: \.self) { offset in
                    let week = offset == data.weekOffset ? data : weekData(offset)
                    CenitWeekStrip(days: Self.weekDays(week, names: names), selected: offset == weekOffset ? selected : nil,
                                   moving: offset == 0 ? moving : nil,
                                   canMove: { week.canMove(from: $0, to: $1) },
                                   onSelect: { select($0, week: offset, data: week) }, onLift: { lift($0, data: week) })
                        .frame(width: reelWidth)
                        .modifier(TellsReelPlaced(day: day - (offset - first) * Int(ReelFrame.daysPerWeek)))
                        .id(offset)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        // Recortado a sus siete días. El recorte del sistema no basta: con una columna del sistema al lado (Duo cerrado) llega
        // hasta la orilla de la pantalla, y ahí se asomaban los días de la semana que sigue.
        .cenitClipped()
        // Recortar solo quita el dibujo: sin esto, esos días se podían tocar y leer debajo de la hora.
        .cenitWeekReel(width: reelWidth)
        .scrollTargetBehavior(DaySnap())
        .scrollPosition($reel)
        .modifier(StillUntilPlaced { reelFrame = $0 })
        .scrollDisabled(moving != nil)
        .onAppear { placeReel(day: day) }
        // iPhone Duo: al abrir o cerrar cambia el ancho de cada semana; se arma de nuevo, ya en su lugar.
        .id(reelWidth)
        // Siete columnas: los números crecen hasta XXXL y no más (como el calendario del sistema).
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// El carrete ya está en su semana cuando se ve. Con la animación de abrir, llegaba corriendo desde las semanas de antes
    /// y sus días pasaban encima de los de esta.
    private func placeReel(day: Int) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { reel.scrollTo(x: CGFloat(day) * ReelFrame(width: reelWidth).pitch) }
    }

    /// Por distancia y no por semana: con el Duo cerrado el carrete se mete debajo de la columna del sistema, unas semanas
    /// medían más que otras mientras se acomodaba y la de hoy quedaba corrida, con el lunes cortado.
    private func roll(to week: Int) {
        reel.scrollTo(x: CGFloat(week - Self.firstWeek(weekData(0))) * (reelWidth + CenitWeekStrip.gap)) // diseño: libre — una semana y su espacio
    }

    /// Los días de otra semana del carrete.
    private func weekData(_ offset: Int) -> HoyData {
        otherWeeks.value(offset, for: HoyKey(copying: hoyKey(reading: false), weekOffset: 0)) {
            HoyData(now: app.now, routines: routines, workouts: workouts, program: activePrograms.first, weekOffset: offset,
                    swaps: swaps.map(\.value), startedAt: onboarding.first?.completedAt)
        }
    }

    /// La semana se desdobla con un resorte suave, sin rebote que se note; empieza un poco más chica, pegada a la fecha.
    private var drop: Animation? { CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion) }
    static let dropScale: CGFloat = 0.92

    /// Los días de la semana para `CenitWeekStrip`.
    static func weekDays(_ data: HoyData, names: [String: String]) -> [CenitWeekDay] {
        data.days.enumerated().map { index, day in
            let today = data.isCurrentWeek && index == data.todayIndex
            let state: CenitWeekDay.State = switch day.kind {
            case .done: .done
            case .today: .today
            case .planned: .planned
            case .missed: .missed
            case .rest: .rest
            }
            let first = WeekPlan.calendar.component(.day, from: day.date) == 1
            let initial = first ? day.date.formatted(.dateTime.month(.abbreviated)).replacingOccurrences(of: ".", with: "")
                : HoyData.dayInitial(day.date)
            return CenitWeekDay(id: index, initial: initial, number: day.date.formatted(.dateTime.day()),
                                weekday: WeekPlan.mondayBasedWeekday(day.date), state: state, type: day.type, isToday: today,
                                canLift: data.isCurrentWeek && [.today, .planned].contains(day.kind),
                                accessibilityLabel: accessibility(day, today: today, names: names))
        }
    }

    private static func accessibility(_ day: HoyData.Day, today: Bool, names: [String: String]) -> String {
        let name = today ? String(localized: "Hoy") : HoyData.dayName(day.date)
        let routine = day.routineKey.flatMap { names[$0] }
        switch day.kind {
        case .done: return String(localized: "\(name): \(routine ?? ""), hecho")
        case .today, .planned: return String(localized: "\(name): \(routine ?? "")")
        case .missed: return String(localized: "\(name): \(routine ?? ""), sin hacer", comment: "Semana: tocaba ese día y no se hizo")
        case .rest: return String(localized: "\(name): descanso")
        }
    }

    /// Elegir un día: la franja se desliza y la tarjeta cambia con fundido, con el mismo resorte suave.
    private var glide: Animation? { CenitMotion.animation(CenitWeekStrip.glide, reduceMotion: reduceMotion) }

    /// Traer una tarjeta al frente: con la semana abierta, también queda elegido su día.
    private func show(_ slot: HoySlot) {
        deckMotion.cancel()
        withAnimation(glide) {
            weekOffset = slot.week
            selectedDay = slot.week == 0 && WeekPlan.calendar.isDate(slot.day.date, inSameDayAs: app.now) ? nil : slot.index
            moving = nil
            if weekShown { roll(to: slot.week) }
        }
    }

    /// Con la semana abierta, el día se marca desde que sueltas.
    private var onLand: ((HoySlot) -> Void)? {
        if weekShown { return nil }
        return { land($0) }
    }

    /// La tarjeta ya llegó con el dedo: solo se elige, sin moverla otra vez.
    private func land(_ slot: HoySlot) {
        weekOffset = slot.week
        selectedDay = slot.week == 0 && WeekPlan.calendar.isDate(slot.day.date, inSameDayAs: app.now) ? nil : slot.index
        moving = nil
    }

    private func select(_ index: Int, week offset: Int, data: HoyData) {
        deckMotion.cancel()
        // Un día de otra semana: esa semana pasa a ser la del día elegido (mover un día se suelta).
        if offset != weekOffset {
            withAnimation(glide) {
                weekOffset = offset
                selectedDay = index
                moving = nil
            }
            return
        }
        if let from = moving {
            if data.canMove(from: from, to: index) {
                DaySwap.record(weekStart: data.weekStart, from: WeekPlan.mondayBasedWeekday(data.days[from].date),
                               to: WeekPlan.mondayBasedWeekday(data.days[index].date), in: context)
                withAnimation(glide) {
                    selectedDay = index
                    moving = nil
                }
            } else {
                withAnimation(glide) { moving = nil }
            }
            return
        }
        guard index != (selectedDay ?? (data.isCurrentWeek ? data.todayIndex : 0)) else { return }
        withAnimation(glide) {
            selectedDay = index
        }
    }

    private func lift(_ index: Int, data: HoyData) {
        guard data.isCurrentWeek, data.days.indices.contains(index), [.today, .planned].contains(data.days[index].kind) else { return }
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
            moving = index
        }
    }

    /// "Mover a otro día" desde el menú de la tarjeta: se abre la semana con el día levantado, como al mantenerlo.
    private func liftFromMenu(_ index: Int, data: HoyData) {
        withAnimation(drop) {
            weekShown = true
            weekOffset = 0
            selectedDay = index
        }
        lift(index, data: data)
    }

    private func backToToday() {
        deckMotion.cancel()
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) {
            weekOffset = 0
            selectedDay = nil
            moving = nil
            roll(to: 0)
        }
    }

    /// `-cenitHoy <estado>` (capturas): la lista abierta, un día pasado, el descanso, mover un día o el selector.
    private func applyDemo() {
        #if DEBUG
        // `-cenitLento 8` (pruebas): también las hojas, que las mueve el sistema.
        let slow = LaunchFlags.double("cenitLento")
        if slow > 1 {
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).forEach { $0.layer.speed = Float(1 / slow) }
        }
        #endif
        guard let state = LaunchFlags.string("cenitHoy") else { return }
        if !["hecho", "hecho-sin-record", "racha-rota", "nuevo", "sin-dias", "nombre-largo", "descansa-hoy"].contains(state) { weekShown = true }
        switch state {
        case "pasado": selectedDay = 0
        case "descanso": selectedDay = 4
        case "mover": moving = 3
        // `-cenitA 5`: la suelta en ese día (0 es lunes).
        case "movida":
            moving = 3
            Task {
                try? await Task.sleep(for: .seconds(1))
                select(Int(LaunchFlags.double("cenitA")), week: 0, data: weekData(0))
            }
        case "semana-pasada": weekOffset = -1; selectedDay = 0; roll(to: -1)
        case "recorrido": Task { await tour() }
        default: break
        }
    }

    /// `-cenitHoy recorrido` (video de "nada brinca"): toca tres días seguidos, desliza el carrete a la semana pasada y elige
    /// un día, vuelve, abre y cierra la lista, con los mismos caminos que los toques.
    private func tour() async {
        func data() -> HoyData {
            HoyData(now: app.now, routines: routines, workouts: workouts, program: activePrograms.first,
                    weekOffset: weekOffset, swaps: swaps.map(\.value), startedAt: onboarding.first?.completedAt)
        }
        let pause = Duration.milliseconds(1400)
        try? await Task.sleep(for: .seconds(3))
        for day in [1, 2, 5] {
            select(day, week: weekOffset, data: data())
            try? await Task.sleep(for: pause)
        }
        withAnimation(glide) { roll(to: -1) }
        try? await Task.sleep(for: pause)
        select(3, week: -1, data: data())
        try? await Task.sleep(for: pause)
        backToToday()
    }
}

// MARK: - Carrete de semanas

private extension EnvironmentValues {
    /// Si el carrete ya está en su semana.
    @Entry var reelPlaced: Binding<Bool> = .constant(true)
}

/// El carrete de semanas no se anima mientras se acomoda. Recuerda su lugar de la vez pasada, y al abrirlo otra vez el sistema lo
/// llevaba hasta ahí dentro de la animación de abrir. Cada vez que aparece empieza quieto, y sigue así hasta que su semana
/// avisa que ya está en su lugar (`TellsReelPlaced`), tarde lo que tarde el iPhone.
private struct StillUntilPlaced: ViewModifier {
    /// Dónde va el carrete, ya en su lugar: antes parecía que hoy no se veía y el botón «Hoy» parpadeaba.
    let onMove: (ReelFrame) -> Void
    @State private var placed = false
    @State private var frame = ReelFrame()

    func body(content: Content) -> some View {
        content
            .environment(\.reelPlaced, $placed)
            .transaction { if !placed { $0.animation = nil } }
            .onScrollGeometryChange(for: ReelFrame.self) { ReelFrame(x: $0.contentOffset.x, width: $0.containerSize.width) } action: {
                frame = $1
                if placed { onMove($1) }
            }
            .onChange(of: placed) { onMove(frame) }
    }
}

/// La semana que contiene el primer día visible avisa cuando queda alineado.
private struct TellsReelPlaced: ViewModifier {
    let day: Int
    @Environment(\.reelPlaced) private var placed

    func body(content: Content) -> some View {
        content.onGeometryChange(for: Bool.self) { proxy in
            guard day >= 0, day < Int(ReelFrame.daysPerWeek) else { return false }
            let pitch = ReelFrame(width: proxy.size.width).pitch
            return abs(proxy.frame(in: .scrollView(axis: .horizontal)).minX + CGFloat(day) * pitch) < pitch / 2
        } action: { if $0, !placed.wrappedValue { placed.wrappedValue = true } }
    }
}

/// Dónde está el carrete de semanas (lo desplazado y lo ancho), para saber si un día se ve.
struct ReelFrame: Equatable {
    var x: CGFloat = 0
    var width: CGFloat = 0

    /// Siete días por semana; entre semana y semana, el mismo espacio que entre días.
    static let daysPerWeek: CGFloat = 7

    /// Lo que mide un día con su espacio: una semana más su espacio, entre siete.
    var pitch: CGFloat { (width + CenitWeekStrip.gap) / Self.daysPerWeek }

    func leadingDay(selected: Int, first: Int, last: Int) -> Int {
        let days = Int(Self.daysPerWeek)
        let index = width > 0 ? Int((x / pitch).rounded()) : (selected - first) * days
        return max(0, min(index, (last - first) * days))
    }

    /// Si el día `day` (0 = lunes) de la semana `week` se ve completo. Sin medir todavía, sí.
    func shows(day: Int, ofWeek week: Int, firstWeek: Int) -> Bool {
        guard width > 0 else { return true }
        let left = CGFloat(week - firstWeek) * (width + CenitWeekStrip.gap) + CGFloat(day) * pitch
        return left >= x - 1 && left + pitch - CenitWeekStrip.gap <= x + width + 1
    }
}

/// El carrete se detiene alineado a un día (no a una semana): se desliza libre y siempre quedan siete días enteros.
struct DaySnap: ScrollTargetBehavior {
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let pitch = (context.containerSize.width + CenitWeekStrip.gap) / ReelFrame.daysPerWeek
        guard pitch > 0 else { return }
        let maxX = max(0, context.contentSize.width - context.containerSize.width)
        target.rect.origin.x = min(maxX, max(0, (target.rect.origin.x / pitch).rounded() * pitch))
    }
}

// MARK: - Empezar ya

/// Las tres versiones de los inicios rápidos bajo Empezar. A, el arte de la rutina en chico; B, los glifos de Cénit en su
/// tecla; C, fichas con lo útil. `chosen` es la que se ve; en Debug, `-cenitRapido A|B|C` cambia de versión para compararlas
/// (inicio rápido).
enum QuickStartStyle: String, CaseIterable {
    case a = "A", b = "B", c = "C"

    /// A y C se quedan detrás de `-cenitRapido`.
    static let chosen: QuickStartStyle = .b

    static var current: QuickStartStyle {
        #if DEBUG
        if let raw = LaunchFlags.string("cenitRapido"), let style = QuickStartStyle(rawValue: raw.uppercased()) {
            return style
        }
        #endif
        return chosen
    }
}

/// Empezar ya: Rápido, Full body y Libre (el reloj salió de la fila: es un estado, no una forma de empezar; vive junto al
/// avatar, `HoyWatchButton`). Tocar uno hace lo mismo en las tres versiones (`HoyActions.quickStart`).
struct HoyQuickStart: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    let routines: [Routine]
    var workouts: [Workout] = []
    /// Rápido y Full body ya salen en Tus rutinas; aquí queda solo lo que no está ahí.
    var onlyMissing = false
    /// El Duo cerrado: tres botones bajos.
    var isShort = false
    var style: QuickStartStyle = .current
    /// Lo que va antes de empezar: cerrar la hoja en la que está.
    var first: ((@escaping () -> Void) -> Void)?
    @Query private var programDays: [EnrolledProgramDay]

    struct Item: Identifiable {
        let id: HoyActions.QuickStart
        let name: String
        let minutes: Int?
        let exercises: Int?
        let last: Date?
        let glyph: QuickStartGlyph.Kind
        let type: TrainingType?
        /// La portada de su rutina (la de Tus rutinas): la elegida o la de su tipo.
        let cover: String?

        var detail: String {
            guard let minutes else { return String(localized: "sin plan") }
            return String(localized: "\(minutes) min")
        }
    }

    private var items: [Item] {
        let programKeys = HoyActions.programRoutineKeys(programDays)
        // Sin rutina, la plantilla que se guarda al tocarlo: sus minutos, sus ejercicios y la portada de su tipo.
        func timed(_ id: HoyActions.QuickStart, _ name: String, _ glyph: QuickStartGlyph.Kind, _ type: TrainingType,
                   minutes: Int, exercises: Int) -> Item {
            let routine = HoyActions.routine(for: id, in: routines, programKeys: programKeys)
            let key = routine?.key
            let last = key.flatMap { key in
                workouts.filter { $0.routineKey == key && $0.endedAt != nil }.map(\.startedAt).max()
            }
            return Item(id: id, name: name, minutes: routine?.estimatedMinutes ?? minutes,
                        exercises: routine.map { $0.sortedItems.count } ?? exercises, last: last, glyph: glyph, type: type,
                        cover: routine?.coverImage ?? RoutineArt.hero(type))
        }
        return [
            timed(.rapido, String(localized: "Rápido"), .rapido, .rapido, minutes: QuickTemplate.minutes,
                  exercises: QuickTemplate.items.count),
            timed(.full, String(localized: "Full body"), .full, .full, minutes: StarterRoutine(goal: nil).minutes,
                  exercises: StarterRoutine(goal: nil).items.count),
            Item(id: .libre, name: String(localized: "Libre"), minutes: nil, exercises: nil, last: nil, glyph: .libre,
                 type: nil, cover: nil),
        ]
    }

    private var missing: [Item] { items.filter { $0.id != .libre && HoyActions.routine(for: $0.id, in: routines, programKeys: HoyActions.programRoutineKeys(programDays)) == nil } }

    var body: some View {
        if onlyMissing {
            VStack(spacing: HoyRhythm.together) {
                ForEach(missing) { item in
                    button(item) {
                        HoyStartRow(glyph: item.glyph, title: item.id == .libre ? String(localized: "Empezar sin rutina") : item.name,
                                    detail: item.id == .libre ? nil : item.detail)
                    }
                }
            }
        } else if isShort { HoyQuickKeys(items: items, onTap: tap) } else { tiles }
    }

    private var tiles: some View {
        Group {
            switch style {
            case .a: columns { item in
                if let cover = item.cover {
                    QuickStartArtTile(title: item.name, detail: item.detail, type: item.type, image: Image(cover))
                } else {
                    QuickStartArtTile(title: item.name, detail: item.detail, type: item.type, glyph: item.glyph)
                }
            }
            case .b: columns { item in
                QuickStartGlyphTile(title: item.name, detail: item.detail, type: item.type, glyph: item.glyph)
            }
            case .c: cards
            }
        }
    }

    /// A y B: tres columnas iguales. Con letra de accesibilidad los nombres se partían a media palabra ("Rápi-do"): van uno
    /// debajo del otro.
    private func columns<Tile: View>(@ViewBuilder _ tile: @escaping (Item) -> Tile) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CenitSpacing.group))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CenitSpacing.group))
        return layout {
            ForEach(items) { item in
                button(item) { tile(item) }
            }
        }
    }

    /// C: las fichas en una tira que se desliza y deja asomar la siguiente (a lo ancho de la pantalla, como Tus rutinas).
    private var cards: some View {
        CenitCarousel(alignment: .top) {
                ForEach(items) { item in
                    button(item) {
                        QuickStartCard(title: item.name, detail: Self.cardDetail(item), note: Self.note(item, now: app.now),
                                       type: item.type, glyph: item.glyph)
                    }
                    .containerRelativeFrame(.horizontal, count: Self.cardColumns, span: typeSize.isAccessibilitySize ? 8 : 4,
                                            spacing: CenitSpacing.item)
                }
        }
    }

    /// Cuántas columnas mide la tira: cada ficha toma cuatro de nueve (cabe "4 ejercicios · 20 min") y la tercera asoma.
    static let cardColumns = 9

    private func button<Label: View>(_ item: Item, @ViewBuilder label: () -> Label) -> some View {
        Button { tap(item.id) } label: { label() }
            .buttonStyle(.cenitPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(accessibility(item)))
            .accessibilityAddTraits(.isButton)
            .frame(maxWidth: .infinity)
    }

    private func accessibility(_ item: Item) -> String {
        guard let minutes = item.minutes else { return String(localized: "Libre, sin plan") }
        return String(localized: "\(item.name), \(minutes) minutos")
    }

    /// "4 ejercicios · 20 min" (como Tus rutinas); Libre, "sin plan".
    static func cardDetail(_ item: Item) -> String {
        guard let minutes = item.minutes, let exercises = item.exercises else { return item.detail }
        return String(localized: "\(exercises) ejercicios · \(minutes) min")
    }

    /// La línea útil de la ficha: cuándo la hiciste por última vez; Libre, cómo funciona.
    static func note(_ item: Item, now: Date) -> String {
        guard item.minutes != nil else { return String(localized: "Eliges cada ejercicio al ir") }
        guard let last = item.last else { return String(localized: "Aún no la haces") }
        let calendar = WeekPlan.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)).day ?? 0
        let when = if days <= 0 {
            String(localized: "hoy", comment: "Récord de hoy")
        } else if days == 1 {
            String(localized: "ayer", comment: "Récord de ayer")
        } else if days < 7 {
            String(localized: "hace \(days) días", comment: "Récord de hace unos días")
        } else {
            last.formatted(.dateTime.day().month(.abbreviated))
        }
        return String(localized: "Última vez: \(when)")
    }

    private func tap(_ item: HoyActions.QuickStart) {
        if let first { first { start(item) } } else { start(item) }
    }

    private func start(_ item: HoyActions.QuickStart) {
        switch HoyActions(app: app, context: context).quickStart(item, routines: routines) {
        case .started, .watchOpened, .watchHelp: break
        case .freeSession: app.startFree(context: context)
        }
    }
}

// MARK: - La imagen de una rutina

/// La imagen de una rutina: del catálogo de assets si existe; si no, un relleno neutro (como el diseño). La figura entra
/// entera: las imágenes son cuadradas y la tarjeta una franja, así que la figura va completa al centro y a los lados la
/// misma imagen, difuminada, llena el resto.
struct RoutineImage: View {
    var name: String?
    var radius: CGFloat = CenitRadius.row

    var body: some View {
        Group {
            if let name {
                // Las tarjetas ya son horizontales (`tarjeta-…`), así que llenan su caja; antes eran cuadradas, al centro
                // con el fondo difuminado a los lados (y franjas grises arriba y abajo).
                Color.clear
                    .overlay { Image(name).resizable().scaledToFill() }
                    .cenitClipped()
            } else {
                Rectangle().fill(CenitColor.fill)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - El fondo

/// El negro con carácter: una luz blanca tenue que baja desde arriba, dos luces casi invisibles (lila a la derecha, por tu
/// fuerza; menta a la izquierda, por tu semana) y un grano finísimo, como de película. Se desplaza con la página. En claro,
/// la página de siempre. Un velo del color del fondo de Entrenar que se desvanece: arriba, para que lo que sube no choque
/// con los botones flotantes; abajo, detrás de un botón fijo, en lugar de una banda gris.
struct EntrenarVeil: View {
    var edge: VerticalEdge = .top
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let base = scheme == .dark ? Color(darkPlate: CenitColor.DarkPlate.island) : CenitColor.page
        LinearGradient(stops: [.init(color: base, location: 0), .init(color: base.opacity(CenitAlpha.scrimSoft), location: 0.5),
                               .init(color: base.opacity(0), location: 1)],
                       startPoint: edge == .top ? .top : .bottom, endPoint: edge == .top ? .bottom : .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Encabezado de sección

/// El encabezado de Cómo vas y Tus rutinas: una raya finísima de orilla a orilla arriba y, debajo, el ícono en un círculo
/// tenue junto al título.
struct EntrenarSectionHeader<Header: View>: View {
    let icon: String
    var column = 0
    @ViewBuilder var header: Header

    var body: some View {
        VStack(alignment: .leading, spacing: HoyRhythm.section) {
            CenitSectionRule().hoyPiece("raya", column: column)
            HStack(spacing: CenitSpacing.item) {
                CenitIconTile(icon, onPage: true)
                header
            }
            .hoyPiece("título", column: column)
        }
    }
}

/// Cuándo se rehacen la semana y Cómo vas: sin recorrer el historial para saberlo. Una entrada por semana mientras nada
/// cambie; al cambiar algo se vacía.
@MainActor
final class WeekMemo {
    private var key: HoyKey?
    private var weeks: [Int: HoyData] = [:]

    func value(_ offset: Int, for key: HoyKey, compute: () -> HoyData) -> HoyData {
        if self.key != key { self.key = key; weeks = [:] }
        if let known = weeks[offset] { return known }
        let fresh = compute()
        weeks[offset] = fresh
        return fresh
    }
}

struct HoyKey: Equatable {
    /// El día, no la hora: nada de lo que se calcula cambia con el minuto (un entrenamiento guardado mueve `saves`).
    var day: Date
    var weekOffset: Int
    var routines: Int
    var workouts: Int
    var swaps: [HoyData.Swap]
    var program: PersistentIdentifier?
    var startedAt: Date?
    var goals: TrainingWeekData.GoalValues
    var saves: Int = ModelSaves.revision
    var locale: String = Locale.current.identifier
    /// Todavía se lee el historial: sin contar récords.
    var reading = false

    init(now: Date, weekOffset: Int, routines: Int, workouts: Int, swaps: [HoyData.Swap], program: PersistentIdentifier?,
         startedAt: Date?, goals: TrainingWeekData.GoalValues, reading: Bool = false) {
        self.reading = reading
        self.day = WeekPlan.calendar.startOfDay(for: now)
        self.weekOffset = weekOffset
        self.routines = routines
        self.workouts = workouts
        self.swaps = swaps
        self.program = program
        self.startedAt = startedAt
        self.goals = goals
    }

    init(copying key: HoyKey, weekOffset: Int) {
        self = key
        self.weekOffset = weekOffset
        // Lo que usa esta clave no depende de si el historial ya se leyó.
        reading = false
    }
}


// MARK: - La cabecera «Horizonte» de Entrenar (TI3a «Brasa»)

struct HoyAdjustmentSheet: View {
    let routine: Routine?
    var starter: StarterRoutine? = nil
    let now: Date
    let start: (Planner.Plan) -> Void
    @Environment(\.modelContext) private var context
    @State private var minutes: Int?
    @State private var withoutBench = false
    @State private var home = false
    @State private var adjustment: HoyAdjustment?

    var body: some View {
        let plan = adjustment?.preview(minutes: minutes, withoutBench: withoutBench || home, home: home)
        HoySheetScreen(title: Text("Con menos tiempo o equipo"), subtitle: Text(routine?.localizedName ?? starter?.name ?? ""), isLarge: true) {
            ReadableOptions(selection: $minutes, options: [.init(nil, title: Text("Sin límite"))] +
                            [20, 30, 45].map { (value: Int) in .init(value, title: Text("\(value) min")) }, isTight: true)
                .accessibilityLabel(Text("Tiempo disponible"))
            Toggle("Solo mancuernas y peso corporal", isOn: $home)
            if !home { Toggle("Sin banco", isOn: $withoutBench) }
            Text("El tiempo es aproximado. Se usa el equipo del gimnasio activo. Tu rutina original se conserva.")
                .cenitText(.meta)
            if let adjustment, let plan {
                preview(plan, original: adjustment.source)
            }
        } footer: {
            CapsuleButton("Empezar con estos cambios", role: .primary, fullWidth: true) {
                if let plan, !plan.exercises.isEmpty { start(plan) }
            }
            .disabled(plan?.exercises.isEmpty != false)
        }
        .onAppear {
            guard adjustment == nil else { return }
            let history = TrainingHistory(context: context, before: now)
            let floor = LibraryActions.exercise("db-floor-press", in: context)
            let source = routine.map { Planner.plan(for: $0, history: history, now: now) }
                ?? starter?.preview(history: history, in: context)
            guard let source else { return }
            adjustment = HoyAdjustment(source: source,
                                       floorPress: floor.flatMap { $0.isHidden ? nil : Planner.info(for: $0, history: history) },
                                       available: ActiveGym.setup.availableLoads, duration: routine?.estimatedMinutes ?? starter?.minutes ?? 0)
        }
    }

    @ViewBuilder
    private func preview(_ plan: Planner.Plan, original: Planner.Plan) -> some View {
        if plan.exercises.isEmpty {
            Text("No quedan ejercicios con este equipo. Cambia el ajuste o elige otra rutina.").cenitText(.supporting)
        } else {
            let total = plan.exercises.reduce(0) { $0 + $1.workingSetCount }
            TrainingSummaryText(String(localized: "\(plan.exercises.count) ejercicios · \(total) series de trabajo")).cenitFont(.rowTitle)
            ForEach(plan.exercises.indices, id: \.self) { index in
                let exercise = plan.exercises[index]
                VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                    Text(verbatim: exercise.name).cenitFont(.rowTitle)
                    Text("\(exercise.workingSetCount) series de trabajo").cenitText(.supporting)
                    if let replaced = exercise.replacedExerciseID, let name = original.info[replaced]?.name {
                        Text("En lugar de \(name). Elige el peso al empezar.").cenitText(.meta)
                    }
                }
            }
        }
        let included = Set(plan.exercises.map { $0.replacedExerciseID ?? $0.exerciseID })
        let omitted = original.exercises.filter { !included.contains($0.exerciseID) }.map(\.name)
        if !omitted.isEmpty {
            Text("Se omiten solo hoy").cenitFont(.rowTitle)
            Text(verbatim: omitted.formatted(.list(type: .and))).cenitText(.supporting)
        }
    }
}


/// Solo observa el contacto. Nunca reconoce un gesto ni cancela el toque de un botón o de la lista.
private struct HomeTouch: UIGestureRecognizerRepresentable {
    let changed: (Bool) -> Void

    final class Contact: UIGestureRecognizer {
        var changed: ((Bool) -> Void)?
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { changed?(true) }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
        override func reset() { super.reset(); changed?(false) }
        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    }

    func makeUIGestureRecognizer(context: Context) -> Contact {
        let contact = Contact()
        contact.cancelsTouchesInView = false
        contact.delaysTouchesEnded = false
        contact.changed = changed
        return contact
    }

    func handleUIGestureRecognizerAction(_ recognizer: Contact, context: Context) {}
}
