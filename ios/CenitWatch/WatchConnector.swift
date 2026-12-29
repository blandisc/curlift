import Foundation
import Observation
import HealthKit
import WatchConnectivity
import CenitMotion
import CenitDesign

/// WatchConnectivity en el reloj: la rutina que baja del iPhone y la cola de lo que se hizo sin iPhone.
///
/// - **La rutina** llega como contexto de la app (`WatchPlan.contextKey`): el sistema entrega solo el último, aunque la
///   app estuviera cerrada. Se guarda en un archivo (`WatchFiles.plan`) para tenerla sin iPhone y tras reiniciar.
/// - **La cola** (`WatchOfflineQueue`, `WatchFiles.queue`) sale con `transferUserInfo`: el sistema la manda cuando el
///   iPhone esté cerca, en orden y aunque la app se cierre. Cada elemento sale del archivo cuando el sistema avisa que
///   llegó (`didFinish`); al activar la sesión se reenvía lo que el sistema ya no tenga pendiente.
@MainActor
@Observable
final class WatchConnector: NSObject {
    static let shared = WatchConnector()
    static var language: String { Bundle.main.preferredLocalizations.first ?? "es" }

    private(set) var plan: WatchPlan?
    /// Todas tus rutinas, para elegir cualquiera (con o sin iPhone).
    private(set) var catalog: WatchRoutineCatalog?
    /// Cuántas series faltan por llegar al iPhone ("3 series por mandar").
    private(set) var pendingSets = 0
    /// Solo un acuse de guardado del iPhone puede cerrar este aviso. El transporte no basta.
    private(set) var savedFinishID: UUID?
    private var latestFinishID: UUID?

    func confirmedFinish(_ id: UUID?) -> Bool {
        guard let id else { return false }
        return id == savedFinishID
    }
    /// El iPhone está al alcance ahora mismo (Bluetooth o la misma red).
    private(set) var isPhoneReachable = false

    @ObservationIgnored let queue: WatchOfflineQueue
    @ObservationIgnored private var retry: Task<Void, Never>?
    @ObservationIgnored private let planURL: URL
    @ObservationIgnored private let catalogURL: URL
    @ObservationIgnored private var isActive = false

    init(planURL: URL = WatchFiles.plan, queueURL: URL = WatchFiles.queue, catalogURL: URL = WatchFiles.catalog) {
        self.planURL = planURL
        self.catalogURL = catalogURL
        queue = WatchOfflineQueue(url: queueURL)
        if let data = try? Data(contentsOf: planURL) { plan = try? WatchPlan.decode(data) }
        if let data = try? Data(contentsOf: catalogURL) { catalog = try? WatchRoutineCatalog.decompress(data) }
        super.init()
        discardOutdatedCatalog()
        latestFinishID = queue.items.last { if case .finished = $0.kind { true } else { false } }?.id
        pendingSets = queue.pendingSetCount
    }

