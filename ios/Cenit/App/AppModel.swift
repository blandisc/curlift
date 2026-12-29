import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
import CenitImport
import CenitActivity
import CenitConnect

/// Las dos pestañas del dock: Entrenar (la principal: el escenario de hoy, Cómo vas y tus rutinas) y Biblioteca. Progreso
/// ya no es pestaña (opción B, "hoy primero, progreso a un toque"): Tu progreso se empuja dentro de Entrenar desde Cómo vas.
/// Tú tampoco: el avatar de cada encabezado la abre en una hoja (`AppModel.showsTu`).
enum AppTab: String, CaseIterable, Hashable, Identifiable {
    case entrenar, biblioteca

    var id: String { rawValue }

    var title: Text {
        switch self {
        case .entrenar: Text("Entrenar")
        case .biblioteca: Text("Biblioteca")
        }
    }

    var systemImage: String {
        switch self {
        case .entrenar: "dumbbell.fill"
        case .biblioteca: "books.vertical"
        }
    }
}

/// El estado de la app: la pestaña, Tú (hoja), la sesión abierta (con o sin cubierta) y el reloj.
@MainActor
@Observable
final class AppModel {
    var tab: AppTab = .entrenar
    /// Tú, en una hoja sobre cualquier pestaña (el avatar de arriba a la derecha).
    var showsTu = false
    /// Una sesión pidió su cubierta mientras Tú estaba abierta: se presenta al cerrarse la hoja.
    private(set) var presentsSessionAfterTu = false
    /// A dónde ir dentro de Entrenar al llegar (Primer día: "Elige un programa", "Ver rutina"; Tú; "Ver resumen" y "La
    /// última vez" abren la Sesión pasada). Entrenar lo consume.
    var entrenarRoute: EntrenarRoute?
    /// La sesión pasada recién registrada a mano abre su hoja Editar al llegar (para llenarla). La consume.
    var editsPastSession: PersistentIdentifier?
    private(set) var session: SessionModel?
    var isSessionPresented = false
    /// A dónde abre Tú (la guía, Novedades). Tú lo consume al aparecer.
    var tuRoutes: [TuRoute] = []
    /// Llegaste por el widget, la isla o un archivo: lo nuevo espera a la siguiente vez que abras.
    var cameFromOutside = false
    /// Ya pasaste la bienvenida en una instalación de verdad: solo entonces se cuenta lo nuevo.
    var tellsNews = false
    /// El detalle de la rutina en curso ya muestra la barra de la sesión abajo: la del dock se esconde para que no salgan
    /// dos.
    var routineShowsSessionBar = false
    /// La tarjeta de Entrenar ya dice la sesión abierta; la barra sale al bajar.
    var homeShowsSession = false
    private(set) var clock: SessionClock
    private(set) var now: Date

    init(clock: SessionClock = SystemClock()) {
        self.clock = clock
        self.now = clock.now
    }

    func setClock(_ clock: SessionClock) {
        self.clock = clock
        now = clock.now
    }

    var isClockFrozen: Bool { clock is FixedClock }

