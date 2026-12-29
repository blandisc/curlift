import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport

/// El recorrido inicial: lo que ve quien abre Curlift por primera vez. Vive dentro de las pestañas de verdad, que salen
/// hasta tu primer día: así, al terminar, nada brinca.
struct RecorridoRoot: View {
    let app: AppModel
    /// Solo para volver a verlo (`recorridoReplay`): salir es cerrarlo, sin guardar ni mover nada de la app.
    var isReplay = false
    let onFinish: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cenitPageMargins) private var margins
    @ScaledMetric(relativeTo: .body) private var type: CGFloat = 1
    @Query private var routines: [Routine]
    @Query private var workouts: [Workout]

    @State private var model: RecorridoModel?
    @State private var sheet: RecorridoSheet?
    @State private var bringing: Bringing?
    /// El último importador que se abrió guardó algo.
    @State private var imported = false
    /// Lo que se escogió en una hoja y se abre cuando termina de cerrarse.
    @State private var pending: RecorridoImport?
    @State private var restores = false
    @State private var pendingRestore = false
    @State private var saved = false
    /// Las medidas de lo que se ve, para decirle al Inicio dónde quedó la tarjeta.
    @State private var frame: RecorridoFrame?
    @State private var curtain = RecorridoCurtain()
    /// Hasta cuándo se lee «Listo para cuando quieras».
    @State private var readUntil: ContinuousClock.Instant?

    /// El importador abierto: de dónde viene y su modelo, uno solo por vez.
    private struct Bringing: Identifiable {
        let source: RecorridoImport
        let model: ImportModel
        var id: RecorridoImport { source }
    }
    @State private var lastSource: RecorridoImport?

    /// La letra más grande con la que caben los títulos y los botones. Las hojas y lo que se lee adentro no tienen tope.
    static let largest = DynamicTypeSize.accessibility2

    var body: some View {
        GeometryReader { proxy in
            // Se mide afuera de las pestañas: cuando salen, nada cambia de lugar.
            let safe = proxy.safeAreaInsets
            let size = CGSize(width: proxy.size.width + safe.leading + safe.trailing, height: proxy.size.height + safe.top + safe.bottom)
            let frame = RecorridoFrame(size: size, safe: safe, margins: margins, type: type)
            TabView(selection: tab) {
                Tab(value: AppTab.entrenar) {
                    ZStack {
                        if let model {
                            RecorridoStage(model: model, app: app, frame: frame,
                                           session: model.step == .first ? app.session : nil, onStart: start, onLater: later, onEmpty: leaveEmpty,
                                           onFirstSet: firstSet, onClose: onFinish, sheet: $sheet)
                        }
                    }
                    // Desde la esquina de la pantalla, aunque las pestañas aparten una orilla (abajo, o a un lado en el Duo cerrado).
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
                    .ignoresSafeArea()
                    .background { if let model { HidesTabsAtOnce(hides: isReplay || (model.step != .day && model.step != .empty)) } }
                    .toolbarVisibility(showsTabs ? .visible : .hidden, for: .tabBar)
                } label: { label(.entrenar) }
                Tab(value: AppTab.biblioteca) { CenitColor.page.ignoresSafeArea() } label: { label(.biblioteca) }
            }
            .tabViewStyle(.sidebarAdaptable)
            .tint(CenitColor.label)
            .ignoresSafeArea()
            .onChange(of: frame, initial: true) { _, frame in
                self.frame = frame
                app.landing?.screen = frame.size
            }
            // Ya vas de salida: un toque aquí no llevaría a ningún lado. Mientras lees todavía puedes cambiar de idea.
            .allowsHitTesting(app.landing == nil || isReading)
        }
        .background { RecorridoCurtainAnchor(curtain: curtain) }
        .dynamicTypeSize(...Self.largest)
        .onAppear(perform: open)
        .sheet(item: $sheet, onDismiss: openPending) { sheet in content(of: sheet).tint(Color.accentColor) }
        .sheet(isPresented: $restores) { RestoreBackupSheet(onRestored: finish).tint(Color.accentColor) }
        .fullScreenCover(item: $bringing, onDismiss: closedImport) { source in importer(source).tint(Color.accentColor) }
        .task(id: model?.step) { await buildAhead() }
        .onChange(of: app.landing?.isReady == true) { _, isReady in if isReady { uncover() } }
        .onChange(of: model?.isReady == true) { _, isReady in if !isReady { stay() } }
        // Tus datos llegaron por otro lado (tu iCloud, un respaldo o el reloj): esto ya no es una primera vez.
        .onChange(of: !routines.isEmpty || !workouts.isEmpty, initial: true) { _, hasData in
            if hasData, bringing == nil, !saved, model?.yieldsToData == true { finish() }
        }
    }

    private func label(_ tab: AppTab) -> some View { Label { tab.title } icon: { Image(systemName: tab.systemImage) } }

    /// Al volver a verlo no hay pestañas: tocarlas sería salir a otra parte de la app.
    private var showsTabs: Bool { !isReplay && (model?.step == .day || model?.step == .empty) }

    /// Biblioteca es una salida: guarda lo que ya escogiste.
    private var tab: Binding<AppTab> {
        Binding(get: { .entrenar }, set: { next in
            guard next == .biblioteca, showsTabs, let model else { return }
            stay()
            saved = true
            if model.step == .day { model.saveProgram() }
            leave(to: .library)
        })
    }

    private func open() {
        guard model == nil else { return }
        #if DEBUG
        CenitMotion.slowdown = LaunchFlags.double("cenitLento")
        // Una prueba empieza desde cero, salvo la que revisa que se retoma donde ibas.
        if !isReplay, FirstRunLaunch.isFresh(), !LaunchFlags.bool("cenitRetoma") { RecorridoModel.forget() }
        #endif
        let model = RecorridoModel(context: context, now: { [app] in app.now }, isReplay: isReplay)
        #if DEBUG
        if let step = LaunchFlags.string("cenitRecorrido").flatMap(RecorridoModel.Step.init) {
            model.jump(to: step, need: LaunchFlags.string("cenitNecesidad"), empty: LaunchFlags.string("cenitVacio").flatMap(RecorridoEmpty.init))
            if LaunchFlags.bool("cenitFicha") { model.openSheet(atScience: LaunchFlags.bool("cenitCiencia")) }
            model.restsByPulse = LaunchFlags.bool("cenitPulso")
            let sheets: [String: RecorridoSheet] = ["how": .how(model.example?.key ?? ""), "raise": .raise, "studies": .studies, "plan": .plan,
                                                    "assistant": .assistant, "history": .history]
            sheet = LaunchFlags.string("cenitHoja").flatMap { sheets[$0] }
        }
        #endif
        self.model = model
    }

    // MARK: Salir

    /// Lo que tarda en posarse «Tu primer día»: hasta entonces todo se mueve.
    private static let settled = Duration.milliseconds(900)

    /// La app se arma detrás de la última pantalla mientras la lees, con todo quieto. En las demás no está.
    private func buildAhead() async {
        guard let model, !isReplay, model.step == .day else { return forgetAhead() }
        try? await Task.sleep(for: Self.settled)
        guard !Task.isCancelled, model.step == .day, !model.isReady, sheet == nil, app.landing == nil else { return }
        HoyEntryRamp.played = true
        #if DEBUG
        FrameMeter.exit("0 antes")
        #endif
        await buildParts { model.step == .day && !model.isReady && app.landing == nil }
        if app.isBuiltAhead, !model.isReady { model.readExercises() }
    }

    /// Arma la app detrás, una parte a la vez; entre una y otra la pantalla responde. Sigue donde se quedó.
    private func buildParts(while wanted: @MainActor () -> Bool) async {
        if !app.isBuiltAhead {
            app.homeParts = .tabs
            app.isBuiltAhead = true
        }
        repeat {
            await rests()
            guard !Task.isCancelled, app.isBuiltAhead, wanted() else { return }
            if let next = app.homeParts.next { app.homeParts = next } else { return }
        } while true
    }

    /// Dos cuadros a tiempo: lo de antes ya se dibujó.
    private func rests() async {
        let clock = ContinuousClock()
        var calm = 0, last = clock.now
        for _ in 0..<30 where calm < 2 {
            try? await Task.sleep(for: .milliseconds(16))
            let now = clock.now
            calm = now - last < .milliseconds(30) ? calm + 1 : 0
            last = now
        }
    }

    private func forgetAhead() {
        guard app.isBuiltAhead else { return }
        app.isBuiltAhead = false
        app.homeParts = .all
    }

    /// «Empezar ahora»: guarda tu programa y abre la sesión de hoy, la de verdad.
    private func start() {
        guard let model, !isReplay else { return }
        stay()
        saved = true
        guard let routine = model.saveProgram() else { return leave(to: .home) }
        // La sesión se abre aquí mismo, no en la app de atrás.
        forgetAhead()
        app.start(routine, context: context)
        guard app.session != nil else { return leave(to: .home) }
        withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) { model.go(.first) }
    }

    /// Tu primera serie, anotada: sigue la sesión con su descanso corriendo.
    private func firstSet() {
        app.session?.complete()
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            leave(to: .session)
        }
    }

    /// «Hoy no, déjalo listo».
    private func later() {
        guard let model, !isReplay else { return }
        saved = true
        #if DEBUG
        FrameMeter.exit("1 palabras", isTap: true)
        #endif
        withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { model.keepReady() }
        Task {
            // Mientras se lee pudiste empezar o escoger otro.
            @MainActor func stays() -> Bool { model.isReady && model.step == .day && app.landing == nil }
            let read = ContinuousClock.now + .milliseconds(900)
            // El Inicio se arma mientras lees: después del cambio de palabras y antes de que te vayas, para no dejarte esperando.
            try? await Task.sleep(for: .milliseconds(380))
            guard stays() else { return }
            #if DEBUG
            FrameMeter.exit("2 armado")
            #endif
            // Lo que falte por armar (tocaste antes de tiempo) y lo que acabas de guardar, por partes y antes de medir.
            HoyEntryRamp.played = true
            await buildParts(while: stays)
            guard stays() else { return }
            model.saveReady()
            await rests()
            guard stays() else { return }
            readUntil = read
            app.walkthroughHandoff = frame.map {
                RecorridoHandoff(frame: $0, extraRow: model.need?.id == RecorridoNeed.strength, figure: model.program?.days.first?.exercises.first?.exerciseKey)
            }
            leave(to: .home, carries: true)
        }
    }

    /// El Inicio ya se está armando debajo, pero todavía lees «Listo para cuando quieras».
    private var isReading: Bool { app.landing?.carries == true && model?.isLeaving == false }

    /// Cambiaste de idea mientras leías: ya no hay viaje.
    private func stay() {
        guard isReading else { return }
        app.landing = nil
        curtain.drop()
    }

    private func leaveEmpty() {
        guard let model, !isReplay else { return }
        switch model.empty {
        case .nothing: withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) { model.change() }
        case .free:
            saved = true
            model.complete()
            app.startFree(context: context)
            leave(to: .session)
        case .routine:
            leave(to: .routineEditor)
            app.routineEditor = .new
        case .plan: sheet = .plan
        case .history: sheet = .history
        }
    }

    private func finish() { leave(to: .home) }

    /// - Parameter carries: la tarjeta de tu primer día viaja a su lugar en el Inicio.
    private func leave(to exit: RecorridoModel.Exit, carries: Bool = false) {
        guard !isReplay else { return onFinish() }
        guard app.landing == nil else { return }
        saved = true
        if !carries { model?.complete() } // con viaje, hasta que ya no puedas cambiar de idea
        app.tab = exit == .library ? .biblioteca : .entrenar
        // El Inicio llega ya puesto, sin volver a tejer el nombre ni subir sus tarjetas.
        HoyEntryRamp.played = true
        guard exit == .home, let model else { return fade() }
        curtain.close(onlyTabs: carries)
        // Se arma debajo, con el recorrido todavía completo encima, y avisa cuando está (`HoyView.land`).
        app.landing = RecorridoLanding(model: model, frame: carries ? frame : nil, isStill: reduceMotion)
        app.isBuiltAhead = false
        app.homeParts = .all
        Task {
            // Si algo lo detuviera, el recorrido no se queda puesto.
            try? await Task.sleep(for: .seconds(Self.patience))
            if app.landing?.isReady == false { app.landing = nil; model.complete(); fade() }
        }
    }

    private static let patience = 3.0

    /// El Inicio ya está completo debajo: con la tarjeta de viaje, el cambio no se nota; si no, uno se funde en el otro.
    private func uncover() {
        guard let landing = app.landing, landing.carries else {
            app.landing = nil
            return fade()
        }
        Task {
            if let readUntil { try? await Task.sleep(until: readUntil) }
            guard app.landing === landing else { return }
            landing.model.complete()
            // Abriste o cerraste el Duo mientras leías: lo que se midió ya no vale.
            guard landing.screen == landing.frame?.size else {
                app.landing = nil
                return fade()
            }
            #if DEBUG
            FrameMeter.exit("3 se va el muñeco")
            #endif
            // El muñeco se despide, y en cuanto se va, la tarjeta ya va en camino.
            withAnimation(CenitMotion.animation(CenitMotion.leave(0.18), reduceMotion: reduceMotion)) { landing.model.isLeaving = true }
            try? await Task.sleep(for: .milliseconds(180))
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { onFinish() }
            landing.isBare = true
            curtain.open(isSame: true)
        }
    }

    private func fade() {
        curtain.close()
        onFinish()
        curtain.open(isSame: false)
    }

    // MARK: Las hojas

    @ViewBuilder
    private func content(of sheet: RecorridoSheet) -> some View {
        let type = model?.program?.recorridoType ?? .full
        switch sheet {
        case .how(let key): RecorridoHowSheet(key: key, name: model?.name(key) ?? "")
        case .raise:
            RecorridoWhySheet(reasons: RecorridoReason.progression().map { [$0] } ?? [], type: type,
                              extra: model.flatMap { model in model.example.map { RecorridoWhySheet.amount($0, weight: model.weight) } })
        case .studies: RecorridoWhySheet(reasons: model?.program.map { RecorridoReason.reasons(of: $0.id) } ?? [], type: type)
        case .plan, .history:
            RecorridoBringSheet(isHistory: sheet == .history, onAssistant: { self.sheet = .assistant }, onImport: bring, onBackup: {
                pendingRestore = true
                self.sheet = nil
            })
        case .assistant: RecorridoAssistantSheet { bring(.answer($0)) }
        }
    }

    private func bring(_ source: RecorridoImport) {
        pending = source
        sheet = nil
    }

    private func openPending() {
        if pendingRestore { pendingRestore = false; restores = true }
        guard let source = pending else { return }
        pending = nil
        let flow = ImportModel(step: source.empty == .plan ? .ai : .file, library: { [context] in LibraryExercise.all(in: context) })
        if source == .hevy { flow.fromApp = .hevy }
        if case .answer(let text) = source { Task { await flow.read(text) } }
        imported = false
        lastSource = source
        bringing = Bringing(source: source, model: flow)
    }

    private func importer(_ bringing: Bringing) -> some View {
        ImportFlowView(model: bringing.model, programSink: EnrollingProgramSink(now: app.now), onSaved: { _ in imported = true })
    }

    /// Lo que guardó lo lleva a Entrenar. Sin guardar nada, te espera donde dice qué sigue.
    private func closedImport() {
        guard !imported else { return finish() }
        guard let model, let lastSource, model.step != .empty || model.empty != lastSource.empty else { return }
        withAnimation(CenitMotion.animation(CenitMotion.travel, reduceMotion: reduceMotion)) { model.finish(without: lastSource.empty) }
    }
}

