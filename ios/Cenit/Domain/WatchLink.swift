import Foundation
import os
import HealthKit
import SwiftData
import WatchConnectivity
import CenitCore
import CenitMotion
import CenitTools

let watchLog = Logger(subsystem: "com.cenit.app", category: "Reloj")

/// Lo que la sesión le cuenta al reloj (lo implementa `WatchLink`; las pruebas, uno falso).
@MainActor
protocol WatchSessionSink: AnyObject {
    /// El estado nuevo de la sesión (la serie que toca, el descanso, el fin).
    func publish(_ state: WatchSessionState)
    /// "Guardar" (true) o "Descartar" (false): el reloj guarda su entrenamiento en Salud o lo tira. Dice de qué
    /// entrenamiento es y a qué hora fue el Fin (m4).
    func end(saved: Bool, workout: WatchWorkoutID, endedAt: Date?)
}

// MARK: - El enlace

/// El iPhone frente al Apple Watch.
///
/// - El reloj abre la `HKWorkoutSession` de fuerza y la refleja en el iPhone (`startMirroringToCompanionDevice`). Aquí
///   llega por `workoutSessionMirroringStartHandler` (el sistema abre la app en segundo plano si hace falta).
/// - Por esa sesión viajan los mensajes (`WatchMessage`, en JSON): el estado de la sesión al reloj y las series que el
///   reloj detecta al iPhone. Su `HKLiveWorkoutBuilder` trae el pulso en vivo (`WatchHeartRateSource`).
/// - Al empezar una sesión en el iPhone se despierta la app del reloj (`startWatchApp`), que abre su entrenamiento.
/// - WatchConnectivity baja al reloj la rutina de hoy y la siguiente (`WatchPlan`, contexto de la app) para que entrene
///   sin iPhone, y trae lo que el reloj hizo sin iPhone (`WatchOfflineItem`, `transferUserInfo`), que se aplica sin
///   duplicar (`WatchOfflineImporter`). También trae las grabaciones de movimiento del modo Debug a Documentos.
@MainActor
final class WatchLink: NSObject, WatchSessionSink {
    static let shared = WatchLink()

    let pulses = WatchPulseBuffer()
    private(set) lazy var receiver: WatchSetReceiver = {
        let receiver = WatchSetReceiver(session: { [weak self] in
            guard let session = self?.app?.session, !session.recordsOnlyInCenit else { return nil }
            return session
        },
                                        startToday: { [weak self] in self?.startToday($0) },
                                        reply: { [weak self] in self?.send($0) }, defaults: .standard)
        receiver.consumePendingStart = { [weak self] in self?.consumePendingStart() ?? false }
        receiver.adopt = { [weak self] in self?.adopt($0) }
        receiver.pulses = pulses
        receiver.wasDiscarded = { WatchDiscards.contains($0) }
        receiver.endedAt = { id in
            guard let context = CenitAgents.container?.mainContext else { return nil }
            return WatchOfflineImporter.endedAt(id, context: context)
        }
        receiver.settleFinished = { [weak self] in _ = self?.app?.settlesFinishedSession() }
        receiver.dropEmpty = { [weak self] model in self?.app?.dropEmptySession(model) }
        return receiver
    }()
    /// El orden de lo que llega de la cola del reloj.
    let order = WatchItemOrder(defaults: .standard)
    /// m5: los mensajes al reloj salen en orden.
    private var sendChain: Task<Void, Never>?
    /// Hoy pidió abrir la app del reloj (`openWatchApp`) y todavía no llega su entrenamiento.
    private var pendingStart = false
    private var pendingExpiry: Task<Void, Never>?
    private weak var app: AppModel?
    private var healthStore: HKHealthStore?
    private var mirrored: HKWorkoutSession?
    /// Lo último que el reloj debe saber y si hay que insistir porque no llegó.
    private var delivery = WatchStateDelivery()
    private var retryTask: Task<Void, Never>?
    private var isActive = false
    /// La última vez que se despertó al reloj porque el espejo dejó de servir.
    private var lastWake: Date?
    /// La llamada al reloj de «Empezar», hasta que contesta o se dice qué pasó (`WatchLaunch`).
    private var launch: Task<Void, Never>?
    private var launchRefused = false
    /// La última vez que el reloj habló en vivo (no por la cola del sistema, que puede traer algo viejo).
    private var lastHeardLive: Date?