    /// "Empezar" con otra sesión abierta: la pregunta que muestra `RootView` (continuar la abierta o terminarla y empezar).
    var startConflict: StartConflict?
    /// Hay un Apple Watch emparejado con Cénit: «Empezar» arranca con él y los menús ofrecen «Solo en el iPhone».
    var canChooseStartDevice: () -> Bool = {
        #if DEBUG
        if LaunchFlags.bool("cenitMostrarInicioReloj") { return true }
        #endif
        return WatchLink.isWatchAvailable
    }
    /// El botón del reloj de Hoy llamó al reloj y no contestó: Hoy explica cómo empezar.
    var watchStartUnanswered = false
    /// "Empezar" una rutina sin ejercicios: el aviso que lleva al editor.
    var emptyRoutine: EmptyRoutineNotice?
    /// CR: la rutina que llegó como archivo, por revisar, o por qué no se pudo leer.
    var incomingRoutine: IncomingRoutine?
    /// Un asistente quiere conectarse (`AssistantPresence` abre la hoja).
    var assistantRequest: AssistantRequestID?
    var incomingError: SharedRoutine.ReadError?
    /// El editor de rutina abierto desde ese aviso.
    var routineEditor: RoutineEditorTarget?
    /// "Borrar todos mis datos": la app vuelve a la bienvenida.
    var welcomeRequested = false
    /// El recorrido inicial acaba de terminar y su tarjeta sigue en pantalla: el Inicio la toma al aparecer.
    @ObservationIgnored var walkthroughHandoff: RecorridoHandoff?
    /// El Inicio se está armando debajo del recorrido, o su tarjeta va camino a su lugar.
    var landing: RecorridoLanding?
    /// La app ya se armó detrás de «Tu primer día», mientras lo lees: al salir no hay que construirla toda de golpe, que detenía
    /// la pantalla más de un segundo. Todavía es la bienvenida: nada de lo que hace al abrir (avisos, Salud, respaldo) corre aún.
    var isBuiltAhead = false
    /// Lo que ya se armó del Inicio cuando se arma detrás del recorrido: por partes, para que entre una y otra la pantalla responda.
    var homeParts = HoyPart.all
    /// Las sesiones que se terminaron para empezar otra: se quedan vivas hasta que terminan de escribir en Salud.
    private var retiring: [SessionModel] = []

    /// "Empezar": abre la sesión de una rutina a pantalla completa. Es la única puerta (Entrenar, Detalle de rutina,
    /// Programa, Siri y los modelos): con otra sesión abierta pregunta antes (`startConflict`) para no perder la primera;
    /// con la misma rutina abierta, la abre; una rutina sin series de trabajo (sin ejercicios, sin series o solo con
    /// calentamiento) no se empieza (`emptyRoutine`). Con Apple Watch, el reloj arranca también; `phoneOnly` solo lo pide
    /// «Solo en el iPhone».
    func start(_ routine: Routine, context: ModelContext, preparedPlan: Planner.Plan? = nil,
               phoneOnly: Bool = false) {
        // El reloj puede haber iniciado otra sesión mientras se revisaba el ajuste.
        if let preparedPlan {
            guard preparedPlan.exercises.contains(where: { $0.workingSetCount > 0 }) else { return }
            if let session, !session.isFinished, !session.isDiscarded {
                presentSession()
                return
            }
        }
        if let open = session {
            if open.isFinished || open.isDiscarded {
                // El Fin quedó atrás sin "Guardar": lo terminado ya está guardado; se liga lo elegido y se suelta.
                finalize(open)
            } else if !open.isFree, open.routineKey == routine.key {
                presentSession()
                return
            } else {
                startConflict = StartConflict(open: open, target: .routine(routine), context: context,
                                              phoneOnly: phoneOnly)
                return
            }
        }
        // Sin ninguna serie de trabajo (los ejercicios se quedaron sin series en el editor, o solo tienen calentamiento) no
        // hay qué entrenar: la sesión abría sin nada que marcar o contaba un día con 0 series (QA; T5-B).
        guard routine.sortedItems.contains(where: { ($0.sets ?? []).contains { $0.kind.isWorking } }) else {
            emptyRoutine = EmptyRoutineNotice(routineKey: routine.key, name: routine.localizedName)
            return
        }
        begin(routine, context: context, preparedPlan: preparedPlan, phoneOnly: phoneOnly)
    }

    /// La respuesta a "Tienes Empuje B en curso".
    func resolve(_ conflict: StartConflict, _ choice: StartConflict.Choice) {
        startConflict = nil
        switch choice {
        case .continueOpen:
            presentSession()
        case .finishAndStart:
            endOpenSession(conflict.open)
            switch conflict.target {
            case .routine(let routine): start(routine, context: conflict.context, phoneOnly: conflict.phoneOnly)
            case .free: startFree(context: conflict.context, phoneOnly: conflict.phoneOnly)
            case .repeating(let workout): repeatSession(workout, context: conflict.context, phoneOnly: conflict.phoneOnly)
            }
        case .cancel:
            break
        }
    }

