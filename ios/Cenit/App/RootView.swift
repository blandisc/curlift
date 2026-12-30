import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport
import CenitActivity

/// La raíz: el `TabView` del sistema con dos pestañas (Liquid Glass de iOS 26, sin estilos propios encima). En compacto
/// es el dock de abajo (no se encoge al bajar); en ancho regular, la barra que se vuelve barra lateral
/// (`sidebarAdaptable`), camino a iPhone Duo. Tú se abre en una hoja desde el avatar de cada encabezado.
///
/// La sesión abierta va en el lugar que iOS da sobre el dock (`tabViewBottomAccessory`, como Música): ya
/// no tapa Empezar ya ni lo de abajo; es la misma barra de siempre (`SessionBar`); "Seguir entrenando" queda en la tarjeta
/// de hoy. Antes de iOS 26.1 (sin `isEnabled`, el accesorio vacío se vería) sigue la mini barra que flota, con su espacio
/// reservado al final de las listas.
struct RootView: View {
    private struct BehindHomeSheets: ViewModifier {
        let stage: HoyStage
        func body(content: Content) -> some View { content.accessibilityHidden(stage.isOpen) }
    }

    private struct HomeNews: ViewModifier {
        let app: AppModel
        let stage: HoyStage
        func body(content: Content) -> some View { content.newsArrival(app: app, isHomeCovered: stage.isOpen) }
    }

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    /// Lo que mide la mini barra, para que el final de las listas no quede debajo.
    @State private var searchAboveTabs = true
    @State private var miniBarHeight: CGFloat = 0
    /// Lo elegido en "Tienes … en curso": se aplica cuando la hoja termina de cerrarse (abrir la sesión encima de una hoja
    /// que se va no se ve).
    @State private var conflictChoice: (StartConflict, StartConflict.Choice)?
    /// El ancho máximo de la mini barra en tamaño regular.
    private static let miniBarWidth: CGFloat = 520
    /// La sesión se abre con zoom desde la tarjeta de hoy y, al cerrarla, regresa a ella.
    @Namespace private var sessionZoom
    /// Las hojas que crecen desde el Inicio pasan por encima del dock.
    @State private var hoyStage = HoyStage()

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.tab) {
            ForEach(AppTab.allCases) { tab in
                Tab(value: tab) {
                    tabRoot(tab)
                } label: {
                    Label { tab.title } icon: { Image(systemName: tab.systemImage) }
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .environment(\.dockOverColumn, searchAboveTabs)
        // Medir el contenedor completo, no el espacio que deja el teclado en la lista.
        .onGeometryChange(for: Bool.self) { geometry in
            let insets = geometry.safeAreaInsets
            return CenitColumn.searchAboveTabs(screen: geometry.size, insets: insets)
        } action: { searchAboveTabs = $0 }
        // El dock no se encoge al bajar, para que la barra de la sesión se vea siempre completa.
        .modifier(SessionAccessorySlot(isEnabled: showsMiniBar) {
            if let session = app.session { SessionBar(model: session, background: .system) { app.presentSession() } }
        })
        // La pestaña activa va en el color del texto (blanco en oscuro, negro en claro), no en el acento. Adentro de cada
        // pestaña y de las hojas se restablece el acento de la app.
        .tint(CenitColor.label)
        // Con una hoja del Inicio abierta, lo de atrás no se lee ni se toca.
        .modifier(BehindHomeSheets(stage: hoyStage))
        .overlay { HoyStageLayer(stage: hoyStage).tint(Color.accentColor) }
        .environment(\.hoyStage, hoyStage)
        .sheet(isPresented: $app.showsTu, onDismiss: { app.tuDismissed() }) {
            TuView()
                .environment(app)
                .saveProblemNotice()
                .tint(Color.accentColor)
                // La página de toda pestaña (en oscuro, el gris elevado de las hojas).
                .cenitTallSheet(background: CenitColor.page, twoHeights: false)
        }
        .fullScreenCover(isPresented: $app.isSessionPresented) {
            if let session = app.session {
                SessionScreen(model: session, onMinimize: { app.minimize() }, onClose: { app.close() })
                    .tint(Color.accentColor)
                    // La tarjeta de "Hoy toca" se abre y se vuelve la sesión. Es el `travel` del vocabulario (resorte sin
                    // rebote) hecho con el zoom de iOS: interrumpible y se puede regresar con el dedo a medio camino; su
                    // duración la pone el sistema. Con Reducir movimiento, iOS lo cambia por un fundido.
                    .navigationTransition(.zoom(sourceID: SessionZoom.sourceID, in: sessionZoom))
            }
        }
        .fullScreenCover(item: $app.routineEditor) { RoutineEditorView(target: $0) }
        .modifier(IncomingRoutineScreen(app: app))
        .modifier(HomeNews(app: app, stage: hoyStage))
        // Empezar con otra sesión abierta: nunca se pierde la primera. Una hoja de Cénit, no el diálogo del sistema.
        .sheet(item: $app.startConflict, onDismiss: {
            guard let (conflict, choice) = conflictChoice else { return }
            conflictChoice = nil
            app.resolve(conflict, choice)
        }) { conflict in
            StartConflictSheet(conflict: conflict) { choice in
                conflictChoice = (conflict, choice)
                app.startConflict = nil
            }
            .tint(Color.accentColor)
        }
        // Un mismo aviso para la rutina sin ejercicios, sin series o solo con calentamiento (T5-B).
        .alert(Text("Esta rutina no tiene series de trabajo"), isPresented: emptyShown, presenting: app.emptyRoutine) { notice in
            Button("Editar rutina") { app.editEmptyRoutine(notice) }
            Button("Ahora no", role: .cancel) { app.emptyRoutine = nil }
        } message: { notice in
            Text("Agrega al menos una serie de trabajo a \(notice.name) para empezar.")
        }
        // El Fin siempre aparece: si la última serie se marcó desde la mini barra, la Live Activity o el reloj, la sesión
        // termina con la cubierta cerrada; al verla (o al volver a la app) se abre el Fin para elegir el esfuerzo y guardar.
        .onChange(of: app.session?.isFinished ?? false) { app.settleSession(isActive: scenePhase == .active) }
        // La pantalla encendida mientras la sesión sigue abierta, aunque esté minimizada.
        .modifier(SessionKeepsScreenOn(isActive: app.session != nil && app.session?.summary == nil))
        .onChange(of: scenePhase) {
            app.settleSession(isActive: scenePhase == .active)
            // Al salir de la app (después de cambiar rutinas o la semana), el reloj recibe el plan al día.
            if scenePhase == .background { WatchLink.shared.sendPlan() }
        }
        // Avisos: se vuelven a programar al abrir y al salir, con el plan y lo hecho hoy (nunca en un descanso).
        .task(id: OpeningTurn(phase: scenePhase, isAhead: app.isBuiltAhead)) {
            guard !app.isBuiltAhead, !app.isClockFrozen, scenePhase != .inactive else { return }
            await Reminder.refresh(in: context, now: app.now)
            // Al volver al frente, lo que no llegó a Salud (el reloj tiene su plazo; ver `HealthBackfill.watchGrace`).
            if scenePhase == .active, HealthServices.mode == .healthKit {
                await HealthBackfill.catchUp(context: context, health: HealthServices.health, now: .now)
            }
        }
        // Terminar sin ninguna serie la descarta: la cubierta se cierra y la sesión se suelta.
        .onChange(of: app.session?.isDiscarded ?? false) { app.settleSession(isActive: scenePhase == .active) }
        .task(id: app.isClockFrozen) {
            guard !app.isClockFrozen else { return }
            while !Task.isCancelled {
                withAnimation(CenitMotion.animation(CenitMotion.settle, reduceMotion: reduceMotion)) { app.tick() }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private var emptyShown: Binding<Bool> {
        Binding(get: { app.emptyRoutine != nil }, set: { if !$0 { app.emptyRoutine = nil } })
    }

    private var showsMiniBar: Bool {
        guard let session = app.session else { return false }
        return !app.isSessionPresented && !app.routineShowsSessionBar && !app.homeShowsSession && !session.isFinished && !session.isDiscarded
    }

    @ViewBuilder
    private func tabRoot(_ tab: AppTab) -> some View {
        Group {
            switch tab {
            case .entrenar: if app.homeParts > .tabs { HoyView() } else { CenitColor.page.ignoresSafeArea() }
            case .biblioteca: LibraryView()
            }
        }
        // Mientras se arma detrás del recorrido no hay dos juegos de pestañas: las que se ven y se tocan son las de él. Va
        // atrás y solo en ese rato: puesto en la pestaña, aun en automático, le ganaba a la ficha del programa y al detalle
        // de rutina, que esconden la barra, y ella tapaba su botón.
        .background { if app.isBuiltAhead { Color.clear.toolbarVisibility(.hidden, for: .tabBar) } }
        .tint(Color.accentColor)
        .environment(\.sessionZoom, sessionZoom)
        .environment(\.miniBarHeight, showsMiniBar && !SessionAccessorySupport.isAvailable ? miniBarHeight : 0)
        .overlay(alignment: .bottom) {
            // Solo antes de iOS 26.1: después la sesión vive en el accesorio del dock.
            if showsMiniBar, !SessionAccessorySupport.isAvailable, let session = app.session {
                SessionBar(model: session) { app.presentSession() }
                    .frame(maxWidth: Self.miniBarWidth)
                    .padding(.horizontal, CenitSpacing.group)
                    .padding(.bottom, CenitSpacing.item)
                    // El alto con su aire de abajo: lo que la pantalla deja libre al final.
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { miniBarHeight = $0 }
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

extension View {
    /// Kilos o libras para todo lo de adentro: lee `AppSettings.massUnit` (la única fuente), lo pone en el entorno
    /// (`\.weightUnit`, que leen los componentes de CenitDesign) y lo publica en `WeightDisplay` (el texto armado fuera de
    /// las vistas) y en el redondeo (`GymStore.publish`: sin gimnasios, lo estándar de esa unidad).
    func weightUnitFromSettings() -> some View { modifier(WeightUnitFromSettings()) }
}

private struct WeightUnitFromSettings: ViewModifier {
    @Environment(\.modelContext) private var context
    @Query private var settings: [AppSettings]

    func body(content: Content) -> some View {
        let unit = settings.first?.massUnit ?? WeightDisplay.unit
        content
            .environment(\.weightUnit, unit.unit)
            .onChange(of: unit, initial: true) {
                guard WeightDisplay.unit != unit else { return }
                WeightDisplay.publish(unit)
                GymStore.publish(context: context)
            }
    }
}

extension EnvironmentValues {
    /// Alto de la mini barra que flota sobre el dock (0 sin sesión abierta o fuera de las pestañas).
    @Entry var miniBarHeight: CGFloat = 0
    /// El espacio de nombres del zoom de la sesión. Nil fuera de las pestañas (demos sueltas, pruebas).
    @Entry var sessionZoom: Namespace.ID? = nil
}

extension View {
    /// Las listas de cada pestaña (también las pantallas empujadas: Programa, Explorar, Detalle de rutina) dejan libre lo
    /// que mide la mini barra; el dock del sistema ya lo descuenta el área segura.
    func miniBarClearance() -> some View {
        modifier(MiniBarClearance())
    }
}

private struct MiniBarClearance: ViewModifier {
    @Environment(\.miniBarHeight) private var height

    func body(content: Content) -> some View {
        content.safeAreaPadding(.bottom, height)
    }
}

/// «Seguir entrenando»: la sesión abierta, minimizada. Es UNA sola barra (`MiniBar` de CenitDesign) en sus tres lugares: el
/// accesorio del dock (iOS 26.1+, `.system`: el dock pone el vidrio), la barra que flota sobre las pestañas antes de 26.1 y
/// la rutina del día, que esconde el dock (`.glass`). El aro de 44 con la figura del ejercicio se llena con el descanso (o
/// con las series), «Serie 2 de 3», el ejercicio, el tiempo y el ✓, que marca la serie (sin peso todavía, abre la sesión con
/// el teclado: no registra un 0).
struct SessionBar: View {
    let model: SessionModel
    var background: MiniBar.Background = .glass
    var onOpen: () -> Void

    var body: some View {
        miniBar.trainingType(model.type)
    }

    var miniBar: MiniBar {
        let exercise = model.currentExercise
        return MiniBar(artwork: exercise?.artwork, exercise: exercise?.name ?? model.session.routineName,
                       setLine: Text(setLine), value: Text(value), progress: progress, background: background,
                       openAccessibility: Text(accessibility), onOpen: onOpen, onDone: {
                           let opens = model.primaryOpensKeypad
                           model.primaryTap()
                           if opens { onOpen() }
                       })
    }

    /// "Serie 2 de 3" (la que toca del ejercicio de ahora); sin ejercicio, el nombre de la rutina.
    var setLine: String {
        guard let exercise = model.currentExercise else { return model.session.routineName }
        let done = exercise.sets.indices.filter { model.session.status(of: SetRef(slot: exercise.id, index: $0)) == .done }.count
        return String(localized: "Serie \(min(done + 1, exercise.sets.count)) de \(exercise.sets.count)")
    }

    /// Lo que falta del descanso ("0:48"), o lo que llevas si no tiene límite. Sin descanso, nil.
    var restValue: String? {
        guard let rest = model.rest else { return nil }
        let elapsed = model.restElapsed
        switch rest.plan {
        case .timer(let seconds, _): return SessionText.clock(max(0, Double(seconds) - elapsed))
        case .heartRate: return SessionText.clock(model.restStatus?.remaining ?? elapsed)
        case .open, .none: return SessionText.clock(elapsed)
        }
    }

    /// El tiempo: lo que falta del descanso o, en serie, el de la sesión.
    private var value: String { restValue ?? SessionText.clock(model.elapsed) }

    /// El aro: el descanso que corre (por pulso, hacia el mínimo) o, en serie, las series de la sesión.
    private var progress: Double {
        guard let rest = model.rest else { return model.progress.fraction }
        let elapsed = model.restElapsed
        switch rest.plan {
        case .timer(let seconds, _): return seconds > 0 ? elapsed / Double(seconds) : 0
        case .heartRate(_, let minimum, _, _, _): return minimum > 0 ? elapsed / Double(minimum) : 0
        case .open, .none: return 0
        }
    }

    private var accessibility: String {
        let name = model.currentExercise?.name ?? model.session.routineName
        guard let rest = restValue else { return String(localized: "Volver a la sesión: \(name), \(setLine)") }
        return String(localized: "Volver a la sesión: \(name), \(setLine), descanso \(rest)")
    }
}

/// De dónde sale (y a dónde regresa) la sesión al abrirla: la tarjeta de "Hoy toca".
enum SessionZoom {
    static let sourceID = "sesion"
}

extension View {
    /// Marca esta vista como el origen del zoom de la sesión (la tarjeta de hoy), con su misma curva de tarjeta.
    func sessionZoomSource(cornerRadius: CGFloat = CenitRadius.card) -> some View { modifier(SessionZoomSource(cornerRadius: cornerRadius)) }
}

private struct SessionZoomSource: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.sessionZoom) private var namespace

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedTransitionSource(id: SessionZoom.sourceID, in: namespace) { source in
                source.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        } else {
            content
        }
    }
}

/// El lugar de la sesión abierta sobre el dock. Con iOS 26.1 o más, `tabViewBottomAccessory(isEnabled)`; antes, nada (la
/// mini barra flota como antes).
struct SessionAccessorySlot<Accessory: View>: ViewModifier {
    let isEnabled: Bool
    @ViewBuilder let accessory: () -> Accessory

    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: isEnabled) { accessory() }
        } else {
            content
        }
    }
}

enum SessionAccessorySupport {
    /// `tabViewBottomAccessory(isEnabled:)` llegó en iOS 26.1.
    static var isAvailable: Bool {
        if #available(iOS 26.1, *) { return true }
        return false
    }
}

/// CR: la rutina que alguien te pasó, para revisarla antes de guardarla, o el motivo por el que no se pudo abrir.
private struct IncomingRoutineScreen: ViewModifier {
    @Bindable var app: AppModel
    @Environment(\.modelContext) private var context

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: $app.incomingRoutine) { incoming in
                ImportFlowView(model: ImportModel(shared: incoming.plan, library: { [context] in LibraryExercise.all(in: context) }),
                               onSaved: { _ in app.tab = .entrenar })
            }
            .alert(Text("No se pudo abrir la rutina"),
                   isPresented: Binding { app.incomingError != nil } set: { if !$0 { app.incomingError = nil } },
                   presenting: app.incomingError) { _ in
                Button("Entendido", role: .cancel) {}
            } message: { error in
                if error == .newerVersion {
                    Text("La hicieron con una versión más nueva de Curlift. Actualiza la tuya y vuelve a abrirla.")
                } else {
                    Text("El archivo no es una rutina de Curlift o llegó dañado. Pide que te la pasen otra vez.")
                }
            }
    }
}