    /// Al abrir la app (solo con Salud de verdad: las demos y las pruebas no tocan el reloj).
    func activate(app: AppModel) {
        guard !isActive, HKHealthStore.isHealthDataAvailable() else { return }
        isActive = true
        self.app = app
        let store = HKHealthStore()
        healthStore = store
        // El delegado se pone aquí mismo, antes de saltar al hilo principal: lo que el reloj mande en ese instante (su
        // primer «¿qué toca?») se perdía con «the session delegate is not setup».
        let link = self
        store.workoutSessionMirroringStartHandler = { session in
            session.delegate = link
            session.associatedWorkoutBuilder().delegate = link
            Task { @MainActor in WatchLink.shared.attach(session) }
        }
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    /// Hay un reloj emparejado con Cénit instalado. Antes de activar WatchConnectivity, no se sabe: false.
    nonisolated static var isWatchAvailable: Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        return session.activationState == .activated && session.isPaired && session.isWatchAppInstalled
    }

    /// Hay un Apple Watch emparejado (con o sin Cénit). Antes de activar WatchConnectivity, no se sabe: false.
    nonisolated static var isWatchPaired: Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        return session.activationState == .activated && session.isPaired
    }

    /// Una sesión empezó en el iPhone: el reloj la sigue. `wakesWatch`: despierta la app del reloj (al empezar); al retomar
    /// una sesión a media rutina no: el reloj abriría un entrenamiento desde la mitad y Salud quedaría doble.
    func sessionStarted(_ model: SessionModel, wakesWatch: Bool = true) {
        guard isActive, !model.recordsOnlyInCenit, let healthStore else { return }
        model.watch = self
        // Reloj espejo: una sesión reflejada que ya terminó (el aviso de fin no llegó) no cuenta como reloj conectado; si
        // contara, no se despertaría el reloj y se quedaría en «Conectando con tu iPhone».
        if let old = mirrored, Self.isOver(old.state) { detach(old) }
        if mirrored != nil { model.watchLink = model.watchLink.after(.mirrored) }
        pulses.reset()
        delivery.reset()
        publish(model.watchState)
        launch?.cancel()
        guard wakesWatch else {
            askForMirror()
            return
        }
        guard mirrored == nil else { return }
        callWatch(for: model, with: healthStore)
    }

    /// «Reintentar» en la sesión: vuelve a llamar al reloj (el estado pasa a «llamando»).
    func retryWatch(_ model: SessionModel) {
        guard isActive, !model.recordsOnlyInCenit, mirrored == nil, let healthStore else { return }
        callWatch(for: model, with: healthStore)
    }

    /// Llama al reloj y sigue la llamada hasta saber qué pasó. El entrenamiento ya corre en el iPhone: nada de esto lo
    /// detiene. Si el enlace con el reloj todavía no despierta (Empezar recién abierta la app), se espera; antes se perdía.
    private func callWatch(for model: SessionModel, with healthStore: HKHealthStore) {
        launch?.cancel()
        launchRefused = false
        let start = Date.now
        launch = Task { [weak self, weak model] in
            var wasCalled = false
            while !Task.isCancelled {
                guard let self, let model, !model.isFinished, !model.isDiscarded, model.watch === self else { return }
                let wc = WCSession.isSupported() ? WCSession.default : nil
                let facts = WatchLaunch.Facts(linkIsReady: wc?.activationState == .activated, isPaired: wc?.isPaired == true,
                                              isInstalled: wc?.isWatchAppInstalled == true, wasCalled: wasCalled,
                                              wasRefused: self.launchRefused,
                                              hasAnswered: self.mirrored != nil || (self.lastHeardLive ?? .distantPast) >= start)
                let step = WatchLaunch.step(facts, elapsed: Date.now.timeIntervalSince(start))
                if let event = step.event { model.watchLink = model.watchLink.after(event) }
                switch step {
                // Sin Cénit en el reloj no se avisa aquí: lo dice Ajustes › Apple Watch.
                case .wait, .answered, .unanswered, .notInstalled, .noWatch: break
                case .wake:
                    wasCalled = true
                    self.lastWake = .now
                    let configuration = HKWorkoutConfiguration()
                    configuration.activityType = .traditionalStrengthTraining
                    configuration.locationType = .indoor
                    healthStore.startWatchApp(with: configuration) { started, error in
                        if let error { watchLog.error("No se pudo abrir la app del reloj: \(error.localizedDescription, privacy: .public)") }
                        if !started { Task { @MainActor in WatchLink.shared.launchRefused = true } }
                    }
                }
                if step.isFinal { return }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// Hoy → Empezar ya → Reloj: despierta la app del reloj (`startWatchApp`); al llegar su entrenamiento se abre la rutina
    /// de hoy. Sin un reloj con Cénit (o en las demos y las pruebas) devuelve false y Hoy dice cómo empezar desde el reloj.
    @discardableResult
    func openWatchApp() -> Bool {
        guard isActive, let healthStore, Self.isWatchAvailable else { return false }
        pendingStart = true
        // Si el reloj no pide su estado en un minuto, el pedido caduca: un reconectar después no abre la rutina solo.
        pendingExpiry?.cancel()
        pendingExpiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(WatchLaunch.patience))
            guard !Task.isCancelled else { return }
            // No contestó: Hoy explica cómo empezar, en vez de quedarse callado.
            self?.explainUnansweredStart()
            try? await Task.sleep(for: .seconds(60 - WatchLaunch.patience))
            guard !Task.isCancelled else { return }
            self?.pendingStart = false
        }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        healthStore.startWatchApp(with: configuration) { started, error in
            if let error { watchLog.error("No se pudo abrir la app del reloj: \(error.localizedDescription, privacy: .public)") }
            if !started {
                Task { @MainActor in
                    WatchLink.shared.explainUnansweredStart()
                    WatchLink.shared.pendingStart = false
                    WatchLink.shared.pendingExpiry?.cancel()
                }
            }
        }
        return true
    }

    /// El botón del reloj de Hoy no obtuvo respuesta. Si ya hay una sesión abierta, no se interrumpe.
    private func explainUnansweredStart() {
        guard pendingStart, mirrored == nil, let app, app.session == nil else { return }
        app.watchStartUnanswered = true
    }

    /// Con una sesión abierta y sin espejo que sirva, le pide al reloj que lo arme otra vez. Nunca abre Cénit allá: si otra
    /// app tomó el entrenamiento (una caminata en Entreno), abrirlo se lo quitaría. Una vez cada 30 s como mucho.
    private func askForMirror(now: Date = .now) {
        guard isActive, mirrored == nil, Self.isWatchAvailable, let model = app?.session, !model.recordsOnlyInCenit, !model.isFinished,
              !model.isDiscarded, model.watchLink != .stopped else { return }
        if let last = lastWake, now.timeIntervalSince(last) < 30 { return }
        guard let data = try? WatchMessage.mirrorRequested(workout: model.watchWorkoutID).encoded() else { return }
        lastWake = now
        if WCSession.default.isReachable {
            WCSession.default.sendMessageData(data, replyHandler: nil) { @Sendable _ in
                WCSession.default.transferUserInfo([WatchMessage.userInfoKey: data])
            }
        } else {
            WCSession.default.transferUserInfo([WatchMessage.userInfoKey: data])
        }
    }

    /// «Volver a medir», tocado en el iPhone: la única forma de abrir Cénit en el reloj a media sesión. Si estás en otro
    /// entrenamiento, lo termina: por eso solo pasa si lo pides.
    func measureAgain(_ model: SessionModel) {
        guard isActive, let healthStore, Self.isWatchAvailable, model.watchLink == .stopped, !model.recordsOnlyInCenit, !model.isFinished
        else { return }
        model.watchLink = model.watchLink.after(.reopened)
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        healthStore.startWatchApp(with: configuration) { started, error in
            if let error { watchLog.error("No se pudo abrir la app del reloj: \(error.localizedDescription, privacy: .public)") }
            if !started { Task { @MainActor in if model.watchLink == .opening { model.watchLink = model.watchLink.after(.gaveUp) } } }
        }
        // Si no contesta, el botón vuelve.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(20))
            if model.watchLink == .opening { model.watchLink = model.watchLink.after(.gaveUp) }
        }
    }

    /// Con la sesión del reloj terminada ya no hay quien mida; con ella viva, solo se cortó la conexión.
    nonisolated static func linkAfterLosing(_ state: HKWorkoutSessionState) -> WatchLinkStatus { isOver(state) ? .stopped : .alone }

    /// La sesión reflejada ya no sirve para hablar con el reloj.
    nonisolated static func isOver(_ state: HKWorkoutSessionState) -> Bool { state == .ended || state == .stopped }

    private func consumePendingStart() -> Bool {
        defer { pendingStart = false }
        return pendingStart
    }

    // MARK: WatchSessionSink

    func publish(_ state: WatchSessionState) {
        guard delivery.publish(state) else { return }
        send(.state(state))
    }

    func end(saved: Bool, workout: WatchWorkoutID, endedAt: Date?) {
        let message = WatchMessage.sessionEnded(saved: saved, workout: workout, endedAt: endedAt)
        if !saved { WatchDiscards.add(workout) }
        send(message)
        // También por la cola del sistema, que llega aunque el reloj esté lejos ahora (el reloj solo cierra ese
        // entrenamiento: uno tardío no toca el siguiente).
        if isActive, Self.isWatchAvailable, let data = try? message.encoded() {
            WCSession.default.transferUserInfo([WatchMessage.userInfoKey: data])
        }
        delivery.reset()
        retryTask?.cancel()
        // La progresión cambió: la rutina que baja al reloj también.
        sendPlan()
    }

    // MARK: La rutina que baja al reloj

    /// Manda al reloj la rutina de hoy y la siguiente, y todas tus rutinas (el sistema guarda solo lo último y lo entrega
    /// aunque el reloj esté lejos o la app cerrada).
    func sendPlan(now: Date = .now) {
        // WG: el widget de hoy cambia con lo mismo, haya o no reloj.
        if let context = CenitAgents.container?.mainContext { TodayWidgetWriter.refresh(context: context, now: now) }
        guard isActive, Self.isWatchAvailable, let container = CenitAgents.container else { return }
        // Con años de historial, al abrir la app se lee en segundo plano: el plan baja en cuanto termina.
        if WorkoutDigest.isWarming {
            Task { await WorkoutDigest.warm(container); sendPlan() }
            return
        }
        let context = container.mainContext
        let cards = WatchExerciseCards(context: context, history: TrainingHistory(context: context, before: now), now: now)
        let plan = WatchPlanBuilder.plan(context: context, now: now, cards: cards)
        let catalog = WatchPlanBuilder.catalog(context: context, now: now, cards: cards)
        do {
            let data = try WatchPlanBuilder.payload(plan: plan, catalog: catalog)
            var payload: [String: Any] = [WatchPlan.contextKey: data.plan, WatchOfflineItem.requestReceiptKey: true]
            // Todas tus rutinas, para elegir cualquiera en el reloj (comprimidas; un reloj de antes no las lee).
            if let catalog = data.catalog {
                payload[WatchRoutineCatalog.contextKey] = catalog
            }
            try WCSession.default.updateApplicationContext(payload)
        } catch {
            watchLog.error("No bajó la rutina al reloj: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Lo que el reloj hizo sin iPhone. Si es de la sesión abierta (el reloj siguió con su copia al perder la conexión), va
    /// a esa sesión; si no, al historial sin duplicar.
    func receiveOffline(_ item: WatchOfflineItem, requestsReceipt: Bool) {
        guard let context = CenitAgents.container?.mainContext else { return }
        var savedFinish = false
        let closedHere = WatchOfflineImporter.alreadyClosed(item, context: context)
        let confirmed = order.receive(item, closedHere: closedHere) {
            if let model = app?.session, !model.recordsOnlyInCenit, model.owns(item), !model.isFinished {
                let failures = SaveProblems.current.totalFailures
                if !model.applyFromWatch(item) {
                    // Un conflicto resuelto a favor del teléfono o una baja ya aplicada también son definitivos.
                    switch item.kind {
                    case .set(let log, _): guard model.session.receivedLog(log) != nil else { return false }
                    case .removed(let ref):
                        let left = if item.removedLog != nil { item.undoneLog(in: model.session) } else { model.session.log(ref) }
                        guard left == nil else { return false }
                    case .discarded: break
                    // Terminar en el reloj sin ninguna serie no cierra la del iPhone, y no hay nada más que esperar.
                    case .finished(let snapshot): guard snapshot.logs.isEmpty else { return false }
                    }
                }
                let saved = failures == SaveProblems.current.totalFailures && context.saveOrReport()
                if case .finished = item.kind { savedFinish = saved && model.isFinished }
                return saved
            }
            let outcome = WatchOfflineImporter.apply(item, context: context)
            // Con esa sesión todavía en su Fin, el esfuerzo del reloj también se ve ahí (y su «Guardar» no lo borra).
            if outcome != .failed, let level = item.effort.flatMap(EffortLevel.init(rawValue:)), let model = app?.session,
               model.owns(item), model.isFinished { model.takeWatchEffort(level) }
            // Una serie que llega mientras ves el Fin: «Seguir entrenando» parte de la sesión que ya la tiene.
            if outcome == .inserted || outcome == .updated, let model = app?.session, model.owns(item) { model.takeLateSets() }
            savedFinish = outcome == .finished
            if outcome == .finished || outcome == .discarded { sendPlan() }
            return outcome != .failed
        }
        if confirmed, requestsReceipt, WCSession.default.activationState == .activated {
            savedFinish = savedFinish || order.persistedFinish(item, context: context)
            WCSession.default.transferUserInfo([WatchOfflineItem.receiptKey: item.id.uuidString, WatchOfflineItem.savedFinishKey: savedFinish])
        }
    }

    // MARK: Privado

    /// La rutina que enseñaba el reloj; si ya no existe, la de hoy. Nil si no se pudo abrir ninguna. La clave vacía es
    /// «Libre»: una sesión sin rutina.
    private func startToday(_ routineKey: String?) -> SessionModel? {
        if let session = app?.session, session.recordsOnlyInCenit, !session.isFinished, !session.isDiscarded { return nil }
        if routineKey == WatchSetDisplay.freeRoutineKey {
            guard let app, let context = CenitAgents.container?.mainContext else { return nil }
            _ = app.settlesFinishedSession()
            if app.session == nil { app.startFree(context: context) }
        } else {
            guard let toolbox = CenitAgents.toolbox(actor: .user) else { return nil }
            let opened = routineKey.flatMap { try? toolbox.empezarSesion(EmpezarSesionInput(rutina: $0)) }
            if opened == nil { _ = try? toolbox.empezarSesion(EmpezarSesionInput()) }
        }
        guard let model = app?.session, !model.isFinished, !model.isDiscarded else { return nil }
        model.watch = self
        model.watchRecords = mirrored != nil
        model.watchLink = mirrored != nil ? .connected : .none
        return model
    }

    /// El reloj empezó sin iPhone y el iPhone volvió: lo que el reloj lleva se vuelve la sesión abierta del iPhone (con sus
    /// series en el historial y el mismo inicio, así lo que siga llegando de la cola cae ahí sin duplicar).
    private func adopt(_ workout: OfflineWorkout) -> SessionModel? {
        guard let app, let context = CenitAgents.container?.mainContext else { return nil }
        if let session = app.session, session.recordsOnlyInCenit, !session.isFinished, !session.isDiscarded { return nil }
        let record: Workout
        do { record = try WatchOfflineImporter.adopt(workout, context: context) }
        catch {
            SaveProblems.current.report(error, target: nil, origin: #function)
            return nil
        }
        guard let model = SessionModel(resuming: record, context: context, clock: app.clock) else { return nil }
        app.adoptFromWatch(model)
        model.watchRecords = mirrored != nil
        model.watchLink = mirrored != nil ? .connected : .none
        watchLog.info("El iPhone tomó la sesión que el reloj llevaba solo")
        return model
    }

    private func attach(_ session: HKWorkoutSession) {
        watchLog.info("Sesión reflejada del reloj: llegó (estado \(session.state.rawValue, privacy: .public))")
        guard app?.session?.recordsOnlyInCenit != true else { return }
        mirrored = session
        attachedAt = .now
        session.delegate = self
        let builder = session.associatedWorkoutBuilder()
        builder.delegate = self
        // Si la sesión ya estaba abierta, el reloj la sigue; si no, espera a que el reloj diga si empezó solo.
        app?.session?.watch = self
        // El entrenamiento de Salud es el del reloj; el iPhone no guarda otro.
        if let model = app?.session, !model.isFinished { model.watchRecords = true; model.watchLink = model.watchLink.after(.mirrored) }
        if let state = app?.session?.watchState { delivery.reset(); publish(state) }
    }

    private func send(_ message: WatchMessage) {
        let data: Data
        let state: WatchSessionState? = if case .state(let state) = message { state } else { nil }
        do { data = try message.stamped(at: .now).encoded() } catch {
            // Antes se callaba: el reloj se quedaba en «Conectando» sin que nadie supiera por qué.
            watchLog.error("No se pudo armar el mensaje al reloj: \(String(describing: error), privacy: .public)")
            #if DEBUG
            WatchSelfTest.trace("NO SE ARMÓ \(String(describing: message).prefix(40)): \(error)")
            #endif
            return
        }
        guard let mirrored else {
            // Sin la sesión reflejada, por WatchConnectivity si el reloj está al alcance.
            if !sendDirect(data, state: state) { notDelivered(state) }
            return
        }
        // m5: en orden, uno detrás de otro.
        let previous = sendChain
        sendChain = Task {
            await previous?.value
            do { try await mirrored.sendToRemoteWorkoutSession(data: data) } catch {
                watchLog.error("No llegó al reloj: \(error.localizedDescription, privacy: .public)")
                #if DEBUG
                WatchSelfTest.trace("✗ espejo (\(data.count) bytes): \(error)")
                #endif
                // Si el estado no llegó, se vuelve a mandar. Uno que ya no es el último no se manda por otro camino:
                // llegaría después del nuevo y el reloj se quedaría con lo viejo.
                if state.map(self.delivery.isCurrent) ?? true, !self.sendDirect(data, state: state) { self.notDelivered(state) }
                // Esa copia del espejo ya no sirve (la app del iPhone se cerró y al volver el sistema le dio una que no
                // habla: «Session client is not set up»). Se suelta y se le pide al reloj que arme otra.
                if self.mirrored === mirrored {
                    self.detach(mirrored)
                    self.askForMirror()
                }
            }
        }
    }

    /// El mensaje por WatchConnectivity (`sendMessageData`), el respaldo cuando se cayó la sesión reflejada.
    private func sendDirect(_ data: Data, state: WatchSessionState?) -> Bool {
        guard isActive, WCSession.default.isReachable else { return false }
        // `@Sendable`: el sistema avisa en su propia cola; sin eso Swift cierra la app justo cuando se va la conexión.
        WCSession.default.sendMessageData(data, replyHandler: nil) { @Sendable error in
            watchLog.error("Tampoco por WatchConnectivity: \(error.localizedDescription, privacy: .public)")
            let text = error.localizedDescription
            Task { @MainActor in
                WatchLink.shared.notDelivered(state)
                #if DEBUG
                WatchSelfTest.trace("✗ directo: \(text)")
                #endif
            }
        }
        return true
    }

    /// Ese estado no llegó: se insiste aunque nada cambie. En el descanso nada cambia, y el reloj se quedaba en la serie.
    private func notDelivered(_ state: WatchSessionState?) {
        guard let state, let wait = delivery.failed(state) else { return }
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            self?.sendPending()
        }
    }

    /// Lo que quedó sin llegar, si la sesión sigue siendo del reloj.
    private func sendPending() {
        guard let model = app?.session, model.watch === self, !model.recordsOnlyInCenit, let state = delivery.retry() else { return }
        send(.state(state))
    }

    /// La última vez que llegó algo del reloj (la prueba `-cenitPruebaReloj` lo usa para saber que el reloj contestó de verdad).
    private(set) var lastHeard: Date?

    #if DEBUG
    /// Para las pruebas: lo que llega del reloj, con esta app, como si acabara de abrirse.
    func hear(_ messages: [WatchMessage], app: AppModel) throws {
        let (before, taken, measured) = (self.app, takenAt, measuredAt)
        defer { (self.app, takenAt, measuredAt) = (before, taken, measured) }
        (self.app, takenAt, measuredAt) = (app, nil, nil)
        receive(try messages.map { try $0.encoded() })
    }
    #endif

    private func receive(_ data: [Data], live: Bool = true) {
        lastHeard = .now
        if live {
            lastHeardLive = .now
            if let model = app?.session { model.watchLink = model.watchLink.after(.heard) }
        }
        for item in data {
            do {
                let message = try WatchMessage.decode(item)
                if case .healthTaken(let workout, let date) = message { watchTaken(workout, at: date) }
                if case .heartRate(_, let date) = message { watchMeasures(at: date) }
                if case .healthBack(let workout, let date) = message, app?.session?.owns(workout) == true {
                    measuredAt = max(measuredAt ?? date, date)
                    watchMeasures(at: date)
                }
                let outcome = receiver.handle(message)
                if case .acted(.openExerciseVideo) = outcome, app?.isSessionPresented == false { app?.presentSession() }
                #if DEBUG
                WatchSelfTest.trace("← \(String(describing: message).prefix(40)) → \(outcome)")
                #endif
                watchLog.info("Del reloj: \(String(describing: message).prefix(60), privacy: .public) → \(String(describing: outcome), privacy: .public)")
            } catch {
                watchLog.error("No se entendió un mensaje del reloj (\(item.count) bytes): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func detach(_ session: HKWorkoutSession) {
        guard mirrored === session else { return }
        watchLog.info("Sesión reflejada del reloj: se cerró")
        mirrored = nil
        // A media rutina, el iPhone dice que el reloj sigue solo.
        if let model = app?.session, !model.isFinished, model.watchLink == .connected {
            model.watchLink = model.watchLink.after(Self.linkAfterLosing(session.state) == .stopped ? .ended : .dropped)
            // Desde aquí cuenta el pulso que diga que ya volvió a medir.
            if model.watchLink == .stopped { takenAt = .now }
        }
    }

    /// El reloj avisa que otra app tomó el entrenamiento. Llega por la cola, quizá tarde: si después volvió a medir, no cuenta.
    private func watchTaken(_ workout: WatchWorkoutID, at date: Date) {
        guard let model = app?.session, !model.isFinished, model.owns(workout),
              Self.isStillTaken(at: date, attachedAt: mirrored == nil ? nil : attachedAt),
              Self.isStillTaken(at: date, attachedAt: measuredAt) else { return }
        model.watchLink = model.watchLink.after(.ended)
        takenAt = date
    }

    /// El reloj dice que mide, o llegó pulso de después del corte: el aviso se quita aunque su sesión reflejada no haya llegado.
    private func watchMeasures(at date: Date) {
        guard let model = app?.session, model.watchLink == .stopped || model.watchLink == .opening,
              Self.measuresAgain(since: date, takenAt: takenAt) else { return }
        model.watchLink = model.watchLink.after(mirrored != nil ? .mirrored : .measures)
    }
    nonisolated static func measuresAgain(since date: Date, takenAt: Date?) -> Bool { takenAt.map { date > $0 } ?? false }
    private var takenAt: Date?
    /// Desde cuándo dijo el reloj que mide. Un corte de antes de eso ya no cuenta.
    private var measuredAt: Date?

    nonisolated static func isStillTaken(at date: Date, attachedAt: Date?) -> Bool { attachedAt.map { $0 < date } ?? true }
    private var attachedAt: Date?

    /// Terminó en el reloj, no solo se cortó. Puede avisarse después de haberla soltado; si ya hay otra, no la toca.
    private func mirrorEnded(_ session: HKWorkoutSession) {
        detach(session)
        if mirrored == nil, let model = app?.session, !model.isFinished, model.watchLink == .alone {
            model.watchLink = model.watchLink.after(.ended)
        }
    }

    /// Las grabaciones que llegaron del reloj: se comparten desde Ajustes, en Apple Watch.
    nonisolated static var recordings: MotionRecordingArchive {
        MotionRecordingArchive(folder: URL.documentsDirectory.appending(path: "Movimiento", directoryHint: .isDirectory))
    }

    /// Una grabación del reloj llega a Documentos/Movimiento, por partes y sin armar (`MotionRecordingParts.assemble` la arma
    /// al sacarla: aquí iOS puede tener la app en segundo plano, con poca memoria). Devuelve si quedó guardada: solo entonces el reloj borra la suya.
    @discardableResult
    nonisolated static func store(recording url: URL, name: String) -> Bool {
        do { try recordings.store(url, name: name) } catch {
            watchLog.error("No se guardó la grabación: \(error.localizedDescription, privacy: .public)")
            return false
        }
        return true
    }
}

extension WatchLink: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .ended || toState == .stopped else { return }
        Task { @MainActor in WatchLink.shared.mirrorEnded(workoutSession) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        watchLog.error("Sesión reflejada: \(error.localizedDescription, privacy: .public)")
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
        Task { @MainActor in WatchLink.shared.receive(data) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: (any Error)?) {
        Task { @MainActor in WatchLink.shared.detach(workoutSession) }
    }
}

extension WatchLink: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let type = HKQuantityType(.heartRate)
        guard collectedTypes.contains(type), let statistics = workoutBuilder.statistics(for: type),
              let quantity = statistics.mostRecentQuantity() else { return }
        let bpm = quantity.doubleValue(for: .count().unitDivided(by: .minute()))
        let date = statistics.mostRecentQuantityDateInterval()?.end ?? .now
        Task { @MainActor in
            let link = WatchLink.shared
            link.pulses.append(bpm: bpm, at: date)
            guard let session = link.app?.session, !session.recordsOnlyInCenit else { return }
            session.refreshPulseRest()
        }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}

extension WatchLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: (any Error)?) {
        guard activationState == .activated else { return }
        Task { @MainActor in
            WatchLink.shared.sendPlan()
            // La sesión que se retomó al abrir llegó antes de activar: ahora sí se le puede pedir.
            WatchLink.shared.askForMirror()
        }
    }

    /// El reloj volvió a estar al alcance: lo que no llegó sale ya.
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        Task { @MainActor in WatchLink.shared.sendPending() }
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            WatchLink.shared.sendPlan()
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        // Lo que contesta el reloj de Salud llega por la misma cola.
        if let data = userInfo[WatchMessage.userInfoKey] as? Data {
            Task { @MainActor in WatchLink.shared.receive([data], live: false) }
            return
        }
        guard let item = WatchOfflineItem.from(userInfo: userInfo) else { return }
        let wantsReceipt = userInfo[WatchOfflineItem.requestReceiptKey] as? Bool == true
        Task { @MainActor in WatchLink.shared.receiveOffline(item, requestsReceipt: wantsReceipt) }
    }
    /// Lo que manda el reloj por WatchConnectivity cuando la sesión reflejada no está o falló.
    nonisolated func session(_ session: WCSession, didReceiveMessageData messageData: Data) {
        Task { @MainActor in WatchLink.shared.receive([messageData]) }
    }
    // La respuesta se consume una vez en el actor principal. WCSession acepta la respuesta en cualquier cola.
    private struct VideoReply: @unchecked Sendable {
        let send: (Data) -> Void
    }

    nonisolated func session(_ session: WCSession, didReceiveMessageData messageData: Data,
                             replyHandler: @escaping (Data) -> Void) {
        let reply = VideoReply(send: replyHandler)
        Task { @MainActor in
            let link = WatchLink.shared
            guard let message = try? WatchMessage.decode(messageData),
                  case .action(.openExerciseVideo) = message,
                  let app = link.app, !app.showsTu, app.startConflict == nil, app.routineEditor == nil,
                  case .acted(.openExerciseVideo) = link.receiver.handle(message) else {
                reply.send(Data([0]))
                return
            }
            if !app.isSessionPresented { app.presentSession() }
            reply.send(Data([1]))
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        let name = (file.metadata?["name"] as? String) ?? file.fileURL.lastPathComponent
        guard MotionRecordingOutbox.isRecording(name), Self.store(recording: file.fileURL, name: name) else { return }
        session.transferUserInfo([MotionRecordingOutbox.receiptKey: name])
    }
}

extension WatchLink: WatchHealthChannel {
    var canAskWatch: Bool { isActive && Self.isWatchAvailable }

    /// Por la cola del sistema (llega aunque el reloj esté lejos o la app cerrada).
    func send(_ request: WatchHealthRequest) {
        guard canAskWatch, let data = try? WatchMessage.healthRequest(request).encoded() else { return }
        WCSession.default.transferUserInfo([WatchMessage.userInfoKey: data])
    }
}

/// Lo último que se descartó aquí: si el reloj pregunta por uno de estos (se abrió después, o el aviso no le había llegado), se le
/// dice que terminó en vez de dejarlo sin respuesta.
enum WatchDiscards {
    static let key = "cenit.reloj.descartados"
    static func contains(_ workout: WatchWorkoutID, in defaults: UserDefaults = .standard) -> Bool { list(defaults).contains(workout) }
    static func add(_ workout: WatchWorkoutID, in defaults: UserDefaults = .standard) {
        let kept = (list(defaults).filter { $0 != workout } + [workout]).suffix(10)
        defaults.set(try? WatchJSON.encoder().encode(Array(kept)), forKey: key)
    }
    private static func list(_ defaults: UserDefaults) -> [WatchWorkoutID] {
        defaults.data(forKey: key).flatMap { try? WatchJSON.decoder().decode([WatchWorkoutID].self, from: $0) } ?? []
    }
}