extension View {
    /// Vuelve a ver el recorrido completo, desde la portada, encima de lo que haya. No guarda nada: al cerrarlo, tu programa, tu
    /// historial y la sesión que tengas abierta están como estaban.
    func recorridoReplay(isPresented: Binding<Bool>, app: AppModel) -> some View {
        fullScreenCover(isPresented: isPresented) {
            RecorridoRoot(app: app, isReplay: true) { isPresented.wrappedValue = false }
                .cenitBalancedEdges()
                .environment(app)
        }
    }
}

#if DEBUG
/// `-cenitVuelve YES` (pruebas): el recorrido se abre para volver a verlo cada vez que la app regresa al frente.
struct RecorridoReplayOnReturn: ViewModifier {
    let app: AppModel
    @Environment(\.scenePhase) private var phase
    @State private var wasAway = false
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content.recorridoReplay(isPresented: $isPresented, app: app)
            .onChange(of: phase) { _, phase in
                if phase == .background { wasAway = true }
                guard phase == .active, wasAway else { return }
                wasAway = false
                isPresented = LaunchFlags.bool("cenitVuelve")
            }
    }
}
#endif

/// Al abrir, el sistema dibuja las pestañas y luego las esconde con animación, aunque se pidan ocultas: se asomaban un instante.
/// Se esconden antes de que se dibuje la primera vez.
private struct HidesTabsAtOnce: UIViewControllerRepresentable {
    let hides: Bool

    final class Controller: UIViewController {
        /// Solo la primera vez: después, las pestañas entran y salen con el recorrido.
        var hides = false

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            if hides { tabBarController?.setTabBarHidden(true, animated: false) }
            hides = false
        }
    }

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.hides = hides
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {}
}