    func activate() {
        guard !isActive, WCSession.isSupported() else { return }
        isActive = true
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Las sesiones hechas sin iPhone que llevan más de un día sin llegar. Lee `pendingSets` para que la pantalla se
    /// actualice cuando la cola cambia.
    func sessionsWaiting(now: Date = .now) -> Int {
        _ = pendingSets
        #if DEBUG
        if let demoWaiting { return demoWaiting }
        #endif
        return queue.sessionsWaiting(now: now)
    }

    /// Guarda y manda algo hecho sin iPhone.
    func enqueue(_ item: WatchOfflineItem) {
        if case .finished = item.kind {
            latestFinishID = item.id
            savedFinishID = nil
        }
        remember(item)
        queue.enqueue(item, via: WCSession.isSupported() && isActive ? self : nil)
        pendingSets = queue.pendingSetCount
    }

    // MARK: Lo que llega

    /// El iPhone puede omitir el catálogo si excede el presupuesto. Solo valen rutinas del plan actual o posteriores.
    private func discardOutdatedCatalog() {
        if let plan, let catalog, catalog.createdAt < plan.createdAt { self.catalog = nil }
    }

    func receive(planData data: Data) {
        guard let plan = try? WatchPlan.decode(data) else { return }
        if let current = self.plan, current.createdAt > plan.createdAt { return }
        self.plan = plan
        discardOutdatedCatalog()
        // Lo que aprende el reloj se elige en el iPhone.
        plan.options?.store()
        do {
            try FileManager.default.createDirectory(at: planURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: planURL, options: .atomic)
        } catch {
            watchLog.error("No se guardó la rutina: \(error.localizedDescription, privacy: .public)")
        }
    }

    #if DEBUG
    /// Debug (`WatchDemo`): una rutina de hoy y otra en «Tus rutinas», o ninguna; y cuántas sesiones esperan.
    func loadDemo(plan: WatchPlan?, catalog: WatchRoutineCatalog?, waiting: Int? = nil) {
        self.plan = plan
        self.catalog = catalog
        demoWaiting = waiting
    }
    @ObservationIgnored private var demoWaiting: Int?
    #endif

    /// Todas tus rutinas (comprimidas). Se guarda tal cual llegó.
    func receive(catalogData data: Data) {
        guard let catalog = try? WatchRoutineCatalog.decompress(data) else { return }
        if let plan, catalog.createdAt < plan.createdAt { return }
        if let current = self.catalog, current.createdAt > catalog.createdAt { return }
        self.catalog = catalog
        do {
            try FileManager.default.createDirectory(at: catalogURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: catalogURL, options: .atomic)
        } catch {
            watchLog.error("No se guardaron las rutinas: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// «Tus rutinas»: la de hoy primero (marcada «hoy») y luego las demás.
    func routineRows(now: Date = .now) -> [WatchRoutineList.Row] {
        WatchRoutineList.rows(plan: plan, catalog: catalog, now: now, language: Self.language)
    }

    /// La rutina que se empieza: la elegida o, sin elegir, la de hoy (si la de un día anterior ya la hiciste en el reloj, la
    /// siguiente del plan).
    func routine(chosen key: String?, on date: Date = .now) -> WatchPlannedRoutine? {
        guard key != WatchSetDisplay.freeRoutineKey else { return nil }
        return WatchRoutineList.routine(chosen: key, plan: plan, catalog: catalog, on: date, done: doneRoutines)?
            .localized(in: Self.language)
    }

    // MARK: Lo que el reloj recuerda solo

    @ObservationIgnored private let memory = UserDefaults.standard
    static let doneKey = "cenit.reloj.rutinasHechas"
    static let loadsKey = "cenit.reloj.ultimasCargas"

    /// Las rutinas que el reloj hizo solo (clave → cuándo), para no ofrecer otra vez la de un plan viejo como si tocara. Lee
    /// `pendingSets` para que el inicio se actualice al terminar.
    var doneRoutines: [String: Date] {
        _ = pendingSets
        return (memory.data(forKey: Self.doneKey)).flatMap { try? WatchJSON.decoder().decode([String: Date].self, from: $0) } ?? [:]
    }

    func markDone(_ key: String, at date: Date) {
        var done = doneRoutines
        done[key] = date
        if let data = try? WatchJSON.encoder().encode(done) { memory.set(data, forKey: Self.doneKey) }
    }

    /// La última carga de cada ejercicio hecha en el reloj, para que un básico de Libre no empiece en «0 kg».
    var lastLoads: [String: WatchLoad] {
        (memory.data(forKey: Self.loadsKey)).flatMap { try? WatchJSON.decoder().decode([String: WatchLoad].self, from: $0) } ?? [:]
    }

    private func remember(_ item: WatchOfflineItem) {
        guard let log = item.setLog, log.kind.isWorking else { return }
        var loads = lastLoads
        loads[log.exerciseID] = WatchLoad(log.performance)
        if let data = try? WatchJSON.encoder().encode(loads) { memory.set(data, forKey: Self.loadsKey) }
    }

    #if DEBUG
    /// Debug: las demos empiezan sin lo que recordó el simulador.
    func forgetMemory() {
        memory.removeObject(forKey: Self.doneKey)
        memory.removeObject(forKey: Self.loadsKey)
    }
    #endif

    /// Un aviso que no se puede perder, por la cola del sistema (llega aunque el iPhone esté lejos).
    func transfer(_ message: WatchMessage) {
        guard isActive, WCSession.isSupported(), WCSession.default.activationState == .activated,
              let data = try? message.encoded() else { return }
        WCSession.default.transferUserInfo([WatchMessage.userInfoKey: data])
    }

    /// Primero los tuyos y luego los básicos que no estén ya (del catálogo del iPhone, `WatchText.basicExercises`): Libre
    /// nunca sale vacío, ni sin iPhone ni el primer día. Cada básico con lo último que hiciste en el reloj.
    static func withBasics(_ choices: [WatchSetDisplay.FreeChoice],
                           lastLoads: [String: WatchLoad] = [:]) -> [WatchSetDisplay.FreeChoice] {
        let mine = Set(choices.map(\.key))
        return choices + WatchText.basicExercises.filter { !mine.contains($0.key) }
            .map { WatchSetDisplay.FreeChoice(key: $0.key, name: $0.name, last: lastLoads[$0.key]) }
    }

    /// Libre sin iPhone: los ejercicios de tus rutinas, cada uno una vez, con su última serie, y luego los básicos.
    func freeChoices(now: Date = .now) -> [WatchSetDisplay.FreeChoice] {
        var seen: Set<String> = []
        var choices: [WatchSetDisplay.FreeChoice] = []
        for row in routineRows(now: now) {
            guard let routine = routine(chosen: row.key, on: now) else { continue }
            for exercise in routine.session.exercises where seen.insert(exercise.exerciseID).inserted {
                choices.append(routine.freeChoice(for: exercise))
            }
        }
        return Self.withBasics(choices, lastLoads: lastLoads)
    }

    fileprivate func activated() {
        let context = WCSession.default.receivedApplicationContext
        if let data = context[WatchPlan.contextKey] as? Data { receive(planData: data) }
        if let data = context[WatchRoutineCatalog.contextKey] as? Data { receive(catalogData: data) }
        isPhoneReachable = WCSession.default.isReachable
        resendPending()
        MotionRecorder.recover()
    }

    private func resendPending() {
        guard WCSession.default.activationState == .activated else { return }
        let resent = queue.resend(via: self)
        pendingSets = queue.pendingSetCount
        if resent > 0 { watchLog.info("Cola: se reenviaron \(resent)") }
    }

    /// Agrupa reintentos de toda la sesión. Nunca vuelve a encolar lo que aún lleva el sistema.
    fileprivate func retryLater() {
        guard retry == nil, !queue.isEmpty else { return }
        retry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(120)) } catch { return }
            guard let self else { return }
            retry = nil
            if !queue.isEmpty { resendPending() }
        }
    }

    func delivered(_ id: UUID, savedByPhone: Bool = false) {
        guard let item = queue.items.first(where: { $0.id == id }) else { return }
        if savedByPhone, id == latestFinishID, case .finished = item.kind {
            savedFinishID = id
        }
        queue.acknowledge(id)
        pendingSets = queue.pendingSetCount
        // Ya llegó todo: el iPhone puede volver a llevar la sesión.
        if queue.isEmpty {
            retry?.cancel()
            retry = nil
            if self === WatchConnector.shared { WorkoutManager.shared.queueDrained() }
        }
    }

    /// Un mensaje al iPhone por WatchConnectivity cuando la sesión reflejada no está o falló. Devuelve si salió.
    func sendDirect(_ data: Data) -> Bool {
        guard isActive, WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isReachable
        else { return false }
        // `@Sendable`: el sistema avisa en su propia cola; sin eso Swift cierra la app justo cuando se va la conexión.
        WCSession.default.sendMessageData(data, replyHandler: nil) { @Sendable error in
            watchLog.error("Tampoco por WatchConnectivity: \(error.localizedDescription, privacy: .public)")
        }
        return true
    }

    /// Una solicitud interactiva nunca se encola para abrirse en otra serie.
    func requestVideo(_ data: Data) async -> Bool {
        guard isActive, WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isReachable else { return false }
        return await Self.waitForVideoReply(data)
    }

    private nonisolated static func waitForVideoReply(_ data: Data) async -> Bool {
        await withCheckedContinuation { continuation in
            WCSession.default.sendMessageData(data, replyHandler: { @Sendable reply in
                continuation.resume(returning: reply == Data([1]))
            }, errorHandler: { @Sendable _ in continuation.resume(returning: false) })
        }
    }

    fileprivate func reachabilityChanged(_ reachable: Bool) {
        isPhoneReachable = reachable
        if reachable, !queue.isEmpty { resendPending() }
        if reachable {
            MotionOutbox.send()
            WorkoutManager.shared.offerWithoutHealth()
        }
    }

    /// Lo que pidió el iPhone en Salud se hace aquí (el reloj es la fuente) y se contesta por la cola garantizada.
    func handle(_ request: WatchHealthRequest) {
        Task {
            let result = await WatchHealthEditor.handle(request)
            guard isActive, WCSession.default.activationState == .activated, let data = try? WatchMessage.healthResult(result).encoded()
            else { return }
            WCSession.default.transferUserInfo([WatchMessage.userInfoKey: data])
        }
    }
}

/// Borra o mueve en Salud un entrenamiento que guardó este reloj. Solo los de Cénit y de fuerza (`WatchHealthPolicy`); lo
/// del Entreno de Apple u otra app nunca se toca.
@MainActor
enum WatchHealthEditor {
    private static let store = HKHealthStore()
    /// Con qué nombre guarda Salud lo de este reloj: el de la app del iPhone, no el de la del reloj. Comparado con el del
    /// reloj nunca coincidía, y no se podía borrar ni mover nada (visto en un iPhone y un reloj simulados).
    static var ownSource: String { HKSource.default().bundleIdentifier }