    /// Termina la sesión abierta como "terminar antes" y la guarda (sin esfuerzo elegido). Sin series, se descarta.
    func endOpenSession(_ model: SessionModel) {
        if model.hasLoggedSets {
            model.finish()
        } else {
            model.discard()
        }
        finalize(model)
    }

    /// "Editar rutina" del aviso de la rutina sin series de trabajo.
    func editEmptyRoutine(_ notice: EmptyRoutineNotice) {
        emptyRoutine = nil
        routineEditor = .edit(notice.routineKey)
    }

    /// Suelta una sesión terminada o descartada: liga lo elegido (`save`) y la deja viva hasta que Salud termine.
    private func finalize(_ model: SessionModel) {
        if model.isFinished { model.save() }
        if session === model { close() }
        retiring.append(model)
        Task { [weak self] in
            await model.healthTask?.value
            self?.retiring.removeAll { $0 === model }
        }
    }

    private func begin(_ routine: Routine, context: ModelContext, preparedPlan: Planner.Plan?, phoneOnly: Bool) {
        let model = SessionModel(routine: routine, context: context, clock: clock, preparedPlan: preparedPlan)
        prepare(model, phoneOnly: phoneOnly)
        session = model
        presentCover()
    }

    /// El aviso del fin del descanso de cada sesión nueva (las pruebas ponen uno que anota).
    var makeRestAlert: () -> RestAlertSink? = { RestAlerts.makeSink() }

    /// Lo que toda sesión nueva necesita, entre por donde entre (una rutina, la libre, Repetir): la Live Activity, el aviso
    /// del descanso y el reloj. Antes la libre y Repetir no programaban el aviso y Repetir no despertaba al reloj (QA).
    func prepare(_ model: SessionModel, phoneOnly: Bool = false) {
        if phoneOnly { model.keepOnlyInCenit() }
        model.activity = LiveActivitySink()
        model.restAlert = makeRestAlert()
        model.startActivity()
        WatchLink.shared.sessionStarted(model)
        #if DEBUG
        if HealthPulseSeeder.isEnabled { HealthPulseSeeder.shared.start(for: model) }
        #endif
    }

    /// La sesión que el reloj llevaba solo se vuelve la abierta del iPhone (con la mini barra, sin abrir la cubierta).
    func adoptFromWatch(_ model: SessionModel) {
        model.activity = LiveActivitySink()
        model.restAlert = makeRestAlert()
        model.resumeActivity()
        WatchLink.shared.sessionStarted(model, wakesWatch: false)
        session = model
    }

    /// El iPhone abrió una sesión sin ninguna serie mientras el reloj ya entrenaba solo: se suelta sin avisarle al reloj (su
    /// entrenamiento sigue y se vuelve la sesión del iPhone).
    func dropEmptySession(_ model: SessionModel) {
        guard session === model, !model.hasLoggedSets else { return }
        model.watch = nil
        model.discard()
        close()
    }

    /// Antes de empezar otra por Libre o Repetir: si la abierta ya terminó (su Fin quedó atrás sin "Guardar") o se descartó,
    /// se suelta y se puede empezar. Devuelve si sigue abierta una sesión de verdad (entonces se abre esa). Libre y Repetir
    /// con otra sesión abierta preguntan como Empezar (`StartConflictSheet`) en lugar de abrir la abierta sin decir nada.
    /// Devuelve si preguntó.
    func asksBeforeStarting(_ target: StartConflict.Target, context: ModelContext,
                            phoneOnly: Bool = false) -> Bool {
        guard settlesFinishedSession(), let open = session else { return false }
        if case .repeating(let workout) = target, !open.isFree, open.routineKey == workout.routineKey {
            presentSession()
            return true
        }
        startConflict = StartConflict(open: open, target: target, context: context,
                                      phoneOnly: phoneOnly)
        return true
    }

