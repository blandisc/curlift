import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitActivity

@main
struct CenitApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let demo = DemoScreen.fromLaunchArguments()
    private let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    /// El almacén. Nil si no se pudo abrir (después de reintentar): la app muestra la recuperación en lugar de cerrarse.
    @State private var container: ModelContainer?
    @State private var storeFailure: String?
    @State private var app: AppModel

    init() {
        let fresh = FirstRunLaunch.isFresh() || demo?.isFirstRun == true
        let inMemory = demo != nil || isTesting || fresh
        // `-cenitUnits lb`: las demos en libras. Antes de sembrar, para que el ejemplo se siembre redondeado en libras.
        if let unit = MassUnit.launchOverride {
            WeightDisplay.publish(unit)
            ActiveGym.publish(.standard(for: unit))
        }
        // Apple Salud de verdad en la app; simulada en las demos y las pruebas (una sola fábrica).
        HealthServices.configure(demo: demo != nil, testing: isTesting)
        // El conector a modelos externos: el Llavero y los permisos en la app; en memoria en demos y pruebas.
        ConnectorServices.configure(demo: demo != nil, testing: isTesting)
        // Los textos de ayuda: Foundation Models en la app; plantillas en las demos y las pruebas.
        InsightServices.configure(demo: demo != nil, testing: isTesting)
        let today = DemoClock.now()
        let clock: SessionClock = DemoClock.isFrozen() ? FixedClock(now: today) : DemoClock.shift().map(ShiftedClock.init) ?? SystemClock()
        let app = AppModel(clock: clock)
        // Claude y ChatGPT: sin la dirección del servicio (`AssistantServices.address`), no existe para nadie.
        AssistantServices.configure(demo: demo != nil, testing: isTesting, clock: clock)
        _app = State(initialValue: app)
        // Los botones de la Live Activity y de la isla llegan aquí y se aplican a la sesión abierta.
        CenitActivityActions.handler = SessionActivityBridge(app: app)
        // "Empezar la de hoy" del Centro de control: abre la app y empieza (o retoma) la sesión de hoy.
        CenitActivityActions.startToday = { await IntentSupport.startTodayFromControl() }
        // "Elige el peso" de la Live Activity (la serie no tiene peso): abre la sesión con el teclado del peso.
        CenitActivityActions.chooseWeight = { [weak app] in app?.chooseWeightFromActivity() }
        AgentSessionHost.app = app
        // El almacén se reintenta antes de rendirse; si no abre, nada se borra: la recuperación ofrece reintentar,
        // exportar una copia o empezar de nuevo guardando lo de antes aparte.
        switch Self.openStore(inMemory: inMemory) {
        case .success(let container):
            _container = State(initialValue: container)
            _storeFailure = State(initialValue: nil)
            _showsOnboarding = State(initialValue: Self.prepare(container: container, app: app, demo: demo, isTesting: isTesting,
                                                                today: today))
        case .failure(let error):
            _container = State(initialValue: nil)
            _storeFailure = State(initialValue: String(describing: error))
            _showsOnboarding = State(initialValue: false)
        }
        #if DEBUG
        FrameMeter.open()
        #endif
    }

    @MainActor
    private static func openStore(inMemory: Bool) -> Result<ModelContainer, any Error> {
        #if DEBUG
        if let url = DebugScenario.storeURL {
            return Result { try CenitSchema.makeContainer(inMemory: false, iCloud: false, url: url) }
        }
        #endif
        return CenitSchema.openContainer(inMemory: inMemory)
    }

    /// Lo que se hace con el almacén abierto: sembrar el catálogo, retomar la sesión abierta y conectar Siri y el reloj.
    /// Devuelve si toca "Antes de empezar".
    @MainActor
    private static func prepare(container: ModelContainer, app: AppModel, demo: DemoScreen?, isTesting: Bool, today: Date) -> Bool {
        var onboarding = false
        if !isTesting {
            // Toda instalación: el catálogo. Solo las demos (`-cenitScreen`): las rutinas y el historial del diseño. Una
            // instalación real nunca siembra el ejemplo, tampoco después de "Borrar todos mis datos"
            // (`DataReset.wasErased`).
            if demo != nil, demo?.isFirstRun != true {
                try? Seed.run(in: container.mainContext, now: today)
                LibraryCatalog.ensure(in: container.mainContext)
            } else if demo != nil {
                Seed.catalog(in: container.mainContext)
                LibraryCatalog.ensure(in: container.mainContext)
            } else {
                if !FirstRunLaunch.isFresh() {
                    do { try DataReset.recoverRecordings(in: container.mainContext, recordings: WatchLink.recordings) }
                    catch { SaveProblems.current.report(error, target: nil, origin: #function) }
                }
                // Una instalación real siembra el catálogo una vez por versión, no en cada arranque.
                LibraryCatalog.seedAtLaunch(in: container.mainContext)
                ProfilePhoto.shrinkStored(in: container.mainContext)
            }
            if let demo {
                #if DEBUG || MUESTRA || VACIA
                demo.prepare(app: app, context: container.mainContext, today: today)
                #endif
                onboarding = demo.onboardingStep != nil
                #if DEBUG
                DebugScenario.current?.prepare(app: app, context: container.mainContext, today: today)
                DemoAnimation.current?.run(app: app)
                #endif
            } else {
                app.restoreOpenSession(context: container.mainContext)
                onboarding = FirstRun.needsOnboarding(in: container.mainContext)
                // Quien empieza hoy no ve Novedades: para él todo es nuevo.
                if onboarding { NewsSeen().mark(NewsBook.shared.latest) }
                app.tellsNews = !onboarding
            }
            // La unidad elegida (o la de `-cenitUnits`) y el gimnasio activo mandan en lo que se muestra y en el redondeo.
            let settings = AppSettings.current(in: container.mainContext)
            if let unit = MassUnit.launchOverride { settings.massUnit = unit }
            container.mainContext.saveOrReport()
            WeightDisplay.publish(settings.massUnit)
            GymStore.publish(context: container.mainContext)
        }
        // Siri, Atajos y los modelos usan este almacén y esta sesión, por la capa de herramientas (`Agents/`).
        CenitAgents.container = container
        // Con años de historial, se empieza a leer desde aquí y fuera del hilo principal.
        if !isTesting { Task { await WorkoutDigest.warm(container) } }
        // El Apple Watch: la sesión reflejada, el pulso en vivo y las series que detecta (solo con Salud de verdad).
        if HealthServices.mode == .healthKit {
            WatchLink.shared.activate(app: app)
            // La sesión que se retomó arriba llegó antes que el enlace: el reloj la vuelve a seguir si ya la medía (abrir
            // Cénit en el iPhone no abre nada en el reloj; podrías estar en otro entrenamiento).
            if let model = app.session, !model.isFinished { WatchLink.shared.sessionStarted(model, wakesWatch: false) }
            #if DEBUG
            WatchSelfTest.run(app: app)
            #endif
        }
        return onboarding
    }

    /// "Reintentar" en la recuperación: si ahora abre, la app sigue como si nada.
    private func retryStore() {
        switch CenitSchema.openContainer(inMemory: false) {
        case .success(let opened):
            showsOnboarding = Self.prepare(container: opened, app: app, demo: demo, isTesting: isTesting, today: DemoClock.now())
            storeFailure = nil
            container = opened
        case .failure(let error):
            storeFailure = String(describing: error)
        }
    }

    /// "Empezar de nuevo": el almacén que no abre se aparta (no se borra) y se abre uno vacío.
    private func startOverKeepingCopy() {
        do {
            try StoreRecovery.startOver(CenitSchema.storeURL)
            retryStore()
        } catch {
            storeFailure = String(describing: error)
        }
    }

    /// "Antes de empezar": solo en una instalación nueva (o `-cenitScreen inicio-…`).
    @State private var showsOnboarding: Bool

    var body: some Scene {
        WindowGroup {
            Group {
                if let container {
                    content(container)
                        .saveProblemNotice()
                        .weightUnitFromSettings()
                        .modelContainer(container)
                        .cenitBalancedEdges()
                        .modifier(ReadsLandscape())
                } else {
                    StoreRecoveryView(detail: storeFailure ?? "", files: StoreRecovery.files(of: CenitSchema.storeURL),
                                      onRetry: retryStore, onStartOver: startOverKeepingCopy)
                }
            }
        }
    }

    @ViewBuilder
    private func content(_ container: ModelContainer) -> some View {
        #if DEBUG
        if demo == .galeria {
            CenitDesignGallery()
        } else if let demo, demo.importStep != nil {
            ImportDemoRoot(screen: demo)
        } else {
            appContent(container)
        }
        #else
        appContent(container)
        #endif
    }

    private func endOnboarding() {
        app.isBuiltAhead = false
        app.homeParts = HoyPart.all
        showsOnboarding = false
        app.welcomeRequested = false
    }

    @ViewBuilder
    private func appContent(_ container: ModelContainer) -> some View {
        let isWelcoming = showsOnboarding || app.welcomeRequested
        // El recorrido va encima y se quita cuando la app ya está completa debajo: entre los dos nunca hay una pantalla vacía.
        ZStack {
            if !isWelcoming || app.landing != nil || app.isBuiltAhead {
                main(container, isWelcoming: isWelcoming)
                    .accessibilityHidden(isWelcoming)
                    .transition(.identity)
            }
            if isWelcoming {
                // También después de "Borrar todos mis datos" (`welcomeRequested`): la app vuelve limpia a la bienvenida.
                Group {
                    if let step = demo?.onboardingStep {
                        // Solo las demos de la bienvenida anterior (`-cenitScreen inicio-…`).
                        OnboardingRoot(step: step, app: app, isDemo: true, onDone: endOnboarding)
                    } else {
                        RecorridoRoot(app: app, isReplay: LaunchFlags.bool("cenitSoloVer"), onFinish: endOnboarding).environment(app)
                    }
                }
                // Una rutina que te pasan antes de terminar la bienvenida espera a que entres.
                .onOpenURL { app.open($0) }
                // Se quita de golpe: lo de abajo es idéntico o lo funde la cortina. Fundirlo aquí, si el toque de antes aún
                // se estaba dibujando, dejaba ver dos tarjetas a la vez mientras la del Inicio ya viajaba.
                .transition(.asymmetric(insertion: .opacity, removal: .identity))
                .zIndex(1)
            }
        }
    }

    private func main(_ container: ModelContainer, isWelcoming: Bool) -> some View {
        RootView()
            .modifier(AssistantPresence(isWaiting: isWelcoming))
            .environment(app)
            .onOpenURL { app.open($0) }
            .task(id: OpeningTurn(phase: scenePhase, isAhead: app.isBuiltAhead)) {
                guard !app.isBuiltAhead, scenePhase == .active, demo == nil, !isTesting, !FirstRunLaunch.isFresh(),
                      app.session == nil else { return }
                await PlanBackup.automatic(context: container.mainContext, now: .now)
            }
            #if DEBUG
            .modifier(RecorridoReplayOnReturn(app: app))
            .task { if demo == .liveDemo { LiveActivityController.shared.startDemo() } }
            #endif
            .task(id: app.isBuiltAhead) {
                guard !app.isBuiltAhead else { return }
                #if DEBUG
                if HealthPulseSeeder.isEnabled {
                    await HealthPulseSeeder.shared.authorize()
                    await HealthProfileSync.refresh(context: container.mainContext)
                    HealthPulseSeeder.shared.startSession(app: app, context: container.mainContext)
                    return
                }
                #endif
                // Qué ejercicios suman doble en el volumen.
                PairedDumbbells.register(context: container.mainContext)
                // Peso y estatura de Salud para Tú.
                await HealthProfileSync.refresh(context: container.mainContext)
                // Lo que no llegó a Salud (la app se cerró a la fuerza en el Fin, o el reloj nunca guardó el suyo):
                // se reintenta sin duplicar; si el del reloj llegó después del de Cénit, se queda el del reloj.
                // También al volver al frente (`RootView`).
                if HealthServices.mode == .healthKit {
                    await HealthBackfill.catchUp(context: container.mainContext, health: HealthServices.health, now: .now)
                }
            }
    }
}

/// Cuándo toca lo que la app hace al abrir: al frente, y ya no detrás de la bienvenida.
struct OpeningTurn: Equatable {
    var phase: ScenePhase
    var isAhead: Bool
}

/// La foto de perfil: se guarda chica (lado mayor de 256) y se decodifica una vez por foto, no en cada dibujo del avatar, de
/// Tú o de Perfil.
@MainActor
enum ProfilePhoto {
    /// El lado mayor con que se guarda (el avatar más grande mide menos de 100 pt; a 3× sobra).
    static let side: CGFloat = 256
    private static var cached: (data: Data, image: Image)?
    /// Cuántas veces se decodificó (pruebas).
    private(set) static var decodes = 0

    /// La imagen de esta foto, decodificada una sola vez.
    static func image(_ data: Data?) -> Image? {
        guard let data else { return nil }
        if let cached, cached.data == data { return cached.image }
        guard let image = UIImage(data: data).map(Image.init(uiImage:)) else { return nil }
        decodes += 1
        cached = (data, image)
        return image
    }

    /// La foto como se guarda: lado mayor de 256.
    static func downsized(_ data: Data) -> Data? { ExerciseFormView.downsized(data, side: side) }

    /// Una sola vez: la foto que se guardó completa antes de reducirlas se reduce. Una que ya es chica no se toca.
    static func shrinkStored(in context: ModelContext, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: shrunkKey) else { return }
        defaults.set(true, forKey: shrunkKey)
        guard let profile = try? context.fetch(FetchDescriptor<UserProfile>()).first, let data = profile.photoData,
              let image = UIImage(data: data), max(image.size.width, image.size.height) * image.scale > side,
              let small = downsized(data) else { return }
        profile.photoData = small
        context.saveOrReport()
    }

    static let shrunkKey = "perfil.foto.reducida"
}

/// El avatar de arriba a la derecha de cada pestaña: abre Tú en su hoja. La inicial es provisional hasta que exista la cuenta.
struct TuAvatar: View {
    @Environment(AppModel.self) private var app
    @Query private var profiles: [UserProfile]
    /// Sobre el escenario de Hoy: el relleno translúcido del escenario.
    var onStage = false

    var body: some View {
        let profile = profiles.first
        CenitAvatarButton(initial: UserProfile.initial(of: profile),
                          image: ProfilePhoto.image(profile?.photoData),
                          onStage: onStage) { app.openTu() }
    }

    /// La inicial del nombre del perfil ("Ana López" → "A"). Sin nombre: nil (el icono de persona).
    static func initial(of name: String) -> String? {
        name.trimmingCharacters(in: .whitespacesAndNewlines).first.map { String($0).uppercased() }
    }
}

extension DismissAction {
    /// Cierra el teclado y después la hoja o la pantalla completa. Con el teclado arriba, la pantalla bajaba con él pegado y
    /// en el iPhone se atoraba a media bajada (Cancelar en Nueva rutina). Toda vista con campo de texto cierra así
    /// (`TecladoTests`).
    @MainActor func closingKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        callAsFunction()
    }
}