    static func handle(_ request: WatchHealthRequest) async -> WatchHealthResult {
        let outcome = await outcome(for: request)
        watchLog.info("Salud: \(String(describing: outcome), privacy: .public)")
        return WatchHealthResult(requestID: request.id, workoutUUID: request.workoutUUID, outcome: outcome)
    }

    private static func outcome(for request: WatchHealthRequest) async -> WatchHealthResult.Outcome {
        guard HKHealthStore.isHealthDataAvailable() else { return .failed }
        let found = try? await HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForObject(with: request.workoutUUID))],
                                                       sortDescriptors: []).result(for: store)
        guard let workout = found?.first else { return .notFound }
        let strength: Set<HKWorkoutActivityType> = [.traditionalStrengthTraining, .functionalStrengthTraining]
        guard WatchHealthPolicy.mayTouch(sourceBundle: workout.sourceRevision.source.bundleIdentifier, ownBundle: ownSource,
                                         isStrength: strength.contains(workout.workoutActivityType)) else { return .refused }
        do {
            switch request.action {
            case .delete:
                // Con su pulso y sus calorías (las muestras que este reloj ligó al entrenamiento).
                let samples = await ownSamples(of: workout, types: [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)])
                try await store.delete(samples + [workout])
                return .deleted
            case .retime(let start, let end):
                // El esfuerzo ligado se lee antes de quitar el de antes (al borrarlo se pierde la relación).
                let effort = await linkedEffort(of: workout)
                let moved = try await save(like: workout, start: start, end: end)
                if let effort { await relate(effort, to: moved) }
                // El pulso se queda (son lecturas reales, a su hora); las calorías y el esfuerzo que este reloj ligó al de
                // antes se van con él (el nuevo ya tiene los suyos: nada se duplica).
                let own = await ownSamples(of: workout, types: [HKQuantityType(.activeEnergyBurned), HKQuantityType(.workoutEffortScore)])
                try await store.delete(own + [workout])
                return .retimed(moved.uuid)
            }
        } catch {
            watchLog.error("Salud no dejó: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }

    private static func ownSamples(of workout: HKWorkout, types: [HKQuantityType]) async -> [HKObject] {
        let own = ownSource
        var result: [HKObject] = []
        for type in types {
            let found = try? await HKSampleQueryDescriptor(predicates: [.quantitySample(type: type,
                                                                                        predicate: HKQuery.predicateForObjects(from: workout))],
                                                           sortDescriptors: []).result(for: store)
            result += (found ?? []).filter { $0.sourceRevision.source.bundleIdentifier == own }
        }
        return result
    }

    /// El esfuerzo (1 a 10) que el iPhone ligó al entrenamiento (`workoutEffortScore`, la relación que usa Cénit). Nil si
    /// no tiene o Salud no deja leerlo.
    private static func linkedEffort(of workout: HKWorkout) async -> Int? {
        let type = HKQuantityType(.workoutEffortScore)
        let predicate = HKQuery.predicateForWorkoutEffortSamplesRelated(workout: workout, activity: nil)
        let found = try? await HKSampleQueryDescriptor(predicates: [.quantitySample(type: type, predicate: predicate)],
                                                       sortDescriptors: []).result(for: store)
        return WatchHealthPolicy.effortToCarry((found ?? []).map { ($0.quantity.doubleValue(for: .appleEffortScore()), $0.endDate) })
    }

    /// Liga el esfuerzo al entrenamiento movido. Si Salud no deja, el entrenamiento se mueve igual (sin su esfuerzo).
    static func relate(_ score: Int, to workout: HKWorkout) async {
        let sample = HKQuantitySample(type: HKQuantityType(.workoutEffortScore),
                                      quantity: HKQuantity(unit: .appleEffortScore(), doubleValue: Double(score)),
                                      start: workout.startDate, end: workout.endDate)
        do { try await store.relateWorkoutEffortSample(sample, with: workout, activity: nil) } catch {
            watchLog.error("Salud no dejó ligar el esfuerzo: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Las pausas del entrenamiento, recorridas a la hora nueva (`WatchHealthPolicy.retimedPauses`).
    private static func pauseEvents(of workout: HKWorkout, start: Date, end: Date) -> [HKWorkoutEvent] {
        let events: [WatchHealthPolicy.PauseEvent] = (workout.workoutEvents ?? []).compactMap { event in
            switch event.type {
            case .pause: WatchHealthPolicy.PauseEvent(.pause, at: event.dateInterval.start)
            case .resume: WatchHealthPolicy.PauseEvent(.resume, at: event.dateInterval.start)
            default: nil
            }
        }
        return WatchHealthPolicy.retimedPauses(events, from: workout.startDate, start: start, end: end).map { event in
            HKWorkoutEvent(type: event.kind == .pause ? .pause : .resume, dateInterval: DateInterval(start: event.date, duration: 0),
                           metadata: nil)
        }
    }

    /// Uno igual (tipo, calorías, pausas, metadatos) a la hora nueva.
    private static func save(like workout: HKWorkout, start: Date, end: Date) async throws -> HKWorkout {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = workout.workoutActivityType
        configuration.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        try await builder.beginCollection(at: start)
        let energyType = HKQuantityType(.activeEnergyBurned)
        if let energy = workout.statistics(for: energyType)?.sumQuantity(), energy.doubleValue(for: .kilocalorie()) > 0 {
            try await builder.addSamples([HKQuantitySample(type: energyType, quantity: energy, start: start, end: end)])
        }
        // Las pausas del original, a la hora nueva: el tiempo activo en Salud sigue sin contarlas.
        let pauses = pauseEvents(of: workout, start: start, end: end)
        if !pauses.isEmpty { try await builder.addWorkoutEvents(pauses) }
        // La identidad de sincronía no se copia: con la misma, Salud no guardaría el nuevo.
        var metadata = workout.metadata ?? [:]
        metadata[HKMetadataKeySyncIdentifier] = nil
        metadata[HKMetadataKeySyncVersion] = nil
        if !metadata.isEmpty { try await builder.addMetadata(metadata) }
        try await builder.endCollection(at: end)
        guard let saved = try await builder.finishWorkout() else { throw HKError(.errorInvalidArgument) }
        return saved
    }
}

extension WatchConnector: WatchOfflineTransport {
    func transfer(_ item: WatchOfflineItem) {
        guard WCSession.default.activationState == .activated else { return }
        var payload = item.userInfo
        payload[WatchOfflineItem.requestReceiptKey] = WatchOfflineItem.requiresReceipt(context: WCSession.default.receivedApplicationContext)
        WCSession.default.transferUserInfo(payload)
    }

    var outstandingIDs: Set<UUID> {
        Set(WCSession.default.outstandingUserInfoTransfers.compactMap { WatchOfflineItem.from(userInfo: $0.userInfo)?.id })
    }
}

extension WatchConnector: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: (any Error)?) {
        guard activationState == .activated else { return }
        Task { @MainActor in WatchConnector.shared.activated() }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let plan = applicationContext[WatchPlan.contextKey] as? Data
        let catalog = applicationContext[WatchRoutineCatalog.contextKey] as? Data
        Task { @MainActor in
            if let plan { WatchConnector.shared.receive(planData: plan) }
            if let catalog { WatchConnector.shared.receive(catalogData: catalog) }
        }
    }

    nonisolated func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: (any Error)?) {
        guard let item = WatchOfflineItem.from(userInfo: userInfoTransfer.userInfo) else { return }
        if let error {
            Task { @MainActor in WatchConnector.shared.retryLater() }
            watchLog.error("Cola: no llegó (\(error.localizedDescription, privacy: .public))")
            return
        }
        // Entregado a WatchConnectivity no implica guardado en SwiftData.
        guard userInfoTransfer.userInfo[WatchOfflineItem.requestReceiptKey] as? Bool != true else {
            Task { @MainActor in WatchConnector.shared.retryLater() }
            return
        }
        let id = item.id
        Task { @MainActor in WatchConnector.shared.delivered(id) }
    }

    /// Una grabación de movimiento: entregada, o se vuelve a intentar cuando el iPhone esté cerca.
    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: (any Error)?) {
        let name = fileTransfer.file.fileURL.lastPathComponent
        if let error {
            watchLog.error("Grabación: no llegó (\(error.localizedDescription, privacy: .public))")
            return
        }
        Task { @MainActor in MotionOutbox.delivered(name) }
    }

    /// El fin del iPhone («Guardar» o «Descartar») llega seguro aunque el reloj estuviera lejos.
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let raw = userInfo[WatchOfflineItem.receiptKey] as? String, let id = UUID(uuidString: raw) {
            let saved = userInfo[WatchOfflineItem.savedFinishKey] as? Bool == true
            Task { @MainActor in WatchConnector.shared.delivered(id, savedByPhone: saved) }
            return
        }
        if let name = userInfo[MotionRecordingOutbox.receiptKey] as? String {
            Task { @MainActor in MotionOutbox.saved(name) }
            return
        }
        guard let data = userInfo[WatchMessage.userInfoKey] as? Data else { return }
        Task { @MainActor in WorkoutManager.shared.receiveFromPhone([data], live: false) }
    }

    /// El estado del iPhone por WatchConnectivity cuando se cayó la sesión reflejada.
    nonisolated func session(_ session: WCSession, didReceiveMessageData messageData: Data) {
        Task { @MainActor in WorkoutManager.shared.receiveFromPhone([messageData]) }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in WatchConnector.shared.reachabilityChanged(reachable) }
    }
}