    func settlesFinishedSession() -> Bool {
        guard let open = session else { return false }
        if open.isFinished || open.isDiscarded {
            finalize(open)
            return false
        }
        return true
    }

    /// Abre Tú en su hoja (el avatar).
    func openTu() { showsTu = true }

    /// Abre Tú ya adentro de una pantalla.
    func openTu(at routes: [TuRoute]) {
        tuRoutes = routes
        showsTu = true
    }

    /// Hay algo encima del Inicio.
    var isCovered: Bool {
        showsTu || isSessionPresented || startConflict != nil || emptyRoutine != nil || incomingRoutine != nil || incomingError != nil
            || routineEditor != nil
    }

    /// La cubierta de la sesión no se puede presentar sobre la hoja de Tú: primero se cierra la hoja.
    private func presentCover() {
        if showsTu {
            presentsSessionAfterTu = true
            showsTu = false
        } else {
            isSessionPresented = true
        }
    }

    /// La hoja de Tú se cerró: si una sesión esperaba, ahora sí sale su cubierta.
    func tuDismissed() {
        guard presentsSessionAfterTu else { return }
        presentsSessionAfterTu = false
        if session != nil { isSessionPresented = true }
    }

    func adopt(_ model: SessionModel, presented: Bool) {
        session = model
        isSessionPresented = presented
    }

    /// "Continuar" o tocar la mini barra.
    func presentSession() {
        guard session != nil else { return }
        presentCover()
    }

    /// Cerrar la cubierta a medias: la sesión sigue y aparece la mini barra.
    func minimize() { isSessionPresented = false }

    /// Guardar o descartar: la sesión se cierra.
    func close() {
        isSessionPresented = false
        session = nil
    }

    func tick() {
        // Solo cambia `now` al cambiar el minuto: todo lo que lo lee (Entrenar, Biblioteca, Tu progreso, Tú) trabaja por
        // día, y publicarlo cada segundo recalculaba las pestañas cada segundo (el tirón en la salida del logo).
        // El reloj de la sesión va aparte (`session.tick()`).
        let next = clock.now
        if !Calendar.current.isDate(next, equalTo: now, toGranularity: .minute) { now = next }
        session?.tick()
    }

    /// Al abrir la app: retoma la sesión sin terminar más reciente, aunque haya empezado ayer (cruzó la medianoche), si su
    /// última serie fue hace menos de 12 horas (`OpenWorkouts`); queda con la mini barra. Las más viejas se cierran
    /// guardando lo hecho y las vacías se borran.
    func restoreOpenSession(context: ModelContext) {
        guard session == nil, let workout = OpenWorkouts.sweep(in: context, now: now),
              let model = SessionModel(resuming: workout, context: context, clock: clock) else { return }
        model.activity = LiveActivitySink()
        model.restAlert = makeRestAlert()
        model.resumeActivity()
        // Al retomar no se despierta al reloj (abriría un entrenamiento desde la mitad); si ya mide, se reconecta solo.
        WatchLink.shared.sessionStarted(model, wakesWatch: false)
        session = model
        // Si la última serie fue hace menos de 2 horas, se abre la sesión directo en la placa con "Seguimos · …".
        if now.timeIntervalSince(model.lastActivity) < SessionModel.resumeWindow, !model.isFinished {
            model.showResume()
            presentCover()
        }
    }

    /// Después de un cambio en la sesión hecho fuera de la cubierta (mini barra, Live Activity, reloj): si terminó, se
    /// presenta el Fin en cuanto la app está al frente, para elegir el esfuerzo y guardar; si se descartó, se suelta.
    func settleSession(isActive: Bool) {
        guard let session else { return }
        if session.isDiscarded {
            close()
        } else if session.isFinished, isActive, !isSessionPresented {
            isSessionPresented = true
        }
    }

    /// "Borrar todos mis datos": primero se cierra la sesión abierta (sin guardar), su Live Activity, el aviso del descanso
    /// y lo que estaba pendiente de preguntar; después se borra todo y la app vuelve a la bienvenida.
    func eraseAllData(context: ModelContext, defaults: UserDefaults = .standard) throws {
        if let session {
            session.discard()
            close()
        }
        endEverythingLive()
        try DataReset.eraseAll(in: context, defaults: defaults)
        RecorridoModel.forget(defaults)
        walkthroughHandoff = nil
        landing = nil
        isBuiltAhead = false
        homeParts = HoyPart.all
        // También la copia de Claude y ChatGPT.
        AssistantServices.disconnectEverything()
        assistantRequest = nil
        entrenarRoute = nil
        tab = .entrenar
        showsTu = false
        welcomeRequested = true
    }

    /// Restaurar un respaldo: como borrar todo, pero la sesión abierta se suelta **sin** tocar el almacén (si la
    /// restauración falla, todo queda como estaba y la sesión se retoma). Después se retoma la sesión en curso del respaldo,
    /// si la trae, y la app queda en Entrenar.
    func restoreBackup(_ backup: CenitBackup, context: ModelContext, defaults: UserDefaults = .standard,
                       save: (ModelContext) throws -> Void = { try $0.save() }) throws {
        if let session {
            session.release()
            close()
        }
        endEverythingLive()
        do {
            try BackupRestore.apply(backup, to: context, save: save)
            LightWeek.replaceAll(backup.lightWeeks ?? [], defaults: defaults)
            AcceptedLoad.removeAll(defaults)
        } catch {
            restoreOpenSession(context: context)
            throw error
        }
        RecorridoModel.forget(defaults)
        LibraryCatalog.ensure(in: context)
        // Lo de Ajustes ya viene en el respaldo: no hay nada de la bienvenida que copiar.
        defaults.set(true, forKey: ReminderMigration.doneKey)
        WeightDisplay.publish(AppSettings.current(in: context).massUnit)
        GymStore.publish(context: context)
        if !isClockFrozen { Task { [now] in await Reminder.refresh(in: context, now: now) } }
        entrenarRoute = nil
        tab = .entrenar
        showsTu = false
        welcomeRequested = false
        restoreOpenSession(context: context)
    }

    /// De dónde sigue el Inicio si vienes del recorrido. Se lee una sola vez, y solo sirve en la pantalla en que se midió.
    func takeWalkthroughHandoff(screen: CGSize) -> RecorridoHandoff? {
        defer { walkthroughHandoff = nil }
        return walkthroughHandoff.flatMap { $0.fits(screen) ? $0 : nil }
    }

    /// Lo que sigue vivo fuera de la app: la Live Activity (también una sin sesión), el aviso del descanso y lo que
    /// estaba pendiente de preguntar.
    private func endEverythingLive() {
        SystemRestAlerts.cancelAll()
        Task { await LiveActivityController.shared.endAll() }
        startConflict = nil
        emptyRoutine = nil
        routineEditor = nil
    }

    /// `cenit://sesion` (tocar la Live Activity o la isla): abre la sesión abierta.
    /// Un archivo «.cenit»: la rutina que te pasaron, a revisar (CR).
    func open(_ url: URL) {
        cameFromOutside = true
        if url.isFileURL { receive(url); return }
        if let id = AssistantLink.requestID(in: url) { return connectAssistant(id) }
        guard url.scheme == "cenit", url.host() == "sesion" else { return }
        if url.path() == "/peso" { chooseWeightFromActivity(); return }
        presentSession()
    }

    /// «cenit://conectar»: la página de Claude o ChatGPT abierta en este iPhone. Solo enseña la solicitud; conectar pide
    /// comparar el código, tocar Conectar y Face ID.
    private func connectAssistant(_ id: String) {
        guard AssistantServices.link.isAvailable else { return }
        minimize()
        showsTu = false
        assistantRequest = AssistantRequestID(id: id)
    }

    /// La sesión abierta se baja a su mini barra: no se pierde, y la revisión no queda escondida detrás.
    private func receive(_ url: URL) {
        do {
            let routine = try IncomingRoutine.read(url)
            minimize()
            showsTu = false
            incomingRoutine = routine
        } catch {
            incomingError = error
        }
    }

    /// "Elige el peso" en la Live Activity o la isla (`cenit://sesion/peso` o `CenitChooseWeightIntent`): la serie que toca
    /// no tiene peso, así que "Hecha" no la marca; se abre la sesión en esa serie con el teclado del peso.
    func chooseWeightFromActivity() {
        guard session != nil else { return }
        presentSession()
        session?.openWeightKeypad()
    }
}

/// "Tienes Empuje B en curso": la sesión abierta y la rutina que se quiso empezar.
/// "Tienes Empuje B en curso": seguir con la abierta, terminarla (o descartarla si no tiene series) y empezar la nueva, o
/// dejar todo como estaba.
struct StartConflictSheet: View {
    let conflict: StartConflict
    var onChoice: (StartConflict.Choice) -> Void

    var body: some View {
        CenitSheetScreen(Text("Tienes \(conflict.openName) en curso"),
                         subtitle: conflict.discardsOpen ? Text("\(conflict.openName) no tiene series registradas: se descarta.")
                             : Text("Lo que hiciste en \(conflict.openName) se guarda como terminado antes.")) {
            Text(conflict.openDetail)
                .cenitText(.supporting, numeric: true)
                .fixedSize(horizontal: false, vertical: true)
        } footer: {
            CapsuleButton(.primary, fullWidth: true) { onChoice(.continueOpen) } label: {
                Text("Continuar \(conflict.openName)")
            }
            if conflict.discardsOpen {
                CapsuleButton(.destructive, fullWidth: true) { onChoice(.finishAndStart) } label: {
                    Text("Descartar y empezar \(conflict.newName)")
                }
            } else {
                CapsuleButton(.secondary, fullWidth: true) { onChoice(.finishAndStart) } label: {
                    Text("Terminar y empezar \(conflict.newName)")
                }
            }
            CapsuleButton(.secondary, fullWidth: true) { onChoice(.cancel) } label: { Text("Dejar todo como está") }
        }
    }
}

struct StartConflict: Identifiable {
    enum Choice { case continueOpen, finishAndStart, cancel }
    /// Lo que se quiso empezar: una rutina, una sesión libre o repetir una pasada.
    enum Target {
        case routine(Routine)
        case free
        case repeating(Workout)
    }

    let id = UUID()
    let open: SessionModel
    let target: Target
    let context: ModelContext
    var phoneOnly = false

    @MainActor var openName: String { open.session.routineName }
    @MainActor var openDetail: String {
        let date = open.session.startedAt.formatted(date: .abbreviated, time: .shortened)
        let done = open.session.logs.count
        let count = done == 1 ? String(localized: "Una serie registrada") : String(localized: "\(done) series registradas")
        let line = String(localized: "Inicio \(date) · \(count)")
        guard open.session.inProgress != nil else { return line }
        return line + " · " + String(localized: "Serie en curso")
    }

    @MainActor var newName: String {
        switch target {
        case .routine(let routine): routine.localizedName
        case .free: String(localized: "Sesión libre")
        case .repeating(let workout): workout.routineName
        }
    }
    /// La abierta no tiene series: "Terminar" la descarta.
    @MainActor var discardsOpen: Bool { !open.hasLoggedSets }
}

/// "Empezar" una rutina sin ejercicios.
struct EmptyRoutineNotice: Identifiable, Hashable {
    var id: String { routineKey }
    let routineKey: String
    let name: String
}
