import Foundation
import Observation
import HealthKit
import WatchKit
import CenitCore
import CenitMotion
import CenitDesign

/// El entrenamiento del reloj (pantallas: Apple Watch v1).
///
/// - Abre una `HKWorkoutSession` de fuerza con su `HKLiveWorkoutBuilder` (pulso, calorías) y la refleja en el iPhone
///   (`startMirroringToCompanionDevice`): el iPhone recibe el pulso en vivo y el entrenamiento queda uno solo, el del
///   reloj (el iPhone no guarda otro: `HealthDuplicates`).
/// - La sesión mantiene viva la app en segundo plano y deja leer el movimiento a alta frecuencia (`MotionFeed`), que
///   alimenta el motor (`SetDetector`). Al terminar una serie se le manda al iPhone (`WatchMessage.setDetected`): el
///   iPhone la marca hecha con origen `watchAutomatic` y empieza el descanso.
/// - El iPhone le manda el estado de la sesión (`WatchMessage.state`): con eso se elige el perfil (muñeca móvil o fija) y
///   se dibujan las pantallas (`WatchSessionState.display`).
/// - "Tu reloj contó la serie": al soltar la pesa aparece `prompt` (`RepsPrompt`). La corona corrige, "Sí" o 8 s sin
///   tocar confirman; la revisión va al iPhone (`WatchMessage.review`).
/// - **Sin iPhone**: si el entrenamiento empezó en el reloj y el iPhone no está, el reloj lleva la sesión solo con la
///   rutina que bajó (`OfflineWorkout`) y guarda cada serie en la cola (`WatchConnector`), que sale al volver el iPhone.
@MainActor
@Observable
final class WorkoutManager: NSObject {
    static let shared = WorkoutManager()

    enum Phase: String {
        case idle, starting, running, finished
    }

    /// En línea: manda el iPhone. Sin iPhone: el reloj lleva la sesión (`offline`).
    enum Mode: String {
        case online, offline
    }

    /// Una serie que detectó el reloj, con su revisión.
    struct Detected: Identifiable, Hashable {
        var report: WatchSetReport
        var review: SetReview?
        var id: UUID { report.id }
    }

    private(set) var phase: Phase = .idle
    /// Lo último que dijo el iPhone. Nil: sin iPhone (el reloj detecta igual, con el perfil de muñeca móvil).
    private(set) var phoneState: WatchSessionState? { didSet { invalidateTimerIfNeeded() } }
    /// La sesión que lleva el reloj sin iPhone.
    private(set) var offline: OfflineWorkout? {
        didSet {
            recoveryDirty = true
            offlineState = nil
            invalidateTimerIfNeeded()
            syncRestNotice()
        }
    }
    /// El estado de `offline`, armado una vez por cambio (la pantalla y el reloj interno lo piden varias veces por segundo).
    @ObservationIgnored private var offlineState: WatchSessionState?
    /// El plan que se cambió aquí sin iPhone («Otra serie», «Saltar», otro ejercicio) y que falta que el iPhone tenga.
    @ObservationIgnored private var planChanged = false
    /// Sin Salud el reloj duerme la app: el fin del descanso lo avisa el sistema.
    @ObservationIgnored var restNotice: any RestNoticing = SystemRestNotice()
    @ObservationIgnored private var restNoticeAt: Date?
    /// La copia viva de la sesión del iPhone, al día con cada estado. Si se corta la conexión, el reloj sigue con ella
    /// (`offline`) sin cambiar de pantalla.
    private(set) var replica: OfflineWorkout? { didSet { recoveryDirty = true } }
    /// El reloj siguió con la copia del iPhone (y no con la rutina que bajó). Vuelve a manos del iPhone cuando hay conexión
    /// y ya llegó todo lo de la cola.
    private(set) var tookOver = false { didSet { recoveryDirty = true } }
    /// Una copia que llegó mientras "¿Cuántas reps?" estaba abierta: se aplica al cerrarla.
    private var deferredSnapshot: WatchSessionSnapshot?
    /// Con iPhone, la serie que el reloj acaba de marcar ya se ve marcada (y su descanso corriendo) sin esperar a que el
    /// iPhone conteste. Se quita en cuanto el iPhone manda un estado que ya la tiene, o a los `localHold` segundos.
    private(set) var localState: (state: WatchSessionState, done: Int, until: Date, last: SetLog)? { didSet { invalidateTimerIfNeeded() } }
    static let localHold: TimeInterval = 15

    /// Una serie que se mandó al iPhone (o su corrección) y que su copia todavía no trae. Si se corta la conexión, el reloj
    /// la pone en su copia y la manda por la cola: nada de lo marcado se pierde.
    struct Unconfirmed: Hashable {
        var ref: SetRef
        var reps: Int
        /// Nil: se corrigieron solo las reps.
        var weight: Double?
        var seconds: Int?
        var at: Date
        /// Se corrigió: hasta que la copia traiga esto, no está confirmada.
        var corrected = false
        /// La última vez que se mandó, y si ya salió además por la cola.
        var sentAt = Date.now
        var queued = false
    }
    /// El iPhone contesta otras cosas pero su copia sigue sin algo que marcaste: ese mensaje se perdió. Pasado esto, va por la cola.
    static let unconfirmedWait: TimeInterval = 8
    @ObservationIgnored private(set) var unconfirmed: [Unconfirmed] = []

    /// El peso que eligió la corona y el iPhone todavía no devuelve: se ve y se marca con él.
    private(set) var chosenWeight: (ref: SetRef, kilograms: Double, at: Date)?
    /// La corona sigue girando: el peso se manda al soltarla, o antes si se toca «Hecha».
    @ObservationIgnored private var turningWeight: (ref: SetRef?, kilograms: Double)?

    private var pendingRestRequests: [WatchRestRequest] = []
    private static let restRequestTimeout: TimeInterval = 4

    private var remirrorTask: Task<Void, Never>?
    /// "¿Fueron N reps?": la serie que el reloj acaba de contar, por confirmar o corregir.
    private(set) var prompt: RepsPrompt? { didSet { if oldValue?.ref != prompt?.ref { recoveryDirty = true } } }
    /// Se acaba de terminar un entrenamiento sin iPhone (la pantalla "Terminaste").
    private(set) var finishedOffline = false { didSet { recoveryDirty = true } }
    private(set) var detected: [Detected] = []
    private(set) var snapshot: DetectorSnapshot?
    private(set) var heartRate: Double?
    /// Qué se puede decir del pulso ahora (PulseWatchdog): vivo, esperando la primera, en pausa, callado o sin Salud. Para
    /// que la pantalla diga «Sin pulso» en vez de quedarse con un número viejo o quitarlo sin aviso.
    private(set) var pulseStatus: PulseWatchdog.Status = .unavailable
    private var pulseWatch = PulseWatchdog()
    private var lastPulseRelayAt: Date?
    private(set) var isMirrored = false
    private(set) var sensorName = "—"
    private(set) var lastError: String?
    /// Para la vista de depuración: lo último que rechazó el motor.
    private(set) var lastRejection: String?
    /// Lo que aprende el reloj por ejercicio.
    private(set) var trust = RepTrust.load(counter: WorkoutManager.counter.version)
    /// "Hecha" recién tocada: la pantalla de la serie se queda un momento con su punto lleno y "✓ Serie N".
    private(set) var marked: Marked?
    /// El resumen del entrenamiento que acaba de terminar.
    private(set) var finishedSummary: FinishedSummary? { didSet { recoveryDirty = true } }
    /// El récord que ya se celebró, para celebrarlo una sola vez.
    private var celebratedRecord: SetRef?
    /// El descanso cuyo final ya vibró y el último segundo que tocó la cuenta atrás.
    @ObservationIgnored private var restCountdown = WatchRestCountdown()
    /// Cuándo empezó sin iPhone ("Se guarda en tu reloj" unos segundos).
    private var offlineSince: Date?
    /// Cuándo empezó el entrenamiento de Salud de ahora.
    private(set) var workoutStart: Date? { didSet { recoveryDirty = true } }
    /// La hora del Fin del iPhone. El reloj cierra su entrenamiento ahí y no al tocar «Guardar» (o a los 10 minutos): así
    /// cubre lo mismo que la sesión y el iPhone lo reconoce como el mismo.
    private(set) var finishedAt: Date? { didSet { recoveryDirty = true } }
    /// El reloj empezó sin iPhone (con la rutina que bajó, no con la copia del iPhone): al volver, el iPhone toma esta sesión.
    private(set) var startedAlone = false { didSet { recoveryDirty = true } }
    /// El entrenamiento lo empezó el reloj («Empezar», botón de Acción), no el iPhone.
    private var startedOnWatch = false
    /// La rutina que elegiste en «Tus rutinas». Nil: la de hoy. Vuelve a la de hoy al terminar.
    private(set) var chosenRoutineKey: String?
    /// m3: ya se está cerrando (el temporizador, «Guardar» y «Empezar» pueden llegar a la vez).
    private var isEnding = false
    /// El fin lo pidió Cénit (si no, otra app o watchOS terminó el entrenamiento de Salud).
    private var endingOnPurpose = false
    /// El «Empezar» del reloj espera al iPhone un rato; si no contesta, el reloj sigue solo.
    private var startWait: Task<Void, Never>?
    /// m5: los mensajes al iPhone salen en orden, uno detrás de otro.
    private var sendChain: Task<Void, Never>?
    /// Lo último que se guardó en el archivo de recuperación (para escribir solo si cambió).
    @ObservationIgnored private var persistedHash: Int?
    /// Las demos no tocan el archivo de recuperación.
    private var persistsRecovery = true
    /// Cuánto espera «Empezar» la respuesta del iPhone.
    static let phoneWait: Duration = .seconds(20)
    /// Reloj espejo: al empezar en el iPhone, pide el estado hasta tenerlo (`WatchHandshake`).
    private var stateRequests: Task<Void, Never>?
    /// El iPhone no contestó a tiempo: la pantalla dice «Sin conexión al iPhone» en lugar de «Conectando».
    private(set) var phoneSilent = false
    /// RETOMAR-A: la rutina que quedó a medias (el reloj cerró la app y no se pudo retomar sola), mientras se pregunta qué hacer.
    private(set) var leftover: Recovery?
    private var lateEnd: LateEnd?
    /// El estado que mandó el iPhone antes de que el reloj abriera su entrenamiento (lo publica antes de despertarlo).
    private var earlyState: (data: Data, at: Date)?
    /// Después del final, lo que pasó (se dice con «Listo» en el inicio). Nil: nada que decir.
    private(set) var outcome: WatchOutcome?
    /// El resumen del que habla `outcome` («42 min · 16 series»).
    private(set) var outcomeSummary: FinishedSummary?
    /// Salud no dio permiso para guardar entrenamientos.
    private(set) var healthDenied = false
    /// Salud no guardó el último entrenamiento.
    private(set) var healthSaveFailed = false
    /// Descartaste en el final del reloj y el iPhone aún no contesta: ese entrenamiento nunca se guarda.
    private var discardedOnWatch = false { didSet { recoveryDirty = true } }
    /// Salud dejó de medir a media sesión (otra app tomó el entrenamiento): se dice en la serie y en el final.
    private(set) var healthStoppedAt: Date?
    /// El iPhone contestó tarde y su sesión tomó el lugar de la del reloj: se dice unos segundos.
    private(set) var followedPhoneAt: Date?
    /// «Otra serie» se ve unos segundos en la serie, no solo vibra.
    private(set) var setAddedAt: Date?
    /// Sin iPhone, la última serie lleva a «Terminaste» sin cerrar Salud todavía (se puede seguir con «Otra serie»).
    private(set) var offlineDone = false
    /// «Deshacer» después de «Saltar ejercicio» lo regresa. Sin iPhone, la sesión de antes y de después del salto; con
    /// iPhone, el ejercicio que se saltó (el iPhone deshace su salto).
    private var lastSkip: (before: OfflineWorkout, after: OfflineWorkout)?
    private(set) var skippedSlot: String?
    /// El botón principal nuevo que aparece donde estaba otro no acepta toques hasta esta hora.
    @ObservationIgnored private var primaryReadyAt = Date.distantPast

    struct Marked: Equatable {
        var display: WatchSetDisplay
        var setNumber: Int
        var dot: Int
        var at: Date
    }

    struct FinishedSummary: Hashable, Codable {
        var routineName: String
        var minutes: Int
        var summary: WatchSetDisplay.Summary
        var averageHeartRate: Int?
        /// Lo que duró, para preguntar antes de guardar una muy corta.
        var seconds: Int = 0
    }

    /// Una sesión de menos de esto pregunta antes de guardarse («¿Guardar 40 s en Salud?»).
    nonisolated static let shortSession: TimeInterval = 60
    /// Sin iPhone: la sesión muy corta que espera la respuesta (lo que duró).
    private(set) var askShort: TimeInterval?
    /// El entrenamiento que el reloj acaba de guardar en Salud (para ligarle el esfuerzo de la corona).
    private var lastSaved: HKWorkout?
    /// Serie por tiempo: el 3-2-1 empieza aquí y la serie corre desde `timedStart + 3`.
    private struct TimedSeries {
        let start: Date
        let ref: SetRef
        let exercise: String?
        let clock: Date
        let duration: Int

        init?(_ display: WatchSetDisplay?, start: Date) {
            guard let display, display.phase == .working, display.clockPausedAt == nil,
                  let ref = display.ref, let duration = display.seconds, duration > 0 else { return nil }
            self.start = start
            self.ref = ref
            exercise = display.exerciseID
            clock = display.clockStart
            self.duration = duration
        }

        func matches(_ display: WatchSetDisplay?) -> Bool {
            guard let display else { return false }
            return display.phase == .working && display.clockPausedAt == nil && display.clockStart == clock
                && display.ref == ref && display.exerciseID == exercise && display.seconds == duration
        }
    }

    private var timerSeries: TimedSeries?
    private(set) var timedStart: Date? {
        get {
            guard phase == .running, let timerSeries, timerSeries.matches(currentState?.display) else { return nil }
            return timerSeries.start
        }
        set { timerSeries = newValue.flatMap { TimedSeries(currentState?.display, start: $0) } }
    }
    private(set) var offlineFinishID: UUID?
    /// El cierre que ya salió, para volver a mandarlo con el esfuerzo.
    @ObservationIgnored private var finishItem: WatchOfflineItem?
    private var timedSecond: Int?
    nonisolated static let timedLeadIn: TimeInterval = 3

    var mode: Mode { offline == nil ? .online : .offline }

    /// De qué entrenamiento habla el reloj ahora (inicio y rutina, como el iPhone). Nil: todavía no lo sabe.
    var workoutID: WatchWorkoutID? { offline?.workoutID ?? phoneState?.workout ?? replica?.workoutID }

    private let store = HKHealthStore()
    private var session: HKWorkoutSession? { didSet { if session !== oldValue { toldMeasuring = false; healthPaused = false } } }
    private var builder: HKLiveWorkoutBuilder?
    @ObservationIgnored private var toldMeasuring = false
    /// Lo último que se le pidió a Salud: pausar o seguir. `session.state` tarda en enterarse.
    @ObservationIgnored private(set) var healthPaused = false
    private var feed: (any MotionFeed)?
    @ObservationIgnored private var decimator = Decimator(factor: 1)
    @ObservationIgnored private var detector = SetDetector(profile: .standard(for: .moving))
    /// El modelo de series: decide en los ejercicios de muñeca móvil; en pierna y máquinas siguen las reglas. Los dos corren
    /// siempre (cuesta poco) para que cambiar de ejercicio no empiece de cero.
    @ObservationIgnored private var learned = WorkoutManager.makeLearned()
    /// La última serie que vio el detector sin marcarla.
    @ObservationIgnored private var seen: WatchSetReport?
    /// Contar puede tardar en el reloj: corre fuera del hilo de la pantalla y llega después, por el `id` de su serie. Las
    /// pruebas ponen el suyo.
    @ObservationIgnored var runCount: (SetCount) async -> (set: DetectedSet, milliseconds: Double) = WorkoutManager.countAside
    static let countAside: (SetCount) async -> (set: DetectedSet, milliseconds: Double) = { count in
        await Task.detached(priority: .userInitiated) {
            let start = ContinuousClock.now
            let set = count.run()
            return (set, start.duration(to: .now) / .milliseconds(1))
        }.value
    }
    /// Las series cuyo conteo no ha llegado.
    @ObservationIgnored private(set) var counting: Set<UUID> = []
    /// Las que la persona ya contestó mientras se contaban: al llegar solo se comparan.
    @ObservationIgnored private var answeredEarly: [UUID: (open: RepsPrompt, review: SetReview, byTouch: Bool)] = [:]
    /// «Marcar solo»: la serie que se va a marcar en cuanto llegue su conteo.
    @ObservationIgnored private var waitingToMark: WatchSetReport?
    private var usesModel: Bool { learned != nil && detector.profile.mobility == .moving }
    /// El sensor está midiendo (se apaga en pausa y cuando nadie usa lo que mide; `MotionSensorPolicy`).
    @ObservationIgnored private var sensorOn = false
    @ObservationIgnored private var feedIsSimulated = false
    /// Qué detector recibió la última muestra (solo corre uno: el modelo en muñeca móvil, las reglas en lo demás).
    @ObservationIgnored private var lastUsedModel: Bool?
    /// Algo de `recovery` cambió desde la última escritura (el tic ya no calcula el hash si no).
    @ObservationIgnored private var recoveryDirty = true
    /// Las pruebas ponen el suyo.
    @ObservationIgnored var recorder = MotionRecorder()
    private var finishTimer: Task<Void, Never>?
    private var clockTask: Task<Void, Never>?

    /// Lo que se le pide a Salud.
    static let shareTypes: Set<HKSampleType> = [HKQuantityType.workoutType(), HKQuantityType(.activeEnergyBurned),
                                                HKQuantityType(.heartRate), HKQuantityType(.workoutEffortScore)]
    /// Leer los entrenamientos, para borrar o mover en Salud los que guardó el reloj (con su esfuerzo ligado).
    static let readTypes: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned),
                                               HKQuantityType.workoutType(), HKQuantityType(.workoutEffortScore)]

    var isRecording: Bool { recorder.isRecording }
    var recordedSamples: Int { recorder.sampleCount }

    func requestAuthorization() async {
        #if DEBUG
        // El recorrido con toques no se detiene en el permiso de Salud (`CenitWatchUITests`).
        if WatchDemo.isLive { return }
        #endif
        do { try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes) } catch {
            lastError = error.localizedDescription
        }
        checkHealthPermission()
    }

    /// Sin permiso de Salud no se puede guardar el entrenamiento; se dice al empezar y al final.
    private func checkHealthPermission() {
        healthDenied = store.authorizationStatus(for: HKQuantityType.workoutType()) == .sharingDenied
    }

    // MARK: Empezar y terminar

    /// Empieza el entrenamiento. `fromPhone`: lo pidió el iPhone (`startWatchApp`); si no, lo empezó el reloj (botón de
    /// acción, "Empezar" o la vista de depuración) y el iPhone abre la rutina de hoy; sin iPhone, el reloj la lleva solo.
    func start(fromPhone: Bool, simulated: (any MotionFeed)? = nil) async {
        // El de antes puede seguir cerrándose en Salud: se espera, para que no apague este.
        for _ in 0..<100 where isEnding { try? await Task.sleep(for: .milliseconds(100)) }
        guard phase == .idle || phase == .finished else {
            // El iPhone despertó al reloj mientras ya entrenaba (sin iPhone): se reconecta en vez de ignorarlo.
            if fromPhone {
                // Lo pidió alguien desde el iPhone después de que otra app lo cortara: vuelve a medir desde ahora.
                if phase == .running, session == nil, healthStoppedAt != nil { await measureAgain() }
                reconnectNow()
            }
            return
        }
        // El entrenamiento anterior sigue abierto (el Fin esperaba "Guardar"): se guarda antes de abrir otro.
        if phase == .finished, session != nil { await end(save: !discardedOnWatch) }
        // Lo que quedó de un entrenamiento que watchOS cerró y no se pudo retomar.
        closeLeftover()
        phase = .starting
        finishTimer?.cancel()
        finishTimer = nil
        discardedOnWatch = false
        planChanged = false
        pendingRestRequests.removeAll()
        offlineFinishID = nil
        finishItem = nil
        finishAfterPrompt = nil
        finishedAt = nil
        startedAlone = false
        startedOnWatch = !fromPhone
        detected = []
        phoneState = nil
        lastError = nil
        offline = nil
        replica = nil
        localState = nil
        forgetUnconfirmed()
        tookOver = false
        deferredSnapshot = nil
        prompt = nil
        finishedOffline = false
        finishedSummary = nil
        outcome = nil
        outcomeSummary = nil
        healthSaveFailed = false
        // Un «Terminar» de antes no deja este en «Terminando…».
        finishResend?.cancel()
        finishRequestedAt = nil
        healthStoppedAt = nil
        cutBeforeKnown = nil
        followedPhoneAt = nil
        setAddedAt = nil
        offlineDone = false
        lastSkip = nil
        skippedSlot = nil
        // El pulso de antes no se queda en pantalla.
        heartRate = nil
        marked = nil
        celebratedRecord = nil
        phoneSilent = false
        checkHealthPermission()
        let early = fromPhone ? earlyState : nil
        earlyState = nil
        do {
            let start = Date.now
            let session = try await openHealth(at: start)
            phase = .running
            // Un arranque firme: el entrenamiento empezó (el lenguaje de las vibraciones: inicio, «Hecha», 3-2-1, récord).
            Haptics.play(.start)
            replay(early, startedAt: start)
            #if DEBUG
            WatchTrace.log("empieza entrenamiento desdeIPhone=\(fromPhone)")
            #endif
            do {
                try await session.startMirroringToCompanionDevice()
                isMirrored = self.session === session
                #if DEBUG
                WatchTrace.log("espejo armado")
                #endif
            } catch {
                #if DEBUG
                WatchTrace.log("espejo falló: \(error)")
                #endif
                // Sin iPhone cerca: el reloj sigue solo con la rutina que bajó, y vuelve a buscarlo.
                lastError = "Sin espejo: \(error.localizedDescription)"
                if !fromPhone { startOffline(at: start) }
                remirror()
            }
            if fromPhone {
                requestStateUntilShown(since: start)
            } else if isMirrored {
                // El iPhone abre la rutina que enseñaba el reloj (y no «la de hoy» con otra regla).
                send(.startRequested(WatchStartRequest(routineKey: startKey(on: start))))
                waitForPhone(since: start)
            }
        } catch {
            // Sin permiso de Salud (o sin sesión): el motor corre igual con la app al frente; no hay pulso ni espejo.
            lastError = "Sin entrenamiento: \(error.localizedDescription)"
            pulseWatch.stop()
            checkHealthPermission()
            session?.end()
            session = nil
            builder = nil
            phase = .running
            workoutStart = .now
            if fromPhone {
                replay(early, startedAt: .now)
                requestStateUntilShown(since: .now)
            } else {
                startOffline(at: .now)
                offerWithoutHealth()
            }
        }
        startMotion(simulated)
        startClock()
        persistRecovery()
    }

    /// Vuelve a medir la sesión que siguió sin Salud. Lo de antes ya se guardó aparte: el final sigue diciendo «Salud guardó una parte».
    private func measureAgain() async {
        let startedAt = workoutStart
        do { _ = try await openHealth(at: .now) } catch {
            lastError = "Sin entrenamiento: \(error.localizedDescription)"
            pulseWatch.stop()
            session?.end()
            session = nil
            builder = nil
        }
        // `workoutStart` dice de qué entrenamiento es: no cambia porque Salud empiece otra parte.
        workoutStart = startedAt
        if session != nil { healthStoppedAt = .distantPast }
        persistRecovery()
    }

    /// Abre el entrenamiento de Salud del reloj y empieza a medir.
    private func openHealth(at start: Date) async throws -> HKWorkoutSession {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        session.delegate = self
        builder.delegate = self
        self.session = session
        self.builder = builder
        workoutStart = start
        session.startActivity(with: start)
        try await builder.beginCollection(at: start)
        pulseWatch.begin(at: start)
        // m1: la zona horaria (en un viaje la hora se ve bien) y que es de Cénit.
        try? await builder.addMetadata(Self.metadata(routineName: nil))
        // Otra app pudo quitarle Salud mientras abría: se sigue sin Salud, no como si midiera.
        guard self.session === session else { throw HKError(.errorAnotherWorkoutSessionStarted) }
        return session
    }

    /// Reloj espejo: empezó en el iPhone y el reloj pide el estado hasta tener qué dibujar. Una sola petición se perdía si
    /// el iPhone aún no tenía lista la sesión reflejada. A los 30 s sin respuesta la pantalla lo dice («Sin conexión al
    /// iPhone») y se sigue pidiendo más despacio.
    private func requestStateUntilShown(since start: Date) {
        stateRequests?.cancel()
        phoneSilent = false
        stateRequests = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.phase == .running || self.phase == .starting, self.offline == nil else { return }
                let elapsed = Date.now.timeIntervalSince(start)
                let hasDisplay = self.currentState?.display != nil
                self.phoneSilent = WatchHandshake.isSilent(elapsed: elapsed, hasDisplay: hasDisplay)
                guard let wait = WatchHandshake.nextRequest(elapsed: elapsed, hasDisplay: hasDisplay) else { return }
                self.send(.stateRequested(self.workoutID))
                try? await Task.sleep(for: .seconds(wait))
            }
        }
    }

    /// El estado que llegó antes de abrir el entrenamiento, si es reciente, se aplica ya: la pantalla no espera otro.
    private func replay(_ early: (data: Data, at: Date)?, startedAt: Date) {
        guard let early, WatchHandshake.usesEarlyState(receivedAt: early.at, startedAt: startedAt) else { return }
        receive([early.data])
    }

    /// Si el iPhone no contesta al «Empezar» del reloj (no pudo abrir nada o el aviso se perdió), el reloj sigue solo con la
    /// rutina que enseñaba. Nunca se queda colgado sin series que marcar.
    private func waitForPhone(since start: Date) {
        startWait?.cancel()
        startWait = Task { [weak self] in
            try? await Task.sleep(for: Self.phoneWait)
            guard let self, !Task.isCancelled, self.phase == .running, self.phoneState == nil, self.offline == nil else { return }
            watchLog.info("El iPhone no contestó: el reloj sigue solo")
            self.startOffline(at: start)
        }
    }

    /// Los metadatos del entrenamiento del reloj en Salud (m1): la zona horaria, la rutina y que es de Cénit.
    static func metadata(routineName: String?) -> [String: Any] {
        var metadata: [String: Any] = [HKMetadataKeyTimeZone: TimeZone.current.identifier, "CenitVersion": "1"]
        if let routineName, !routineName.isEmpty { metadata["CenitRutina"] = routineName }
        return metadata
    }

    /// Termina: guarda el entrenamiento en Salud (`save`) o lo tira. Se cierra a la hora `at` (la del Fin del iPhone) o a la
    /// del Fin que ya llegó; si no, ahora.
    func end(save: Bool, at date: Date? = nil) async {
        // m3: una sola vez aunque lo pidan el temporizador, «Guardar» y «Empezar» a la vez.
        guard !isEnding else { return }
        isEnding = true
        // Lo que descartaste en el reloj no se guarda aunque llegue otro aviso.
        let save = save && !discardedOnWatch
        defer { isEnding = false }
        finishResend?.cancel()
        finishRequestedAt = nil
        finishTimer?.cancel()
        clockTask?.cancel()
        startWait?.cancel()
        stateRequests?.cancel()
        phoneAnswered()
        let ending = workoutID
        if save {
            Self.rememberSaved(Self.cutParts.filter { $0.workout == ending })
            Self.cutParts.removeAll { $0.workout == ending }
        } else { dropCutParts(of: ending) }
        phoneSilent = false
        prompt = nil
        seen = nil
        waitingToMark = nil
        heartRate = nil
        pulseWatch.stop()
        pulseStatus = .unavailable
        stopMotion()
        remirrorTask?.cancel()
        let routineName = (offline ?? replica)?.routineName ?? phoneState?.routineName
        offline = nil
        replica = nil
        tookOver = false
        offlineDone = false
        lastSkip = nil
        skippedSlot = nil
        forgetUnconfirmed()
        // Lo que dijo el iPhone ya no vale: un «Terminar» tardío (la pregunta que quedó abierta) no abre otro final.
        phoneState = nil
        guard let session, let builder else {
            discardedOnWatch = false
            phase = .idle
            clearRecovery()
            return
        }
        let start = workoutStart ?? builder.startDate ?? .distantPast
        let endDate = min(.now, max(start, date ?? finishedAt ?? .now))
        endingOnPurpose = true
        if session.state == .running || session.state == .paused { session.end() }
        do {
            try await builder.endCollection(at: endDate)
        } catch {
            lastError = error.localizedDescription
            watchLog.error("No se cerró el entrenamiento: \(error.localizedDescription, privacy: .public)")
        }
        if save {
            // m3: aunque cerrar fallara, se intenta guardar: lo medido no se pierde sin aviso.
            try? await builder.addMetadata(Self.metadata(routineName: routineName))
            do {
                lastSaved = try await builder.finishWorkout()
                if let ending, let lastSaved {
                    Self.rememberSaved([CutPart(workout: ending, id: lastSaved.uuid)])
                    // Se descartó mientras Salud guardaba.
                    if droppedWorkout == ending { dropCutParts(of: ending) }
                }
            } catch {
                lastError = error.localizedDescription
                watchLog.error("No se guardó el entrenamiento en Salud: \(error.localizedDescription, privacy: .public)")
                // Se dice en el final (o en «Se guardó en Salud», si ya se veía).
                healthSaveFailed = true
                if outcome == .savedToHealth { outcome = healthDenied ? .healthDenied : .healthFailed }
            }
        } else {
            builder.discardWorkout()
        }
        self.session = nil
        self.builder = nil
        discardedOnWatch = false
        endingOnPurpose = false
        isMirrored = false
        finishedAt = nil
        workoutStart = nil
        chosenRoutineKey = nil
        phase = .idle
        clearRecovery()
    }

    /// "Terminaste" ya se vio: vuelve a la pantalla de hoy (o, con `outcome`, a la que dice cómo terminó).
    func dismissFinished(outcome: WatchOutcome? = nil) {
        if let outcome {
            self.outcome = outcome
            outcomeSummary = finishedSummary
        }
        finishedOffline = false
        finishedSummary = nil
        lastSaved = nil
    }

    /// «Listo» en la pantalla que dice cómo terminó.
    func dismissOutcome() {
        outcome = nil
        outcomeSummary = nil
    }

    /// «Guardar en Salud» con el esfuerzo de la corona. Con iPhone, él lo liga al entrenamiento (uno solo en Salud); sin
    /// iPhone, el reloj lo liga al suyo con `workoutEffortScore`. Después se dice qué pasó. `effort` nil: no se eligió (la
    /// muy corta no liga «Bien» sin preguntar). Sin iPhone y con «Terminaste» antes de cerrar Salud, aquí se cierra y se
    /// guarda.
    func saveFinished(effort: EffortLevel?) {
        autoSave?.cancel()
        autoSave = nil
        finishEffort = nil
        if offlineDone {
            Task {
                await finishOffline()
                sendEffort(effort)
                if let effort, let workout = lastSaved { await WatchHealthEditor.relate(effort.healthEffortScore, to: workout) }
                Haptics.play(.success)
                dismissFinished(outcome: closingOutcome(alone: true))
            }
            return
        }
        let alone = finishedOffline || phoneState == nil
        if alone {
            sendEffort(effort)
            if let effort, let workout = lastSaved {
                Task { await WatchHealthEditor.relate(effort.healthEffortScore, to: workout) }
            }
        } else {
            send(.action(.save(effort: effort?.rawValue)))
        }
        Haptics.play(.success)
        dismissFinished(outcome: closingOutcome(alone: alone))
    }

    /// El esfuerzo que marca la corona en el final (nil: no la movió).
    var finishEffort: EffortLevel?
    /// Lo que espera el final antes de guardarse solo, con el esfuerzo que marque la corona.
    static var autoSaveDelay: Duration = .seconds(30)
    private var autoSave: Task<Void, Never>?

    /// El esfuerzo se elige después de mandar el cierre: el mismo cierre vuelve a salir, ahora con él, para que quede en el
    /// historial de Cénit y no solo en Salud.
    private func sendEffort(_ effort: EffortLevel?) {
        guard let effort, var item = finishItem else { return }
        finishItem = nil
        item.id = UUID()
        item.issuedAt = .now
        item.effort = effort.rawValue
        offlineFinishID = item.id
        WatchConnector.shared.enqueue(item)
    }

    /// El final se guarda solo (en Salud y en Cénit) si nadie toca nada; «Listo» lo hace antes y «No guardar» (con su
    /// pregunta) lo cancela.
    func scheduleAutoSave() {
        autoSave?.cancel()
        autoSave = Task { [weak self] in
            try? await Task.sleep(for: Self.autoSaveDelay)
            guard !Task.isCancelled, let self, self.finishedSummary != nil, !self.discardedOnWatch else { return }
            self.saveFinished(effort: self.finishEffort)
        }
    }

    /// Lo que se dice al guardar: sin permiso (las series sí quedan en Cénit), Salud no pudo, Salud guardó solo una parte,
    /// en el reloj o en Salud.
    private func closingOutcome(alone: Bool) -> WatchOutcome {
        if healthDenied { return .healthDenied }
        if healthSaveFailed { return .healthFailed }
        if healthStoppedAt != nil { return .healthIncomplete }
        return alone ? .savedOnWatch : .savedToHealth
    }

    /// «Otra serie» en «Terminaste» sin iPhone (antes de cerrar Salud): una más en el último ejercicio y de vuelta a la
    /// serie.
    func keepTrainingAfterDone() {
        guard offlineDone, var workout = offline, let slot = workout.session.logs.last?.ref.slot else { return }
        finishTimer?.cancel()
        autoSave?.cancel()
        offlineDone = false
        finishedOffline = false
        finishedSummary = nil
        guard workout.addSet(to: slot) != nil else { return }
        offline = workout
        detector.setProfile(profile(for: Self.state(of: workout)))
        persistRecovery()
        Haptics.play(.click)
    }

    /// «No guardar…» en el final con iPhone (ya preguntó). El iPhone descarta la sesión y contesta con su fin, que tira el
    /// entrenamiento de Salud del reloj; si no contesta, a los 10 minutos el reloj lo tira solo (nunca lo guarda). El aviso
    /// va por la cola segura (`transferUserInfo`, llega aunque el iPhone esté lejos) y se guarda para retomar; mientras el
    /// iPhone no lo confirma, la pantalla no lo da por hecho («Se descarta cuando tu iPhone esté cerca»).
    func discardFinished() {
        guard finishedSummary != nil, !finishedOffline else { return }
        autoSave?.cancel()
        autoSave = nil
        sendSafely(.action(.discard(workout: workoutID)))
        discardedOnWatch = true
        if phase == .finished {
            startFinishTimer(save: false)
            persistRecovery()
        }
        Haptics.play(.click)
        dismissFinished(outcome: .discardPending)
    }

    /// Una sesión muy corta: «No guardar». Con iPhone, él la descarta (y el reloj con él); sin iPhone, se descarta aquí. Con
    /// iPhone, igual que «No guardar…» del final (no se guarda en Salud aunque llegue el temporizador). Cada cierre dice qué
    /// pasó.
    func dontSaveShort() async {
        if askShort != nil {
            askShort = nil
            let alone = offline != nil
            if let workout = offline { WatchConnector.shared.enqueue(workout.discardItem()) } else { sendSafely(.action(.discard(workout: workoutID))) }
            prompt = nil
            finishedSummary = nil
            finishedOffline = false
            await end(save: false)
            // El iPhone se entera por la cola segura; hasta que lo confirme, «Por descartar».
            outcome = alone ? .discarded : .discardPending
            outcomeSummary = nil
            Haptics.play(.click)
        } else {
            discardFinished()
        }
    }

    /// Una sesión muy corta: «Guardar».
    func saveShort() async {
        if askShort != nil {
            askShort = nil
            if offline != nil { await finishOffline() } else { await finishAlone() }
        }
    }

    private func summary(name: String, start: Date, _ summary: WatchSetDisplay.Summary, at end: Date = .now) -> FinishedSummary {
        let average = builder?.statistics(for: HKQuantityType(.heartRate))?.averageQuantity()
            .map { Int($0.doubleValue(for: .count().unitDivided(by: .minute())).rounded()) }
        return FinishedSummary(routineName: name, minutes: Int(end.timeIntervalSince(start) / 60), summary: summary,
                               averageHeartRate: average, seconds: Int(end.timeIntervalSince(start)))
    }

    // MARK: Sin iPhone

    /// La rutina que el iPhone abre al empezar en el reloj; Libre es la clave vacía.
    private func startKey(on date: Date) -> String? {
        chosenRoutineKey == WatchSetDisplay.freeRoutineKey ? WatchSetDisplay.freeRoutineKey
            : WatchConnector.shared.routine(chosen: chosenRoutineKey, on: date)?.key
    }

    /// Elegir otra rutina en «Tus rutinas» (la de hoy si es la misma). «Empezar» abre esa, con o sin iPhone.
    func choose(_ routineKey: String) {
        guard phase == .idle || phase == .finished else { return }
        let today = WatchConnector.shared.routine(chosen: nil)?.key
        chosenRoutineKey = routineKey == today ? nil : routineKey
        Haptics.play(.click)
    }

    /// Empieza sin iPhone con la rutina elegida o la que toca hoy (si bajó alguna), o Libre.
    private func startOffline(at date: Date) {
        let connector = WatchConnector.shared
        let workout: OfflineWorkout
        if chosenRoutineKey == WatchSetDisplay.freeRoutineKey {
            workout = OfflineWorkout(freeNamed: WatchText.free, choices: connector.freeChoices(now: date),
                                     unit: connector.plan?.unit ?? .kilograms, startedAt: date)
        } else {
            guard let routine = connector.routine(chosen: chosenRoutineKey, on: date) else {
                // Sin rutina (el botón de Acción, o la del iPhone que no bajó) se entrena Libre con los básicos: nunca queda
                // Salud abierto sin nada que marcar.
                chosenRoutineKey = WatchSetDisplay.freeRoutineKey
                startOffline(at: date)
                return
            }
            workout = OfflineWorkout(routine: routine, unit: connector.plan?.unit ?? .kilograms, startedAt: date)
        }
        offline = workout
        // El reloj lleva la sesión hasta que el iPhone la tome (`adopt`), como con la copia.
        tookOver = true
        startedAlone = true
        offlineSince = .now
        detector.setProfile(profile(for: Self.state(of: workout)))
        persistRecovery()
    }

    /// La sesión del reloj con la forma del estado que manda el iPhone (para el perfil del motor y las pantallas).
    static func state(of workout: OfflineWorkout) -> WatchSessionState {
        let display = workout.display
        let exerciseKey = display.exerciseID
        return WatchSessionState(routineName: workout.routineName, current: display.ref, exerciseKey: exerciseKey,
                                 exerciseName: display.exercise, mobility: exerciseKey.map { WristMobility.guess(exerciseKey: $0) },
                                 weight: display.load.weight, plannedReps: display.load.reps, isTimed: display.seconds != nil,
                                 isResting: display.phase == .resting, isFinished: display.phase == .finished, display: display,
                                 workout: workout.workoutID)
    }

    /// El estado que manda ahora: el de la sesión del reloj (sin iPhone) o el del iPhone.
    var currentState: WatchSessionState? {
        if let offline {
            var state = offlineState ?? Self.state(of: offline)
            offlineState = state
            // Lo único que cambia con la hora: si «−30» todavía quita algo.
            if let rest = state.display?.rest { state.display?.canShortenRest = offline.canShortenRest(at: .now, rest: rest) }
            return state
        }
        guard var base = localState?.state ?? phoneState else { return nil }
        if let chosenWeight, base.display?.ref == chosenWeight.ref {
            base.weight = chosenWeight.kilograms
            base.display?.load.weight = chosenWeight.kilograms
            base.display?.needsWeight = nil
        }
        var state = pendingRestRequests.reduce(base) { state, request in request.preview(on: state) }
        let shortens = state.display?.shortensRest(at: .now)
        state.display?.canShortenRest = shortens
        return state
    }

    private func sendRestControl(_ change: WatchRestRequest.Change, display: WatchSetDisplay) {
        guard phoneState?.acknowledgedRestRequests != nil, let workout = currentState?.workout,
              let rest = display.rest else {
            // Una versión anterior del iPhone sigue entendiendo los botones.
            switch change {
            case .adjust(let seconds): send(.action(.extendRest(seconds: seconds)))
            case .skip: send(.action(.skipRest))
            }
            return
        }
        let request = WatchRestRequest(workout: workout, startedAt: rest.startedAt, nextSet: display.ref,
                                       pressedAt: .now, change: change, provisionalStart: localState != nil)
        pendingRestRequests.append(request)
        sendTap(.restControl(request))
    }

    private func reconcileRestRequests(_ state: WatchSessionState) {
        guard let acknowledgements = state.acknowledgedRestRequests else { return }
        let received = Set(acknowledgements)
        guard !pendingRestRequests.isEmpty else { return }
        if pendingRestRequests.contains(where: { received.contains($0.id) }) { localState = nil }
        pendingRestRequests.removeAll { received.contains($0.id) || $0.workout != state.workout }
    }

    /// Marca en la copia del iPhone (`replica`) lo que se acaba de mandar, para que el descanso salga ya.
    private func markLocally(reps: Int?, weight: Double? = nil, source: RepSource, at date: Date) {
        guard offline == nil, var copy = replica else { return }
        guard let last = copy.complete(reps: reps, weight: weight, source: source, at: date) else { return }
        let state = Self.state(of: copy)
        localState = (state, state.display?.setsProgress?.done ?? 0, date.addingTimeInterval(Self.localHold), last)
    }

    /// El iPhone ya tiene la serie (o pasó el tiempo): manda otra vez lo del iPhone.
    private func releaseLocal(at date: Date = .now) {
        guard let local = localState else { return }
        let phoneDone = phoneState?.display?.setsProgress?.done ?? 0
        if phoneDone >= local.done || date >= local.until || offline != nil { localState = nil }
    }

    private func forgetUnconfirmed() {
        unconfirmed = []
        chosenWeight = nil
        turningWeight = nil
    }

    /// La corrección de una serie que el iPhone todavía no confirma (o que ya tenía).
    private func noteCorrection(_ ref: SetRef, reps: Int, weight: Double? = nil) {
        if let index = unconfirmed.firstIndex(where: { $0.ref == ref }) {
            unconfirmed[index].reps = reps
            if let weight { unconfirmed[index].weight = weight }
            unconfirmed[index].corrected = true
            unconfirmed[index].sentAt = .now
            unconfirmed[index].queued = false
        } else {
            unconfirmed.append(Unconfirmed(ref: ref, reps: reps, weight: weight, at: .now, corrected: true))
        }
    }

    /// Llegó una copia del iPhone: lo que ya trae queda confirmado.
    private func confirm(with copy: OfflineWorkout) {
        unconfirmed.removeAll { sent in
            guard let log = copy.session.log(sent.ref) else { return false }
            // Con la serie allá y sin lo corregido pasado un rato, la cambió alguien en el iPhone: manda eso.
            var same = log.performance.reps == sent.reps && sent.weight.map { abs($0 - log.performance.weight) < 0.01 } ?? true
            // En un drop, las reps que corriges son las del último tramo.
            if log.kind == .drop, log.dropSegments.last?.reps == sent.reps { same = true }
            return !sent.corrected || same || Date.now.timeIntervalSince(sent.at) > Self.localHold * 4
        }
    }

    /// La copia del iPhone con lo que el reloj marcó y él no alcanzó a confirmar. Devuelve también lo que va a la cola.
    private func replicaWithUnconfirmed() -> (workout: OfflineWorkout, sent: [SetRef])? {
        guard var workout = replica else { return nil }
        for ref in pendingUndos where workout.lastLogged == ref {
            if let item = workout.undoLast() { WatchConnector.shared.enqueue(item) }
        }
        pendingUndos.removeAll()
        let wasResting = currentState?.isResting == true
        var sent: [SetRef] = []
        var added = false
        for mark in unconfirmed {
            let isNew = workout.session.log(mark.ref) == nil
            guard Self.put(mark, on: &workout) else { continue }
            if isNew { added = true }
            sent.append(mark.ref)
        }
        if added, !wasResting { workout.endRest() }
        if let chosenWeight, workout.session.current == chosenWeight.ref { workout.setWeight(chosenWeight.kilograms) }
        // Los toques del descanso que el iPhone no confirmó cuentan aquí.
        for request in pendingRestRequests { workout.apply(request) }
        pendingRestRequests.removeAll()
        forgetUnconfirmed()
        return (workout, sent)
    }

    /// Una serie marcada (o corregida) en el reloj, en esa copia. Devuelve si quedó.
    private static func put(_ mark: Unconfirmed, on workout: inout OfflineWorkout) -> Bool {
        // Un drop a medias: ese peso es el del último tramo, no el de la serie entera.
        let isDrop = workout.session.spec(mark.ref)?.kind == .drop
        let weight = isDrop && workout.session.inProgress == nil ? nil : mark.weight
        guard workout.session.log(mark.ref) == nil else {
            workout.review(mark.ref, weight.map { .correctedLoad(weight: $0, reps: mark.reps) } ?? .corrected(reps: mark.reps))
            return true
        }
        return workout.recover(mark.ref, reps: mark.seconds == nil ? mark.reps : nil, weight: mark.seconds == nil ? weight : nil,
                               seconds: mark.seconds, at: mark.at)
    }

    /// Lo marcado que se perdió en el camino con el iPhone al alcance: sale por la cola, que no se pierde. Si sí había llegado, el
    /// iPhone no lo duplica; y si él la cambió después, se queda lo suyo.
    private func queueUnconfirmed(at date: Date) {
        guard phase == .running, offline == nil, prompt == nil, var workout = replica else { return }
        for index in unconfirmed.indices where !unconfirmed[index].queued
            && date.timeIntervalSince(unconfirmed[index].sentAt) >= Self.unconfirmedWait {
            let mark = unconfirmed[index]
            guard Self.put(mark, on: &workout), var item = workout.item(for: mark.ref) else {
                // Hoy no cabe (la saltaste en el iPhone, o hay un drop a medias): se vuelve a ver más tarde.
                unconfirmed[index].sentAt = date
                continue
            }
            unconfirmed[index].queued = true
            item.issuedAt = mark.sentAt
            WatchConnector.shared.enqueue(item)
        }
    }

    /// Terminar el entrenamiento sin iPhone: el fin va a la cola y el reloj guarda su entrenamiento en Salud. Una muy corta
    /// pregunta antes («¿Guardar 40 s en Salud?»).
    func finishOffline() async {
        if let open = prompt { resolve(open.review) }
        guard var workout = offline else { return }
        let now = finishTime(of: workout.session)
        // Sin ninguna serie no se guarda nada ni se pregunta por Salud.
        if workout.session.logs.isEmpty {
            if !startedAlone { WatchConnector.shared.enqueue(workout.finish(at: now)) }
            await closeEmpty()
            return
        }
        // Se guarda siempre, también la muy corta; «No guardar» queda en el final. El reloj ya hizo esta rutina (el inicio
        // lo dice si el plan no se renovó).
        if workout.routineKey != WatchSetDisplay.freeRoutineKey { WatchConnector.shared.markDone(workout.routineKey, at: now) }
        let item = workout.finish(at: now)
        offlineFinishID = item.id
        finishItem = item
        finishedSummary = summary(name: workout.routineName, start: workout.startedAt, WatchSetDisplay.Summary(workout.session), at: now)
        WatchConnector.shared.enqueue(item)
        offline = workout
        finishedOffline = true
        scheduleAutoSave()
        await end(save: true, at: now)
    }

    /// La última serie sin iPhone lleva a «Terminaste» sin cerrar Salud todavía: «Otra serie» sigue entrenando; se guarda
    /// con «Guardar» o, si nadie toca, a los 10 minutos.
    private func finishOfflineIfDone() {
        guard let workout = offline, workout.isFinished, prompt == nil, !offlineDone else { return }
        guard !workout.session.logs.isEmpty else {
            Task { await finishOffline() }
            return
        }
        offlineDone = true
        finishedOffline = true
        finishedSummary = summary(name: workout.routineName, start: workout.startedAt, WatchSetDisplay.Summary(workout.session))
        finishTimer?.cancel()
        scheduleAutoSave()
    }

    /// Terminar sin series: sale sin guardar nada en Salud ni preguntar, y lo dice.
    private func closeEmpty() async {
        prompt = nil
        askShort = nil
        finishedSummary = nil
        finishedOffline = false
        await end(save: false)
        outcome = .noSets
        outcomeSummary = nil
        Haptics.play(.click)
    }

    // MARK: Movimiento

    private func startMotion(_ simulated: (any MotionFeed)?) {
        let feed: any MotionFeed
        if let simulated {
            feed = simulated
        } else if BatchedMotionFeed.isSupported {
            feed = BatchedMotionFeed()
        } else {
            feed = MotionManagerFeed()
        }
        self.feed = feed
        sensorOn = false
        feedIsSimulated = simulated != nil
        sensorName = "\(feed.sensor.rawValue) · \(Int(feed.sampleRate)) Hz"
        decimator = Decimator(from: feed.sampleRate, to: 50)
        detector = SetDetector(profile: profile(for: currentState))
        learned = WorkoutManager.makeLearned()
        recorder.begin(sensor: feed.sensor, sampleRate: feed.sampleRate, clockOffset: feed.clockOffset)
        syncSensor()
    }

    /// Prende o apaga el sensor según la pausa y lo que se usa (`MotionSensorPolicy`). Se llama con cada tic y al pausar o
    /// seguir. Al volver a prender, los detectores empiezan limpios (el hueco de la pausa no es quietud).
    private func syncSensor() {
        guard let feed else { return }
        let wanted = MotionSensorPolicy.isOn(paused: isPaused, marksAlone: Self.autoDetect, recording: recorder.isRecording,
                                             countsReps: WatchOptions.stored().countsReps && RepCountability.counts(currentState?.exerciseKey),
                                             simulated: feedIsSimulated)
        guard wanted != sensorOn else { return }
        sensorOn = wanted
        if wanted {
            decimator = Decimator(from: feed.sampleRate, to: 50)
            recorder.sensorRestarted()
            detector = SetDetector(profile: detector.profile)
            learned = WorkoutManager.makeLearned()
            lastUsedModel = nil
            feed.start { samples in
                Task { @MainActor in WorkoutManager.shared.ingest(samples) }
            }
        } else {
            feed.stop()
        }
    }

    /// Las series como van, marcadas en el reloj o en el iPhone (con lo que él todavía no confirma).
    private var recordedSession: WorkoutSession? { (offline ?? replicaWithUnconfirmed()?.workout)?.session }

    private func syncRecorder(_ last: WorkoutSession? = nil) {
        guard recorder.isRecording, let session = last ?? recordedSession else { return }
        recorder.sync(session.logs) { session.spec($0)?.reps }
    }

    /// `last`: la sesión que mandó el iPhone al terminar, si la trae.
    private func stopMotion(last: WorkoutSession? = nil) {
        syncRecorder(last)
        if sensorOn { feed?.stop() }
        sensorOn = false
        feed = nil
        let rejection = lastRejection
        recorder.finish(notes: rejection.map { "Último rechazo: \($0)" })
    }

    private func ingest(_ samples: [MotionSample]) {
        guard phase == .running, sensorOn, let feed else { return }
        recorder.willRun(usesModel: usesModel, profile: detector.profile)
        recorder.append(samples)
        syncRecorder()
        // Solo corre el detector que se usa. Al cambiar de uno a otro (otra muñeca), el que entra empieza limpio.
        let model = usesModel
        if model != lastUsedModel, lastUsedModel != nil {
            if model { learned = WorkoutManager.makeLearned() } else {
                detector = SetDetector(profile: detector.profile)
            }
        }
        lastUsedModel = model
        for raw in samples {
            guard let sample = decimator.push(raw) else { continue }
            let events = model ? (learned?.process(sample) ?? []) : detector.process(sample)
            for event in events {
                var count: SetCount?
                if model, case .setEnded(let set) = event { count = learned?.takeCount(of: set.id) }
                handle(event, clockOffset: feed.clockOffset, count: count)
            }
        }
        if !model { snapshot = detector.snapshot }
    }

    /// La serie que el reloj acaba de ver para `ref`, al tocar «Hecha». Si seguía abierta se cierra aquí, y así tampoco se
    /// marca otra vez al soltar la pesa.
    private func takeSeenSet(ref: SetRef, at now: Date) -> WatchSetReport? {
        defer { seen = nil }
        recorder.tapped(ref, at: now)
        if sensorOn, let feed {
            let events = usesModel ? (learned?.finish() ?? []) : detector.finish()
            for case .setEnded(let set) in events {
                seen = WatchSetReport(set, ref: ref, sampleClockOffset: feed.clockOffset)
                label(set, count: learned?.takeCount(of: set.id), state: currentState)
            }
        }
        guard let seen, seen.ref == ref, RepProposal.isFresh(end: seen.end, now: now) else { return nil }
        return seen
    }

    /// La serie queda en la grabación y su conteo empieza aparte. `count` nil: ya viene contada.
    private func label(_ set: DetectedSet, count: SetCount?, state: WatchSessionState?) {
        recorder.label(set, exerciseKey: state?.exerciseKey, weight: state?.weight, counting: count != nil)
        guard let count else { return }
        counting.insert(set.id)
        Task {
            let done = await runCount(count)
            countArrived(done.set, milliseconds: done.milliseconds)
        }
    }

    /// Llegó el conteo de una serie. Todo va por su `id`: si ya se hizo otra, se quitó o se terminó, no toca nada más, y
    /// nunca cambia un número que la persona ya puso.
    private func countArrived(_ set: DetectedSet, milliseconds: Double) {
        counting.remove(set.id)
        recorder.counted(set, milliseconds: milliseconds)
        watchLog.info("Serie contada: \(set.estimatedReps ?? -1) reps en \(Int(milliseconds)) ms")
        func fill(_ report: inout WatchSetReport) {
            report.estimatedReps = set.estimatedReps
            report.repConfidence = set.repConfidence
        }
        if let index = detected.firstIndex(where: { $0.id == set.id }) { fill(&detected[index].report) }
        if seen?.id == set.id { fill(&seen!) }
        if var report = waitingToMark, report.id == set.id {
            waitingToMark = nil
            seen = nil
            fill(&report)
            // Si en ese momento ya se marcó o se saltó, no se marca otra.
            if phase == .running, prompt == nil, let state = currentState, state.current == report.ref { detectedSet(report, state: state) }
            return
        }
        if let early = answeredEarly.removeValue(forKey: set.id) {
            var open = early.open
            _ = open.countArrived(open.isManual ? usable(set.estimatedReps, for: open.exerciseKey) : set.estimatedReps, proposal: .silent)
            compareQuietly(open, early.review, byTouch: early.byTouch)
        } else if var open = prompt, open.setID == set.id {
            let counted = open.isManual ? usable(set.estimatedReps, for: open.exerciseKey) : set.estimatedReps
            let changed = open.countArrived(counted, proposal: .make(counted: counted, planned: open.logged,
                                                                     exerciseKey: open.exerciseKey, trust: trust))
            prompt = open
            // Los botones ahora son otros: un toque que ya iba en camino no elige sin querer.
            if changed { primaryChanged() }
        }
    }

    /// Lo contado, si «Contar reps» está prendido y este ejercicio se puede contar.
    private func usable(_ counted: Int?, for key: String?) -> Int? {
        WatchOptions.stored().countsReps && RepCountability.counts(key) ? counted : nil
    }

    /// «Marcar solo»: se tocó otra cosa antes de que llegara el conteo. La serie se marca ya, con las reps del plan.
    private func markWaiting() {
        guard let report = waitingToMark else { return }
        waitingToMark = nil
        seen = nil
        guard let state = currentState, state.current == report.ref else { return }
        detectedSet(report, state: state)
        if let open = prompt { resolve(open.review) }
    }

    func handle(_ event: MotionEvent, clockOffset: TimeInterval, count: SetCount? = nil) {
        switch event {
        case .setStarted:
            break
        case .setEnded(let set):
            // Una serie por tiempo no se detecta; tampoco si la sesión ya se terminó.
            let state = currentState
            if let state, !state.detects { return }
            // Si quedaba una serie por confirmar, vale lo que se ve (como esperar los 8 s).
            if let open = prompt { resolve(open.review) }
            let report = WatchSetReport(set, ref: state?.current, sampleClockOffset: clockOffset)
            detected.insert(Detected(report: report), at: 0)
            watchLog.info("Serie detectada: \(Int(set.duration)) s, confianza \(set.confidence)")
            label(set, count: count, state: state)
            // Mientras el motor aprende, solo graba lo que vio; tú marcas "Hecha". Se guarda para comparar (o proponer) sus
            // reps en ese momento.
            guard Self.autoDetect else { seen = report; return }
            if count != nil {
                markWaiting()
                seen = report
                waitingToMark = report
                return
            }
            detectedSet(report, state: state)
        case .rejected(let start, let end, let reason):
            lastRejection = "\(reason.rawValue) (\(String(format: "%.0f", end - start)) s)"
        }
    }

    /// Una serie que contó el reloj: se marca (en el iPhone o en la sesión del reloj) y se pregunta "¿Fueron N reps?".
    func detectedSet(_ report: WatchSetReport, state: WatchSessionState?) {
        var report = report
        let key = state?.exerciseKey
        // Donde lo corriges seguido, el reloj se calla y solo marca el final; por dentro sigue comparando, para poder
        // recuperar la confianza.
        let quiet = trust.level(for: key) == .off ? report.estimatedReps : nil
        if quiet != nil { report.estimatedReps = nil }
        let planned = state?.display?.load.reps ?? state?.plannedReps ?? 0
        let reps = report.repsToLog(planned: planned)
        let quality = report.countQuality
        let exercise = state?.display?.exercise ?? state?.exerciseName
        let after = Self.confirmAfter(trust.autoConfirm(for: key))
        if var workout = offline {
            if workout.isPaused { pauseHealth(false) }
            guard let log = workout.complete(reps: reps, source: .watchAutomatic, at: report.end) else { return }
            offline = workout
            detector.setProfile(profile(for: Self.state(of: workout)))
            prompt = RepsPrompt(setID: report.id, ref: log.ref, logged: reps, weight: log.performance.weight, setEnd: report.end,
                                setNumber: log.ref.index + 1, shownAt: .now, quality: quality, alternative: report.estimatedReps,
                                exercise: exercise, exerciseKey: key, confirmAfter: after, counted: quiet)
        } else {
            send(.setDetected(report))
            markLocally(reps: reps, source: .watchAutomatic, at: report.end)
            prompt = RepsPrompt(setID: report.id, ref: state?.current, logged: reps, weight: state?.display?.load.weight ?? 0,
                                setEnd: report.end, setNumber: state?.display?.setNumber ?? (state?.current?.index ?? 0) + 1,
                                shownAt: .now, quality: quality, alternative: report.estimatedReps, exercise: exercise,
                                exerciseKey: key, confirmAfter: after, counted: quiet)
        }
        // Con duda, un toque doble: hay que mirar.
        Haptics.play(quality == .unsure ? .retry : .click)
    }

    /// Si la persona dejó de confiar en el conteo de este ejercicio.
    func countsOff(_ exerciseKey: String?) -> Bool { trust.level(for: exerciseKey) == .off }

    private func profile(for state: WatchSessionState?) -> MotionProfile {
        .standard(for: state?.mobility ?? .moving, sampleRate: 50)
    }

    // MARK: Revisión ("confirmar o corregir")

    func review(_ id: UUID, review: SetReview, shown: Int? = nil) {
        if let index = detected.firstIndex(where: { $0.id == id }) { detected[index].review = review }
        recorder.review(id, review: review, shown: shown)
        send(.review(setID: id, review: review))
    }

    /// La corona sobre "¿Fueron N reps?".
    func turnCrown(to reps: Int, byButton: Bool = false) {
        guard var open = prompt else { return }
        open.turnCrown(to: reps, at: .now, byButton: byButton)
        prompt = open
    }

    /// "Sí" (o los 8 s): lo que se ve. "Cambiar" llega con `RepsPrompt.review(weight:reps)`. `byTouch`: la persona lo tocó
    /// (no se confirmó sola). El conteo solo aprende de lo que alguien de verdad confirmó. `closing`: qué la cerró, solo para la
    /// grabación.
    func resolve(_ review: SetReview, byTouch: Bool = false, closing: MotionRecording.Answer.Closing = .interrupted) {
        guard let open = prompt else { return }
        prompt = nil
        if counting.contains(open.setID), review != .notASet { answeredEarly[open.setID] = (open, review, byTouch) }
        if let ref = open.ref {
            recorder.answered(ref, setID: open.setID, at: open.setEnd, review == .notASet ? nil : .init(open, review: review, closing: byTouch ? .button : closing))
        }
        defer {
            // Ya: si la app se cierra antes del siguiente tic, el archivo no debe decir que esta serie sigue en la pregunta.
            persistRecovery()
            if let waiting = deferredSnapshot { deferredSnapshot = nil; adopt(waiting) }
        }
        if open.isManual { resolveManual(open, review, byTouch: byTouch); return }
        // Lo que aprende el reloj: solo de las reps que contó.
        if open.quality != .notCounted, review != .notASet {
            trust.record(exerciseKey: open.exerciseKey, corrected: review.reps.map { $0 != open.logged } ?? false)
            trust.store(counter: Self.counter.version)
        } else {
            compareQuietly(open, review, byTouch: byTouch)
        }
        if review == .notASet { recorder.notASet(open.setID) }
        if var workout = offline, let ref = open.ref {
            workout.review(ref, review)
            offline = workout
            if review == .notASet {
                detector.setProfile(profile(for: Self.state(of: workout)))
            } else if let item = workout.item(for: ref) {
                WatchConnector.shared.enqueue(item)
            }
            if let index = detected.firstIndex(where: { $0.id == open.setID }) { detected[index].review = review }
            recorder.review(open.setID, review: review, shown: open.logged)
            finishOfflineIfDone()
        } else {
            self.review(open.setID, review: review, shown: open.logged)
        }
    }

    /// Lo que contó el reloj contra lo que la persona dejó, se le haya enseñado o no. Si se cerró sola, no dice nada.
    private func compareQuietly(_ open: RepsPrompt, _ review: SetReview, byTouch: Bool) {
        guard let counted = open.counted, review != .notASet, byTouch || review != .confirmed else { return }
        trust.record(exerciseKey: open.exerciseKey, corrected: (review.reps ?? open.logged) != counted)
        trust.store(counter: Self.counter.version)
    }

    /// "Listo" (o los segundos sin tocar) deja la serie; la corona corrige las reps; "Deshacer" la quita.
    private func resolveManual(_ open: RepsPrompt, _ review: SetReview, byTouch: Bool) {
        guard let ref = open.ref else { return }
        compareQuietly(open, review, byTouch: byTouch)
        if review == .notASet { recorder.notASet(open.setID) } else { recorder.review(open.setID, review: review, shown: open.logged) }
        if var workout = offline {
            workout.review(ref, review)
            offline = workout
            detector.setProfile(profile(for: Self.state(of: workout)))
            // La serie sale a la cola ya con sus reps (o no sale, si se deshizo).
            if review != .notASet, let item = workout.item(for: ref) { WatchConnector.shared.enqueue(item) }
            finishOfflineIfDone()
        } else {
            switch review {
            case .notASet:
                sendUndo(ref)
                unconfirmed.removeAll { $0.ref == ref }
            case .corrected(let reps):
                send(.action(.adjust(ref: ref, reps: reps)))
                noteCorrection(ref, reps: reps)
                if localState?.last.ref == ref { localState?.last.performance.reps = reps }
            case .correctedLoad(let weight, let reps):
                send(.action(.adjust(ref: ref, reps: reps, weight: weight)))
                noteCorrection(ref, reps: reps, weight: weight)
                if localState?.last.ref == ref { localState?.last.performance = SetPerformance(weight: weight, reps: reps) }
            case .confirmed: break
            }
            // La última serie esperaba a esta pregunta: ahora sí, el Fin.
            if finishAfterPrompt == ref {
                finishAfterPrompt = nil
                // Si en el iPhone ya siguieron con otra serie, no se termina.
                let next = phoneState?.current
                if review != .notASet, next == nil || next == ref { Task { await finishWorkout() } }
            }
        }
        if review == .notASet { Haptics.play(.click) }
    }

    /// Con iPhone, la última serie de la rutina: el iPhone espera a que se cierre «¿Cuántas reps?» para abrir el Fin.
    @ObservationIgnored private(set) var finishAfterPrompt: SetRef?

    // MARK: Botones

    /// Con iPhone, pero sin conexión con él: lo que se toque no llegaría. La pantalla lo dice y el toque vibra como error en
    /// vez de fingir que se guardó. Sin sesión de Salud no hay espejo, pero WatchConnectivity puede llegar igual: eso no es
    /// «sin conexión».
    var phoneUnreachable: Bool {
        offline == nil && phase == .running && !isMirrored && !WatchConnector.shared.isPhoneReachable
    }

    /// Sin iPhone al alcance los botones ya no se quedan muertos. Si hay copia de la sesión, el reloj la toma (como al
    /// cortarse la conexión) y el toque cuenta; lo hecho va a la cola y llega al iPhone al volver. Solo sin copia vibra el
    /// error.
    func canAct() -> Bool {
        markWaiting()
        guard phoneUnreachable else { return true }
        guard replica != nil else { return false }
        connectionLost()
        return !phoneUnreachable
    }

    /// "Hecha": la marca la persona. Después pregunta "¿Cuántas reps?": la corona corrige, "Listo" deja la serie y
    /// "Deshacer" la quita. Una serie por tiempo no pregunta.
    func completeManually() { completeManually(at: .now) }

    private func dropStepRedo(_ ref: SetRef, weight: Double) -> @MainActor () -> Void {
        { [weak self] in self?.completeDropStep(ref, weight: weight) }
    }

    /// Un tramo del drop que el iPhone no contestó («Bajar a 18 kg»). Si con él se cierra la serie, sale por la cola.
    private func completeDropStep(_ ref: SetRef, weight: Double) {
        guard var workout = offline, workout.session.current == ref else { return }
        let log = workout.complete(weight: weight, source: .manual, at: .now, wholeDrop: false)
        offline = workout
        detector.setProfile(profile(for: Self.state(of: workout)))
        persistRecovery()
        guard let log else { return }
        if let item = workout.item(for: log.ref) { WatchConnector.shared.enqueue(item) }
        finishOfflineIfDone()
    }

    private func completeManually(at instant: Date) {
        if let open = prompt { resolve(open.review); return }
        // La marca la persona: el conteo que falta es para su pregunta.
        waitingToMark = nil
        guard canAct() else { Haptics.play(.failure); return }
        let justSent = turningWeight != nil
        commitWeight()
        let state = currentState
        guard let display = state?.display, display.phase == .working, let ref = display.ref else { return }
        // Falta elegir el peso. No se guarda «0 kg» en silencio: la pantalla ya lo pide.
        if display.needsWeight == true { Haptics.play(.failure); return }
        // La serie que el motor no vio también queda en la grabación. Por tiempo, los segundos que de verdad duró (al
        // «Parar» antes); «Parar» en el 3-2-1 no marca nada.
        var seconds = display.seconds
        if let planned = display.seconds {
            guard let start = timedStart else { return }
            let duration = Self.timedDuration(start: start, now: instant, planned: planned)
            timedStart = nil
            timedSecond = nil
            guard let duration else { Haptics.play(.click); return }
            seconds = duration
        }
        // La que sigue (una superserie por tiempo sin descanso) espera su propio 3-2-1.
        timedStart = nil
        timedSecond = nil
        lastSkip = nil
        skippedSlot = nil
        let watched = display.seconds == nil ? takeSeenSet(ref: ref, at: instant) : nil
        let promptID = watched?.id ?? UUID()
        if watched == nil {
            recorder.missed(setID: promptID, reps: display.seconds == nil ? display.load.reps : nil,
                            exerciseKey: state?.exerciseKey, weight: state?.weight)
        }
        var weight = display.load.weight
        // Entre tramos del drop no se pregunta «¿Cuántas reps?»: solo después del último.
        let midDrop = display.dropWeights.map { (display.dropStep ?? 0) < $0.count - 1 } ?? false
        if var workout = offline {
            if workout.isPaused { pauseHealth(false) }
            let step = display.dropStep
            // «Bajar a 18 kg» marca un tramo por toque, como con iPhone; el último tramo cierra la serie.
            guard let log = workout.complete(source: .manual, at: .now, wholeDrop: false, seconds: seconds) else {
                guard step != nil, workout.display.dropStep != step else { return }
                offline = workout
                persistRecovery()
                Haptics.play(.success)
                return
            }
            offline = workout
            detector.setProfile(profile(for: Self.state(of: workout)))
            weight = log.performance.weight
            if display.seconds != nil {
                // Por tiempo: sin pregunta, directo a la cola.
                if let item = workout.item(for: log.ref) { WatchConnector.shared.enqueue(item) }
                finishOfflineIfDone()
            }
        } else {
            let asks = display.seconds == nil && !midDrop
            // Marcar en pausa la quita, como en el iPhone: también Salud.
            if pendingPause?.on ?? isPaused {
                if pendingPause != nil { pendingPause = (false, .now) }
                pauseHealth(false)
            }
            var copy = replica
            let isLast = asks && copy?.session.current == ref && copy?.complete(source: .manual, at: .now) != nil && copy?.isFinished == true
            finishAfterPrompt = isLast ? ref : nil
            // El iPhone no ha devuelto el peso de la corona: va otra vez, para que registre el que se ve.
            if !justSent, let chosenWeight, chosenWeight.ref == ref { send(.action(.setWeight(chosenWeight.kilograms, ref: ref))) }
            sendTap(.complete(ref: ref, seconds: display.seconds == nil ? nil : seconds, holdsFinish: isLast ? true : nil),
                    redo: midDrop ? dropStepRedo(ref, weight: weight) : nil)
            if !midDrop {
                unconfirmed.append(Unconfirmed(ref: ref, reps: display.load.reps, weight: weight,
                                               seconds: display.seconds == nil ? nil : seconds, at: .now))
            }
            if asks { markLocally(reps: nil, weight: display.dropWeights == nil ? weight : nil, source: .manual, at: .now) }
            chosenWeight = nil
        }
        if display.seconds == nil, !midDrop {
            // En la misma pantalla de siempre, lo que contó el reloj, si en este ejercicio ya se ganó decirlo.
            let key = state?.exerciseKey ?? display.exerciseID
            let counted = usable(watched?.estimatedReps, for: key)
            let proposal = RepProposal.make(counted: counted, planned: display.load.reps, exerciseKey: key, trust: trust)
            var alternative: Int?
            if case .differs(let reps) = proposal { alternative = reps }
            prompt = RepsPrompt(setID: promptID, ref: ref, logged: display.load.reps, weight: weight, setEnd: .now,
                                setNumber: display.setNumber, shownAt: .now, quality: alternative == nil ? .notCounted : .unsure,
                                alternative: alternative, exercise: display.exercise, exerciseKey: key,
                                confirmAfter: Self.confirmAfter(Self.manualConfirm), isManual: true, counted: counted, showsCount: proposal != .silent)
        } else if let dot = display.dots.firstIndex(of: .current) {
            // La serie por tiempo se queda un momento con su punto lleno y "✓ Serie N".
            var done = display
            done.dots[dot] = .done
            marked = Marked(display: done, setNumber: done.setNumber, dot: dot, at: .now)
        }
        Haptics.play(.success)
    }

    /// "¿Cuántas reps?" después de "Hecha" se cierra sola en 3 s (tocar la corona vuelve a contar).
    static let manualConfirm: TimeInterval = 3

    /// Con VoiceOver, la pregunta espera a que se oiga (`RepsPrompt.voiceOverConfirm`).
    private static func confirmAfter(_ seconds: TimeInterval) -> TimeInterval {
        RepsPrompt.confirmAfter(seconds, voiceOver: WKAccessibilityIsVoiceOverRunning())
    }

    /// "Deshacer la última". Sin iPhone se quita también de la cola. «Deshacer» con iPhone. Si no contesta, se quita al
    /// tomar la copia, antes de poner lo que se marcó después.
    private func sendUndo(_ ref: SetRef?) {
        if let ref { pendingUndos.append(ref) }
        sendTap(.undo(ref: ref))
    }

    /// «Deshacer» un salto que el iPhone no contestó.
    private func unskip(_ slot: String) {
        guard var workout = offline, workout.unskipExercise(slot) else { return }
        offline = workout
        planChanged = true
        skippedSlot = nil
        lastSkip = nil
        detector.setProfile(profile(for: Self.state(of: workout)))
        persistRecovery()
    }

    func undoLast() {
        // Con "¿Cuántas reps?" abierto, deshacer es quitar esa serie.
        if let open = prompt, open.isManual { resolve(open.notASet); return }
        if let open = prompt { resolve(open.review) }
        guard canAct() else { Haptics.play(.failure); return }
        // Justo después de «Saltar ejercicio», «Deshacer» lo regresa (con iPhone, el iPhone deshace su salto).
        if let slot = skippedSlot {
            skippedSlot = nil
            let skip = lastSkip
            lastSkip = nil
            if var workout = offline {
                // Si después cambió algo más (una pausa, otra serie), solo se quita el salto.
                if let skip, skip.after == workout { workout = skip.before } else { workout.unskipExercise(slot) }
                offline = workout
                planChanged = true
                detector.setProfile(profile(for: Self.state(of: workout)))
                persistRecovery()
            } else {
                // Con su lugar: si el iPhone ya no puede regresarlo, no quita una serie en vez del salto.
                unanswered.removeAll { $0.skips == slot }
                sendTap(.undo(ref: nil, skippedSlot: slot)) { [weak self] in self?.unskip(slot) }
            }
            Haptics.play(.click)
            return
        }
        if var workout = offline {
            guard let item = workout.undoLast() else { return }
            offline = workout
            detector.setProfile(profile(for: Self.state(of: workout)))
            WatchConnector.shared.enqueue(item)
        } else {
            let last = localState?.last.ref ?? unconfirmed.last?.ref ?? replica?.lastLogged
            sendUndo(last)
            unconfirmed.removeAll { $0.ref == last }
        }
        Haptics.play(.click)
    }

    /// CORREGIR-A: la última serie hecha, lista para corregir su peso y sus reps. Nil si no hay, si lo último fue saltar un
    /// ejercicio («Deshacer» lo regresa) o si no se corrige con un peso y unas reps: por tiempo, un drop, o con ayuda de la
    /// máquina (su peso es negativo).
    var lastSet: RepsPrompt? {
        guard skippedSlot == nil, let session = (offline ?? replica)?.session, session.inProgress == nil,
              let log = localState?.last ?? session.logs.last, !log.kind.isTimed, log.kind != .drop,
              log.performance.weight >= 0 else { return nil }
        // Como la cuenta la pantalla: las de calentamiento aparte.
        let sets = session.exercises.first { $0.id == log.ref.slot }?.sets ?? []
        let number = sets.prefix(log.ref.index + 1).count { ($0.kind == .warmup) == (log.kind == .warmup) }
        return RepsPrompt(setID: UUID(), ref: log.ref, logged: log.performance.reps, weight: log.performance.weight,
                          setEnd: log.completedAt, setNumber: max(number, 1), shownAt: .now, quality: .notCounted, isManual: true)
    }

    /// CORREGIR-A: aplica lo corregido a esa serie (o la quita). Sin iPhone, la serie corregida vuelve a la cola.
    func correct(_ last: RepsPrompt, _ review: SetReview) {
        guard review != .confirmed, let ref = last.ref else { return }
        guard canAct() else { Haptics.play(.failure); return }
        if var workout = offline {
            if review == .notASet {
                guard workout.lastLogged == ref, let item = workout.undoLast() else { return }
                offline = workout
                WatchConnector.shared.enqueue(item)
            } else {
                workout.review(ref, review)
                offline = workout
                if let item = workout.item(for: ref) { WatchConnector.shared.enqueue(item) }
            }
            detector.setProfile(profile(for: Self.state(of: workout)))
            persistRecovery()
        } else if review == .notASet {
            sendUndo(ref)
            unconfirmed.removeAll { $0.ref == ref }
        } else {
            let reps = review.reps ?? last.logged
            let weight = review.weight ?? last.weight
            send(.action(.adjust(ref: ref, reps: reps, weight: weight)))
            noteCorrection(ref, reps: reps, weight: weight)
            // Lo corregido se ve al volver a abrir, sin esperar a que el iPhone conteste.
            replica?.review(ref, review)
            if localState?.last.ref == ref { localState?.last.performance = SetPerformance(weight: weight, reps: reps) }
        }
        Haptics.play(.click)
    }

    /// El botón blanco de la pantalla de ahora (botón de Acción): "Listo"/"Sí", "Saltar" el descanso o "Hecha".
    func primaryAction() {
        guard acceptsPrimary() else { return }
        if let open = prompt { resolve(open.review, closing: .button); return }
        guard let display = currentState?.display else { return }
        switch display.phase {
        case .resting: skipRest()
        case .working:
            // Serie por tiempo: «Empezar» da el 3-2-1; después, «Hecha».
            if display.seconds != nil, timedStart == nil { startTimed() } else { completeManually() }
        case .finished, .choosing: break
        }
    }

    /// Cambió la pantalla y su botón principal es otro: no acepta toques (ni el doble toque) un momento.
    func primaryChanged(at date: Date = .now) { primaryReadyAt = date.addingTimeInterval(WatchMetrics.primaryRespite) }
    func acceptsPrimary(at date: Date = .now) -> Bool { date >= primaryReadyAt }
    /// El botón principal de cualquier pantalla, con su respiro.
    func guarded(_ action: () -> Void) {
        guard acceptsPrimary() else { return }
        action()
    }

    /// El botón secundario de la pregunta. Después de «Hecha» es «Deshacer»; con duda, la otra opción; si no, «Cambiar»
    /// (devuelve lo que se edita). Cae donde estaba «Hecha»: un segundo toque sin querer no quita la serie.
    func promptSecondary(_ shown: RepsPrompt) -> RepsPrompt? {
        guard acceptsPrimary(), let open = prompt, open.id == shown.id else { return nil }
        if open.isManual, open.quality != .unsure {
            resolve(open.notASet)
        } else if open.quality == .unsure, let alternative = open.alternative {
            turnCrown(to: alternative, byButton: true)
            if let open = prompt { resolve(open.review, byTouch: true) }
        } else {
            return open
        }
        return nil
    }

    /// El botón de Acción hace lo del botón principal que se ve; en un final o una pregunta (guardar, descartar, terminar)
    /// no hace nada, salvo confirmar lo seguro («Listo»).
    func actionButton() {
        guard acceptsPrimary(), askShort == nil, finishedSummary == nil, !isFinishing else { return }
        if outcome != nil, phase != .running { dismissOutcome(); return }
        if canContinueOnWatch { continueOnWatch(); return }
        if leftover != nil { Task { await resumeLeftover() }; return }
        guard phase == .running else { return }
        if prompt != nil { primaryAction(); return }
        if isPaused { togglePause(); return }
        guard let display = currentState?.display, display.phase == .working || display.phase == .resting else { return }
        primaryAction()
    }

    /// «Empezar» del reloj (o el botón de Acción) sin rutina empieza Libre con los básicos.
    private var requestingStart = false

    func startFromWatch() async {
        guard !requestingStart, phase == .idle || phase == .finished else { return }
        requestingStart = true
        defer { requestingStart = false }
        let initialPhase = phase
        if chosenRoutineKey == nil, WatchConnector.shared.routine(chosen: nil) == nil {
            chosenRoutineKey = WatchSetDisplay.freeRoutineKey
        }
        await requestAuthorization()
        guard phase == initialPhase, !Task.isCancelled else { return }
        await start(fromPhone: false)
    }

    /// Lo que importa del iPhone en la pantalla de la serie: "Sin conexión" o, los primeros segundos sin iPhone, "Se guarda
    /// en tu reloj".
    func notice(at date: Date) -> WatchScreens.Notice? {
        if phoneUnreachable || waitsForPhone, phoneState != nil { return .unreachable }
        // Sin permiso de Salud, se dice los primeros segundos (y al final).
        if healthDenied, let start = workoutStart, date.timeIntervalSince(start) < WatchMetrics.noticeSeconds { return .healthDenied }
        // Salud dejó de medir (otra app tomó el entrenamiento): eso, y no «Se guarda en tu reloj».
        if let stopped = healthStoppedAt, date.timeIntervalSince(stopped) < WatchMetrics.noticeSeconds { return .healthStopped }
        // El iPhone contestó tarde y sigue su sesión.
        if let followed = followedPhoneAt, date.timeIntervalSince(followed) < WatchMetrics.noticeSeconds { return .followsPhone }
        // «Otra serie» se ve.
        if let added = setAddedAt, date.timeIntervalSince(added) < WatchMetrics.noticeSeconds { return .setAdded }
        if let since = offlineSince, date.timeIntervalSince(since) < WatchMetrics.noticeSeconds { return .savedOnWatch }
        return nil
    }

    /// El ejercicio de ahora (para "Otra serie" y "Saltar"): el de la serie que toca.
    var currentSlot: String? { currentState?.display?.ref?.slot }

    /// "Otra serie": una más en el ejercicio de ahora.
    func addSet() {
        guard let slot = currentSlot else { return }
        guard canAct() else { Haptics.play(.failure); return }
        if var workout = offline {
            guard workout.addSet(to: slot) != nil else { return }
            offline = workout
            planChanged = true
        } else {
            sendTap(.addSet(slot: slot, id: UUID())) { [weak self] in self?.addSet() }
        }
        setAddedAt = .now
        Haptics.play(.click)
    }

    /// "Saltar ejercicio".
    func skipExercise() {
        if let open = prompt { resolve(open.review) }
        guard let slot = currentSlot else { return }
        guard canAct() else { Haptics.play(.failure); return }
        if var workout = offline {
            let before = workout
            workout.skipExercise(slot)
            lastSkip = (before, workout)
            offline = workout
            planChanged = true
            detector.setProfile(profile(for: Self.state(of: workout)))
            finishOfflineIfDone()
        } else {
            sendTap(.skipExercise(slot: slot), skips: slot) { [weak self] in
                if self?.currentSlot == slot { self?.skipExercise() }
            }
        }
        skippedSlot = slot
        Haptics.play(.click)
    }

    /// «Deshacer» tiene algo que deshacer: una serie hecha o el ejercicio recién saltado.
    var canUndo: Bool { (currentState?.display?.setsProgress?.done ?? 0) > 0 || skippedSlot != nil }

    /// Ya pasó el momento de "✓ Serie N".
    func clearMarked(at date: Date) {
        if let marked, date.timeIntervalSince(marked.at) >= WatchMetrics.markedSeconds { self.marked = nil }
    }

    /// La corona antes de la serie: el peso en kilos.
    func setWeight(_ kilograms: Double) {
        if var workout = offline {
            workout.setWeight(kilograms)
            offline = workout
        } else {
            let ref = currentState?.display?.ref
            if let ref { chosenWeight = (ref, kilograms, .now) }
            send(.action(.setWeight(kilograms, ref: ref)))
        }
    }

    /// La corona gira: este es el peso que se ve. Se manda al soltarla (`commitWeight`).
    func turnWeight(to kilograms: Double) { turningWeight = (currentState?.display?.ref, kilograms) }

    /// El peso de la corona que falta por mandar. «Hecha» y «Seguir» lo mandan antes: se marca lo que se ve.
    func commitWeight() {
        guard let turning = turningWeight else { return }
        turningWeight = nil
        guard turning.ref == currentState?.display?.ref else { return }
        setWeight(turning.kilograms)
    }

    /// La rutina en la muñeca.
    func startExercise(_ slot: String) {
        if let open = prompt { resolve(open.review) }
        if var workout = offline {
            guard workout.startExercise(slot) else { return }
            offline = workout
            detector.setProfile(profile(for: Self.state(of: workout)))
        } else {
            sendTap(.startExercise(slot: slot)) { [weak self] in self?.startExercise(slot) }
        }
        Haptics.play(.click)
    }

    /// En pausa (lo dice el iPhone, o la sesión del reloj sin iPhone).
    var isPaused: Bool { currentState?.display?.clockPausedAt != nil && currentState?.display?.phase != .finished }

    /// Con o sin iPhone se pausa y se sigue (sin iPhone, en la sesión del reloj; también la copia que llegó en pausa).
    /// Sin sesión que mostrar («Conectando», «Sin conexión») no hay qué pausar.
    var canTogglePause: Bool { phase == .running && currentState?.display != nil }

    /// «Descartar» solo existe sin iPhone y con la sesión que empezó el reloj (la del iPhone se descarta en el iPhone).
    var canDiscard: Bool { phase == .running && offline != nil && startedAlone }

    /// "Pausar" y "Seguir": el entrenamiento de Salud también se pausa.
    func togglePause() {
        timedStart = nil
        if var workout = offline {
            if workout.isPaused {
                // También la copia que llegó en pausa al cortarse la conexión.
                resumeOfflineIfPaused(at: .now)
                return
            }
            // «Pausar» sin iPhone: la sesión del reloj y su entrenamiento de Salud.
            if let open = prompt { resolve(open.review) }
            guard !workout.isPaused else { return }
            pauseOffline(true, at: .now)
            Haptics.play(.click)
            return
        }
        guard canAct() else { Haptics.play(.failure); return }
        // Si el iPhone no ha contestado, un segundo toque es lo contrario del primero.
        let on = !(pendingPause?.on ?? isPaused)
        pendingPause = (on, .now)
        pauseHealth(on)
        sendTap(on ? .pause : .resume)
        syncSensor()
        Haptics.play(.click)
    }

    /// La pantalla y Salud, siempre juntas.
    private func pauseOffline(_ on: Bool, at date: Date) {
        guard var workout = offline else { return }
        if on { workout.pause(at: date) } else { workout.resume(at: date) }
        offline = workout
        pauseHealth(workout.isPaused)
        persistRecovery()
        syncSensor()
    }

    /// El entrenamiento de Salud, en pausa o corriendo.
    private func pauseHealth(_ on: Bool) {
        if on {
            if session?.state == .running { session?.pause() }
        } else if healthPaused || session?.state == .paused {
            session?.resume()
        }
        healthPaused = on
    }

    /// Sin iPhone, la copia que llegó en pausa sigue (al tocar «Seguir» o al marcar una serie, como en el iPhone), y el
    /// entrenamiento de Salud vuelve a sumar.
    private func resumeOfflineIfPaused(at date: Date) {
        guard var workout = offline, workout.resume(at: date) else { return }
        offline = workout
        pauseHealth(false)
        syncSensor()
        Haptics.play(.click)
    }

    /// «Descartar» sin iPhone. El entrenamiento de Salud se tira y lo que ya había salido de la cola se quita del historial
    /// del iPhone al llegar (`WatchOfflineItem.Kind.discarded`).
    func discardOffline() async {
        guard canDiscard, let workout = offline else { return }
        prompt = nil
        WatchConnector.shared.enqueue(workout.discardItem())
        finishedSummary = nil
        finishedOffline = false
        await end(save: false)
        // Todo cierre dice qué pasó.
        outcome = .discarded
        outcomeSummary = nil
        Haptics.play(.click)
    }

    /// "Terminar": sin iPhone guarda aquí; con iPhone, el iPhone abre el Fin y el reloj espera su "Guardar".
    func finishWorkout() async {
        // Una pregunta que quedó abierta después del final no abre otro.
        guard phase == .running || phase == .starting, !isEnding else { return }
        markWaiting()
        if offline != nil {
            await finishOffline()
        } else if phoneState == nil || (!isMirrored && !WatchConnector.shared.isPhoneReachable) {
            // Sin iPhone y sin copia de su sesión, o el iPhone no abrió ninguna: el reloj guarda lo suyo en Salud (el iPhone
            // no duplica: se queda con este). «Terminar» siempre termina, por el final.
            await finishAlone()
        } else {
            if let open = prompt { resolve(open.review) }
            // «Terminar» no se queda esperando en silencio: el reloj sale de la sesión y dice «Terminando…» mientras el
            // iPhone contesta. El aviso se repite cada 5 s por si se perdió (el iPhone ignora el repetido); si no contesta,
            // la salida es terminar en el reloj.
            finishRequestedAt = .now
            send(.action(.finish))
            finishResend?.cancel()
            finishResend = Task { [weak self] in
                for attempt in 1...6 {
                    try? await Task.sleep(for: Self.finishRetry)
                    guard let self, !Task.isCancelled, self.isFinishing else { return }
                    // Se cortó, o nadie contestó en 30 s: ya confirmaste «Terminar», así que termina aquí. Con la muñeca abajo se
                    // quedaba midiendo hasta que volvieras a mirar.
                    if self.offline != nil || attempt == 6 {
                        Task { await self.finishOnWatch() }
                        return
                    }
                    self.send(.action(.finish))
                }
            }
        }
    }

    /// Terminó en el reloj y espera a que el iPhone lo confirme (con su Fin llega la pantalla final).
    private(set) var finishRequestedAt: Date?
    private var finishResend: Task<Void, Never>?
    /// Cada cuánto se repite «Terminar» (las pruebas lo acortan).
    static var finishRetry: Duration = .seconds(5)

    /// La hora del fin: cuando confirmaste «Terminar», no cuando se dejó de esperar al iPhone.
    private func finishTime(of session: WorkoutSession?) -> Date {
        guard let finishRequestedAt else { return .now }
        return max(finishRequestedAt, session?.logs.map(\.completedAt).max() ?? finishRequestedAt)
    }

    var isFinishing: Bool {
        finishRequestedAt != nil && phase == .running && currentState?.isFinished != true
    }

    /// La salida de «Terminando…» si el iPhone no contesta: el reloj guarda su entrenamiento en Salud (el iPhone no duplica:
    /// el del reloj es el bueno) y el aviso que ya salió cierra la sesión del iPhone cuando le llegue.
    func finishOnWatch() async {
        guard phase == .running || phase == .starting, !isEnding else { return }
        // Mientras esperaba, el reloj ya tomó su copia: esa tiene todo. La última del iPhone no trae lo que él no confirmó, y
        // cerrar con ella le borraba esa serie.
        if offline != nil { await finishOffline() } else { await finishAlone() }
    }

    /// Terminar sin el iPhone (no contestó o no hay su sesión) pasa también por el final: lo hecho, el esfuerzo y, si fue
    /// muy corta, la pregunta antes de guardar. Lo hecho sale de la copia de la sesión del iPhone (o de su último estado).
    /// Se guarda en Salud desde el reloj; el aviso de terminar que ya salió cierra la sesión del iPhone al llegar.
    private func finishAlone() async {
        finishResend?.cancel()
        if let open = prompt { resolve(open.review) }
        let taken = replicaWithUnconfirmed()
        let end = finishTime(of: taken?.workout.session)
        finishRequestedAt = nil
        // Sin ninguna serie no se guarda nada ni se pregunta por Salud.
        let anyDone = taken.map { !$0.workout.session.logs.isEmpty } ?? ((phoneState?.display?.setsProgress?.done ?? 0) > 0)
        guard anyDone else {
            await closeEmpty()
            return
        }
        // El iPhone se entera por la cola segura, con todo lo hecho: su sesión no se queda abierta.
        if let taken {
            var workout = taken.workout
            for ref in taken.sent { if let item = workout.item(for: ref) { WatchConnector.shared.enqueue(item) } }
            let item = workout.finish(at: end)
            offlineFinishID = item.id
            finishItem = item
            WatchConnector.shared.enqueue(item)
        }
        let start = workoutStart ?? replica?.startedAt ?? phoneState?.display?.clockStart ?? .now
        // La muy corta también se guarda; «No guardar» queda en el final.
        let name = replica?.routineName ?? phoneState?.routineName ?? ""
        let done = taken.map { WatchSetDisplay.Summary($0.workout.session) } ?? phoneState?.display?.summary
            ?? WatchSetDisplay.Summary(sets: phoneState?.display?.setsProgress?.done ?? 0, volume: 0)
        finishedSummary = summary(name: name, start: start, done, at: end)
        finishedOffline = true
        scheduleAutoSave()
        await self.end(save: true, at: end)
    }

    /// El aviso del sistema para el fin del descanso, solo si Salud no tiene la app despierta y el reloj lleva la sesión.
    private func syncRestNotice() {
        var due: Date?
        if session == nil, phase == .running, persistsRecovery, let offline, !offline.isPaused, let end = offline.rest?.endsAt, end > .now {
            due = end
        }
        guard due != restNoticeAt else { return }
        restNoticeAt = due
        if let due { restNotice.schedule(at: due) } else { restNotice.cancel() }
    }

    /// Empezó en el iPhone y no contesta. «Seguir en el reloj» sigue solo con la rutina que bajó (o Libre, con los básicos,
    /// si no bajó ninguna): lo hecho va a la cola, como sin iPhone.
    var canContinueOnWatch: Bool { phase == .running && offline == nil && phoneState == nil && phoneSilent }

    func continueOnWatch() {
        guard canContinueOnWatch else { return }
        stateRequests?.cancel()
        phoneSilent = false
        // Si se pausó mientras esperaba, Salud vuelve a medir.
        pauseHealth(false)
        let start = workoutStart ?? .now
        startOffline(at: start)
        if offline == nil {
            chosenRoutineKey = WatchSetDisplay.freeRoutineKey
            startOffline(at: start)
        }
        startedOnWatch = true
        Haptics.play(.click)
    }

    /// «Salir sin guardar»: no queda nada en Salud ni en Cénit.
    func exitWithoutSaving() async {
        guard canContinueOnWatch else { return }
        // El iPhone se entera por la cola segura (`transferUserInfo`, llega cuando esté cerca) y descarta la sesión que
        // empezó; mientras no lo confirma, se dice «Por descartar», sin afirmar que allá ya se descartó.
        sendSafely(.action(.discard(sentAt: .now)))
        await end(save: false)
        outcome = .discardPending
        outcomeSummary = nil
        Haptics.play(.click)
    }

    /// "+30" y "−30". «−30» no baja de «ya» ni de 2:00 en una pesada; el iPhone lo cuida igual.
    func extendRest(by seconds: Int = 30) {
        guard let display = currentState?.display, display.phase == .resting else { return }
        guard canAct() else { Haptics.play(.failure); return }
        if seconds < 0, display.canShortenRest == false { Haptics.play(.failure); return }
        if var workout = offline {
            workout.extendRest(by: seconds, at: .now)
            offline = workout
        } else {
            sendRestControl(.adjust(seconds: seconds), display: display)
        }
        Haptics.play(.click)
    }

    func shortenRest() { extendRest(by: -30) }

    /// CAMBIAR-A: el ejercicio que toca, solo hoy, por uno de los que propone el iPhone. Lo ya hecho se queda.
    func canReplace(_ key: String?) -> Bool {
        phase == .running && key != nil && currentState?.display?.exerciseID == key && currentState?.display?.dropStep ?? 0 == 0
    }

    @discardableResult
    func replaceExercise(_ key: String, with swap: WatchSwap) -> Bool {
        if let open = prompt { resolve(open.review) }
        guard canReplace(key), let slot = currentSlot, canAct() else { Haptics.play(.failure); return false }
        timedStart = nil
        chosenWeight = nil
        if var workout = offline {
            guard workout.replaceExercise(slot, with: swap) != nil else { Haptics.play(.failure); return false }
            offline = workout
            planChanged = true
            detector.setProfile(profile(for: Self.state(of: workout)))
            persistRecovery()
        } else {
            sendTap(.replaceExercise(slot: slot, key: swap.key)) { [weak self] in self?.replaceExercise(key, with: swap) }
        }
        skippedSlot = nil
        lastSkip = nil
        Haptics.play(.success)
        return true
    }

    /// Libre: el ejercicio que se eligió en el reloj.
    func addExercise(_ key: String) {
        guard canAct() else { Haptics.play(.failure); return }
        if var workout = offline {
            workout.addExercise(key: key)
            offline = workout
            planChanged = true
            detector.setProfile(profile(for: Self.state(of: workout)))
            persistRecovery()
        } else {
            sendTap(.addExercise(key: key, id: UUID())) { [weak self] in self?.addExercise(key) }
        }
        Haptics.play(.click)
    }

    /// Serie por tiempo: el 3-2-1 (un clic por número) y luego la serie corre; al acabar, se marca sola.
    static func timedDuration(start: Date, now: Date, planned: Int) -> Int? {
        let elapsed = now.timeIntervalSince(start) - timedLeadIn
        guard elapsed > 0, planned > 0 else { return nil }
        return min(planned, max(1, Int(elapsed.rounded())))
    }

    private func invalidateTimerIfNeeded() {
        if timerSeries != nil, timedStart == nil {
            timerSeries = nil
            timedSecond = nil
        }
    }

    func startTimed() {
        timedStart = .now
        timedSecond = nil
        Haptics.play(.start)
    }

    private func timedHaptics(at date: Date) {
        guard let start = timedStart, let display = currentState?.display, display.phase == .working,
              let seconds = display.seconds else {
            timedStart = nil
            return
        }
        let lead = Self.timedLeadIn - date.timeIntervalSince(start)
        let left = lead > 0 ? lead : Double(seconds) - (date.timeIntervalSince(start) - Self.timedLeadIn)
        let second = Int(left.rounded(.up))
        if lead > 0 || left <= 3, second > 0, second != timedSecond {
            timedSecond = second
            Haptics.play(.click)
        } else if lead <= 0, timedSecond != nil, timedSecond! > 0, left > 3 {
            timedSecond = nil
        }
        if lead <= 0, left <= 0 {
            completeManually(at: date)
        }
    }

    /// "Saltar" el descanso.
    func skipRest() {
        guard prompt == nil, let display = currentState?.display, display.phase == .resting else { return }
        guard canAct() else { Haptics.play(.failure); return }
        commitWeight()
        // Lo saltó la muñeca: no hace falta avisarle con otra vibración.
        restCountdown.silence(currentState?.display?.rest?.endsAt)
        if var workout = offline {
            workout.endRest()
            offline = workout
        } else {
            sendRestControl(.skip, display: display)
        }
        Haptics.play(.click)
    }

    /// Cada medio segundo: confirma solo a los 8 s y, sin iPhone, cierra el descanso que terminó.
    private func startClock() {
        clockTask?.cancel()
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                // Cerca del final del descanso el reloj despierta justo en cada segundo y en el cero, no hasta medio segundo
                // tarde.
                let wait = self?.nextTickDelay(at: .now) ?? 0.5
                do { try await Task.sleep(for: .seconds(wait)) }
                catch { return }
                guard !Task.isCancelled, let self else { return }
                self.tick(at: .now)
            }
        }
    }

    func tick(at date: Date) {
        if let oldest = pendingRestRequests.first, date.timeIntervalSince(oldest.pressedAt) >= Self.restRequestTimeout {
            pendingRestRequests.removeAll { date.timeIntervalSince($0.pressedAt) >= Self.restRequestTimeout }
        }
        if let open = prompt, open.isDue(at: date) { resolve(open.review, closing: .timeout) }
        restHaptics(at: date)
        if timerSeries != nil { timedHaptics(at: date) }
        if var workout = offline, workout.endRestIfDone(at: date) {
            offline = workout
        }
        clearMarked(at: date)
        checkPulse(at: date)
        releaseLocal(at: date)
        queueUnconfirmed(at: date)
        // La pausa que llega del iPhone y «Marcar solo» que baja con el plan se ven aquí.
        syncSensor()
        persistRecovery()
    }

    /// Cuánto dormir hasta el siguiente vistazo: medio segundo, o menos si antes cambia el segundo de la cuenta atrás o
    /// llega el final del descanso (así la vibración cae en el segundo exacto, igual que la notificación del iPhone).
    private var activeRestEnd: Date? {
        guard phase == .running, !isPaused else { return nil }
        return currentState?.display?.rest?.endsAt
    }

    func nextTickDelay(at date: Date) -> Double {
        WatchRestCountdown.delay(until: activeRestEnd, at: date)
    }

    private func restHaptics(at date: Date) {
        let end = activeRestEnd
        switch restCountdown.signal(until: end, at: date) {
        case .click: Haptics.play(.click)
        case .finished: Haptics.play(.notification)
        case nil: break
        }
    }

    /// Un récord nuevo vibra una vez, con su propia vibración (la de «Hecha» es `.success`).
    private func celebrate(_ state: WatchSessionState) {
        guard let record = state.display?.recordSet, record != celebratedRecord else { return }
        celebratedRecord = record
        Haptics.play(.directionUp)
    }

    #if DEBUG
    /// Debug: lo que quedó a medias, para dibujar la pregunta (RETOMAR-A).
    func loadDemoLeftover(_ saved: Recovery?) {
        persistsRecovery = false
        leftover = saved
    }

    /// Debug: deja la app en una pantalla fija para capturas en el simulador (`WatchDemo`). No mide ni manda nada.
    func loadDemo(phone: WatchSessionState?, offline: OfflineWorkout?, prompt: RepsPrompt?, heartRate: Double?,
                  mirrored: Bool? = nil, tookOver: Bool = false, replica: OfflineWorkout? = nil, startedAlone: Bool = false) {
        persistsRecovery = false
        phase = .running
        phoneState = phone
        isMirrored = mirrored ?? (phone != nil)
        self.offline = offline
        self.tookOver = tookOver
        self.replica = replica
        localState = nil
        forgetUnconfirmed()
        phoneAnswered()
        healthPaused = false
        finishAfterPrompt = nil
        finishResend?.cancel()
        finishRequestedAt = nil
        stateOrder = WatchStateOrder()
        pendingRestRequests.removeAll()
        finishedAt = nil
        self.startedAlone = startedAlone
        self.prompt = prompt
        seen = nil
        waitingToMark = nil
        self.heartRate = heartRate
    }

    /// Debug: el resumen de un entrenamiento que acaba de terminar («Terminaste»), para capturarlo. `offline`: sin iPhone
    /// («Guardar esfuerzo», sin «No guardar…»).
    func loadDemoFinished(_ summary: FinishedSummary, offline: Bool = false) {
        persistsRecovery = false
        phase = offline ? .idle : .finished
        if offline {
            phoneState = nil
        } else {
            var state = phoneState ?? WatchSessionState(routineName: summary.routineName, current: nil, exerciseKey: nil,
                                                         exerciseName: nil, mobility: nil, weight: 0, plannedReps: 0,
                                                         isTimed: false, isResting: false, isFinished: true)
            state.isFinished = true
            phoneState = state
        }
        finishedOffline = offline
        finishedSummary = summary
    }

    /// Debug: las demos empiezan limpias: sin la confianza del conteo que guardó el simulador, y con la hora en que se
    /// perdió el iPhone (el aviso «Se guarda en tu reloj» se ve).
    func loadDemoExtras(offlineSince: Date? = nil, healthDenied: Bool = false, phoneSilent: Bool = false,
                        marked: Marked? = nil, finishRequestedAt: Date? = nil, workoutStart: Date? = nil,
                        timedStart: Date? = nil, chosenRoutineKey: String? = nil, outcome: WatchOutcome? = nil,
                        outcomeSummary: FinishedSummary? = nil, phase: Phase? = nil, healthStoppedAt: Date? = nil,
                        followedPhoneAt: Date? = nil, setAddedAt: Date? = nil, trust: RepTrust = RepTrust()) {
        self.trust = trust
        UserDefaults.standard.removeObject(forKey: RepTrust.storageKey(counter: Self.counter.version))
        self.offlineSince = offlineSince
        self.healthDenied = healthDenied
        self.phoneSilent = phoneSilent
        self.marked = marked
        self.finishRequestedAt = finishRequestedAt
        self.workoutStart = workoutStart
        self.timedStart = timedStart
        self.chosenRoutineKey = chosenRoutineKey
        self.outcome = outcome
        self.outcomeSummary = outcomeSummary
        if let phase { self.phase = phase }
        self.healthStoppedAt = healthStoppedAt
        self.followedPhoneAt = followedPhoneAt
        self.setAddedAt = setAddedAt
        offlineDone = false
        primaryReadyAt = .distantPast
    }

    /// Debug: sin iPhone, «Terminaste» antes de cerrar Salud.
    func loadDemoPending(_ summary: FinishedSummary) {
        offlineDone = true
        finishedOffline = true
        finishedSummary = summary
    }
    #endif

    // MARK: Lo que aprende

    /// El interruptor interno del contador: `.legacy` regresa al de siempre. La confianza y la grabación siguen al que esté puesto.
    static let counter = RepCounter.Kind.tap

    /// El único lugar donde se crea el detector aprendido: lo que se le ajuste vale siempre que empieza limpio.
    private static func makeLearned() -> LearnedSetDetector? {
        SetModel.bundled.map {
            var detector = LearnedSetDetector(model: $0)
            detector.counter = counter
            detector.countsLater = true
            return detector
        }
    }

    /// Marcar las series solo. Apagado mientras llega el modelo entrenado: con movimiento real el motor de reglas encontró
    /// 43 % de las series. El motor sigue corriendo y grabando.
    static let autoDetectKey = "cenit.reloj.marcarSolo"
    static var autoDetect: Bool {
        get { UserDefaults.standard.bool(forKey: autoDetectKey) }
        set { UserDefaults.standard.set(newValue, forKey: autoDetectKey) }
    }

    // MARK: Mensajes

    /// Al iPhone, en orden (m5): por la sesión reflejada y, si falla o no está, por WatchConnectivity. Si un botón no llega
    /// por ningún lado, vibra como error: nada finge que se guardó. Lo que no se puede perder (descartar) va además por la
    /// cola segura del sistema (`transferUserInfo`): llega aunque el iPhone esté lejos o la app se cierre. El iPhone ignora
    /// el repetido. No vibra como error: sí va a llegar.
    private func sendSafely(_ message: WatchMessage) {
        send(message, quiet: true)
        WatchConnector.shared.transfer(message)
    }

    private func send(_ message: WatchMessage, quiet: Bool = false) {
        guard let data = try? message.encoded() else { return }
        // Otra orden (saltar el descanso, deshacer…) cambia lo marcado aquí: vuelve a mandar lo del iPhone.
        if case .action(let action) = message {
            switch action {
            // Marcar y corregir las reps de lo marcado no cambian el descanso.
            case .complete, .adjust, .openExerciseVideo, .skipRest, .extendRest, .restControl: break
            default: localState = nil
            }
        }
        let mirrored = isMirrored ? session : nil
        // Sin iPhone el reloj lleva la sesión y todo va a la cola: por WatchConnectivity no se manda nada (abriría otra).
        let fallback = Self.goesDirect(message, watchLeads: offline != nil, measuring: session != nil)
        let previous = sendChain
        #if DEBUG
        WatchTrace.log("→ \(String(describing: message).prefix(50)) espejo=\(mirrored != nil) \(data.count) bytes")
        #endif
        sendChain = Task { @MainActor in
            await previous?.value
            #if DEBUG
            Self.onSend?(message)
            if self.losesMessages { return }
            #endif
            if let mirrored {
                do {
                    try await mirrored.sendToRemoteWorkoutSession(data: data)
                    return
                } catch {
                    #if DEBUG
                    WatchTrace.log("✗ espejo: \(error)")
                    #endif
                    watchLog.error("No llegó al iPhone: \(error.localizedDescription, privacy: .public)")
                }
            }
            guard fallback, WatchConnector.shared.sendDirect(data) else {
                // Una serie o su corrección no se pierden: el reloj toma la copia y salen por la cola. «−30» y «+30» cuentan ahí.
                if case .action(let action) = message, action.recordsSet || action.adjustsRest, offline != nil || replica != nil {
                    if offline == nil { connectionLost() }
                    phoneDidNotAnswer()
                    return
                }
                // Lo demás (elegir ejercicio, otra serie, saltar) tampoco se pierde: se repite en la copia.
                if case .action = message, !unanswered.isEmpty {
                    phoneDidNotAnswer()
                    return
                }
                if !quiet, case .action = message { Haptics.play(.failure) }
                return
            }
        }
    }

    /// Un toque que ya se mandó y el iPhone todavía no contesta. `redo` lo repite en la copia del reloj; nil si la copia ya lo
    /// recupera sola (marcar, corregir y los del descanso).
    private struct Unanswered {
        var workout: WatchWorkoutID?
        var redo: (@MainActor () -> Void)?
        /// El ejercicio que salta: «Deshacer» antes de que conteste el iPhone lo quita de aquí.
        var skips: String?
    }
    /// «Pausar» o «Seguir» que el iPhone no ha contestado.
    @ObservationIgnored private var pendingPause: (on: Bool, at: Date)?
    /// Series que se deshicieron y el iPhone no ha contestado.
    @ObservationIgnored private var pendingUndos: [SetRef] = []
    @ObservationIgnored private var unanswered: [Unanswered] = []
    @ObservationIgnored private var answerWait: Task<Void, Never>?
    /// Un toque lleva un momento sin respuesta: la pantalla lo dice mientras.
    private(set) var waitsForPhone = false
    /// Cuánto se espera al iPhone antes de seguir con la copia. Menos que `restRequestTimeout`: el toque no se deshace antes.
    static let phoneAnswer: TimeInterval = 3

    /// La conexión tarda en darse por perdida y, mientras, el toque salía hacia un iPhone que ya no estaba. A media espera
    /// se le pregunta; si no dice nada, el reloj sigue con su copia y el toque cuenta ahí.
    private func sendTap(_ action: WatchAction, skips: String? = nil, redo: (@MainActor () -> Void)? = nil) {
        unanswered.append(Unanswered(workout: workoutID, redo: redo, skips: skips))
        send(.action(action))
        guard answerWait == nil else { return }
        answerWait = Task { [weak self] in
            for asks in [true, false] {
                do { try await Task.sleep(for: .seconds(Self.phoneAnswer / 2)) } catch { return }
                guard let self, !self.unanswered.isEmpty else { return }
                if asks {
                    self.waitsForPhone = true
                    self.send(.stateRequested(self.workoutID), quiet: true)
                }
            }
            self?.phoneDidNotAnswer()
        }
    }

    private func phoneAnswered() {
        unanswered.removeAll()
        pendingPause = nil
        pendingUndos.removeAll()
        waitsForPhone = false
        answerWait?.cancel()
        answerWait = nil
    }

    /// El iPhone no contestó (o el mensaje no salió): el reloj toma su copia y repite ahí lo que se tocó.
    func phoneDidNotAnswer() {
        let taps = unanswered.filter { $0.workout == workoutID }
        let (pause, undos) = (pendingPause, pendingUndos)
        phoneAnswered()
        pendingUndos = undos
        guard !taps.isEmpty, phase == .running else { return }
        if offline == nil { takeCopy() }
        pendingUndos.removeAll()
        guard offline != nil else { Haptics.play(.failure); return }
        for tap in taps { tap.redo?() }
        if let pause { pauseOffline(pause.on, at: pause.at) }
    }

    /// Lo que manda el iPhone, por la sesión reflejada o por WatchConnectivity. `live` es falso si llegó por la cola del
    /// sistema: entrega cosas de hace rato, y eso no es el iPhone contestando ahora.
    func receiveFromPhone(_ data: [Data], live: Bool = true) { receive(data, live: live) }

    @ObservationIgnored private var stateOrder = WatchStateOrder()

    private func receive(_ data: [Data], live: Bool = true) {
        if !data.isEmpty, live { phoneAnswered() }
        for item in data {
            let message: WatchMessage
            do { message = try WatchMessage.decode(item) } catch {
                #if DEBUG
                WatchTrace.log("NO SE ENTENDIÓ \(item.count) bytes: \(error)")
                #endif
                watchLog.error("No se entendió un mensaje del iPhone (\(item.count) bytes): \(error.localizedDescription, privacy: .public)")
                continue
            }
            #if DEBUG
            WatchTrace.log("← \(String(describing: message).prefix(50)) fase=\(phase) offline=\(offline != nil) espejo=\(isMirrored)")
            #endif
            switch message {
            case .state(let incoming):
                guard stateOrder.accepts(incoming) else {
                    watchLog.debug("Estado atrasado: ya había llegado uno más nuevo")
                    continue
                }
                let state = incoming.localized(in: WatchConnector.language)
                guard phase != .idle else {
                    // Llegó antes de que el reloj abriera su entrenamiento: se guarda para cuando empiece (reloj espejo).
                    if !state.isFinished { earlyState = (item, .now) }
                    continue
                }
                phoneSilent = false
                // El estado de otro entrenamiento no toca el que lleva el reloj.
                if let mine = offline?.workoutID, let theirs = state.workout, theirs != mine {
                    guard startedAlone, offline?.session.logs.isEmpty == true else {
                        watchLog.debug("Estado de otra sesión: el reloj sigue con la suya")
                        continue
                    }
                    // El iPhone contestó tarde y abrió su sesión; el reloj aún no marcaba nada: sigue la del iPhone.
                    offline = nil
                    tookOver = false
                    startedAlone = false
                    offlineSince = nil
                    // No cambia callado: la serie dice «Sigues con tu iPhone» unos segundos.
                    followedPhoneAt = .now
                }
                startWait?.cancel()
                // «Seguir entrenando» en el Fin del iPhone. La misma sesión vuelve abierta: el reloj deja su Fin y sigue con
                // ella (el mismo entrenamiento de Salud, que se reanuda abajo; nunca uno nuevo).
                let reopened = phase == .finished && !state.isFinished && offline == nil
                    && (state.workout == nil || workoutID == nil || state.workout == workoutID)
                let previous = phoneState?.display
                phoneState = state
                // El iPhone ya tiene el peso de la corona (o pasó el tiempo, o ya es otra serie): manda lo suyo.
                if let chosen = chosenWeight, state.display?.ref != chosen.ref && localState == nil
                    || state.display.map({ abs($0.load.weight - chosen.kilograms) < 0.01 }) == true
                    || Date.now.timeIntervalSince(chosen.at) > Self.localHold { chosenWeight = nil }
                releaseLocal()
                reconcileRestRequests(state)
                if reopened { reopenFinished() }
                restEnded(from: previous, to: state)
                syncHealthPause(with: state)
                if let snapshot = state.snapshot, !state.isFinished { adopt(snapshot) }
                tellCut()
                tellMeasuring()
                detector.setProfile(profile(for: state))
                celebrate(state)
                if state.isFinished, offline == nil {
                    // La hora del Fin; con ella se cierra el entrenamiento de Salud.
                    if finishedAt == nil { finishedAt = state.display?.clockPausedAt ?? .now }
                    if let done = state.display?.summary, finishedSummary == nil {
                        let start = state.display?.clockStart ?? .now
                        finishedSummary = summary(name: state.routineName, start: start, done)
                        scheduleAutoSave()
                    }
                    // El Fin del iPhone: se deja de medir. Si el iPhone no dice "Guardar" o "Descartar" en 10 minutos (se
                    // cerró la app), el reloj guarda solo: el entrenamiento no se pierde ni se duplica.
                    stopMotion(last: state.snapshot?.session)
                    // Mientras se espera "Guardar", el entrenamiento de Salud no sigue sumando minutos ni calorías.
                    pauseHealth(true)
                    if phase != .finished { startFinishTimer() }
                    phase = .finished
                    persistRecovery()
                }
            case .sessionEnded(let saved, let workout, let endedAt):
                sessionEnded(saved: saved, workout: workout, endedAt: endedAt)
            case .startDeclined:
                // El iPhone no pudo abrir nada. El reloj sigue solo con la rutina que enseñaba.
                guard phase == .running, phoneState == nil, offline == nil else { continue }
                startWait?.cancel()
                startOffline(at: workoutStart ?? .now)
            case .mirrorRequested(let workout):
                if canMirror(workout) { reconnectNow() } else { sayNotMeasuring(workout) }
            case .healthRequest(let request):
                // Borrar o mover en Salud lo que guardó este reloj.
                WatchConnector.shared.handle(request)
            case .setDetected, .review, .startRequested, .stateRequested, .action, .healthResult, .heartRate, .healthTaken, .healthBack:
                break
            }
        }
    }

    /// El iPhone reabrió la sesión desde su Fin. Se vuelve a la serie y a medir; el guardado de los 10 minutos, la hora del
    /// Fin y su resumen se olvidan (el Fin que valga será el siguiente).
    private func reopenFinished() {
        finishTimer?.cancel()
        finishTimer = nil
        // El «Terminar» de antes ya se atendió: que no se repita ni deje la serie en «Terminando…».
        finishResend?.cancel()
        finishRequestedAt = nil
        discardedOnWatch = false
        finishedAt = nil
        finishedSummary = nil
        phase = .running
        if feed == nil { startMotion(nil) }
        watchLog.info("El iPhone siguió entrenando: el reloj vuelve a la serie")
    }

    /// El reloj guardará solo a los 10 minutos si el iPhone no dice "Guardar" o "Descartar" (pruebas).
    var savesOnItsOwn: Bool { finishTimer.map { !$0.isCancelled } ?? false }

    /// El Fin del iPhone: si no dice "Guardar" o "Descartar" en 10 minutos (se cerró la app), el reloj guarda solo, a la
    /// hora del Fin: el entrenamiento no se pierde ni se duplica. Si ya descartaste en el reloj, a los 10 minutos se tira
    /// (`save` falso), nunca se guarda.
    private func startFinishTimer(save: Bool = true) {
        finishTimer?.cancel()
        finishTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(600))
            guard !Task.isCancelled else { return }
            await self?.end(save: save)
        }
    }

    /// "Guardar" o "Descartar" en el iPhone (m4). Solo cierra el entrenamiento del que habla; uno tardío no toca el
    /// siguiente. Se cierra a la hora del Fin del iPhone. Si el reloj siguió solo y marcó algo que el iPhone no vio, eso no
    /// se tira: el reloj termina su sesión y la manda (nunca se pierde lo hecho).
    @discardableResult
    func sessionEnded(saved: Bool, workout: WatchWorkoutID?, endedAt: Date?) -> Task<Void, Never>? {
        // La parte que ya estaba en Salud se quita al llegar el aviso, aunque la app se acabe de abrir o ya lleve otro
        // entrenamiento: antes el aviso se gastaba sin quitarla.
        if !saved, let workout, !hasUnseenSet(of: workout) { dropCutParts(of: workout) }
        guard phase != .idle else {
            // Al abrir, watchOS todavía puede devolver el entrenamiento de Salud: el fin espera a saber qué quedó.
            if let workout {
                lateEnd = LateEnd(saved: saved, workout: workout, endedAt: endedAt)
                Self.savedLateEnd = lateEnd
                if leftover != nil { settleLateEnd() }
            }
            return nil
        }
        if let workout {
            // Empezó en el reloj y el iPhone nunca le contestó con su estado: el reloj no sabe el nombre de la sesión que el
            // iPhone abrió por él, así que ese fin es el suyo. Antes lo ignoraba y, en cada reconexión, le volvía a pedir al
            // iPhone que abriera la rutina: una sesión que no se podía descartar. Uno que empezó antes que este no es el
            // suyo.
            let unlinked = workoutID == nil && startedOnWatch
                && workout.startedAt >= (workoutStart ?? .distantPast).addingTimeInterval(-60)
            guard workoutID == workout || unlinked else {
                watchLog.debug("Fin de otra sesión: no se toca esta")
                return nil
            }
            if offline != nil, hasUnseenSet(of: workout) {
                return Task { await finishOffline() }
            }
        }
        if outcome == .discardPending {
            // El iPhone confirmó el descarte; si en cambio guardó (lo guardaste allá antes), manda lo del iPhone.
            if saved { discardedOnWatch = false }
            outcome = saved ? closingOutcome(alone: false) : .discarded
        } else if finishedSummary != nil, !finishedOffline {
            // Se guardó o descartó en el iPhone con el final en pantalla: el reloj lo dice en lugar de seguir pidiendo
            // «Guardar en Salud».
            dismissFinished(outcome: saved ? closingOutcome(alone: false) : .discarded)
        } else if phase == .running || phase == .starting, outcome == nil {
            // El iPhone guardó o descartó a media serie: el reloj no vuelve callado al inicio.
            outcomeSummary = closingSummary()
            outcome = saved ? closingOutcome(alone: false) : .discardedOnPhone
        }
        return Task { await end(save: saved, at: endedAt) }
    }

    /// Hay algo hecho en el reloj que el iPhone no ha visto: en la cola, o en la pregunta que se quedó abierta.
    private func hasUnseenSet(of workout: WatchWorkoutID) -> Bool {
        if WatchConnector.shared.queue.items.contains(where: { workout.owns($0) && $0.bringsNewSet }) { return true }
        // La marcaste hace un momento y «¿Cuántas reps?» sigue abierta: todavía no entra a la cola.
        if phase == .running, prompt != nil, offline?.workoutID == workout { return true }
        guard phase == .idle, let left = leftover ?? (persistsRecovery ? Self.loadRecovery() : nil),
              (left.offline ?? left.replica)?.workoutID == workout else { return false }
        return Self.unsentSet(left) != nil
    }

    /// Lo hecho hasta ahora, para decir cómo terminó.
    private func closingSummary() -> FinishedSummary {
        let start = workoutStart ?? replica?.startedAt ?? phoneState?.display?.clockStart ?? .now
        let done = (offline ?? replica).map { WatchSetDisplay.Summary($0.session) } ?? phoneState?.display?.summary
            ?? WatchSetDisplay.Summary(sets: phoneState?.display?.setsProgress?.done ?? 0, volume: 0)
        return summary(name: (offline ?? replica)?.routineName ?? phoneState?.routineName ?? "", start: start, done)
    }

    /// La pausa del iPhone también pausa el entrenamiento de Salud del reloj (y "Seguir" lo reanuda), venga de donde venga.
    private func syncHealthPause(with state: WatchSessionState) {
        guard let session, !state.isFinished else { return }
        let paused = state.display?.clockPausedAt != nil
        if paused, session.state == .running { pauseHealth(true) }
        if !paused, healthPaused || session.state == .paused { pauseHealth(false) }
    }

    /// El descanso terminó en el iPhone antes de su tiempo (por el pulso o con "Saltar"): la muñeca vibra igual que al
    /// llegar a cero, una vez.
    private func restEnded(from previous: WatchSetDisplay?, to state: WatchSessionState) {
        guard previous?.phase == .resting, let endsAt = previous?.rest?.endsAt, !state.isFinished,
              state.display?.phase != .resting, restCountdown.finish(endsAt) else { return }
        Haptics.play(.notification)
    }

    private func sessionStopped(_ session: HKWorkoutSession, at date: Date) {
        guard session === self.session else { return }
        isMirrored = false
        guard !endingOnPurpose, !isEnding else { return }
        // HealthKit avisa dos veces (cambio de estado y error): se suelta ya, y el segundo aviso no encuentra nada.
        let builder = releaseHealth()
        Task { await healthEnded(at: date, builder: builder) }
    }

    /// Solo hay un entrenamiento de Salud a la vez en el reloj: el de otra app termina el nuestro. `stopped` tampoco mide.
    nonisolated static func isOver(_ state: HKWorkoutSessionState) -> Bool { state == .ended || state == .stopped }

    /// Un error que deja sin entrenamiento de Salud: ya no corre, o lo dice el propio error (el estado puede llegar después).
    nonisolated static func endsSession(_ error: any Error, state: HKWorkoutSessionState) -> Bool {
        isOver(state) || (error as? HKError)?.code == .errorAnotherWorkoutSessionStarted
    }

    /// Suelta el entrenamiento de Salud que ya no corre, sin esperar nada, y devuelve lo medido para guardarlo.
    private func releaseHealth() -> HKLiveWorkoutBuilder? {
        defer { builder = nil }
        session = nil
        isMirrored = false
        // Sin Salud ya no llega el pulso: no se queda el último número.
        heartRate = nil
        pulseWatch.stop()
        pulseStatus = .unavailable
        remirrorTask?.cancel()
        return builder
    }

    /// El entrenamiento de Salud terminó sin que Cénit lo pidiera (otra app, como Entreno, empezó el suyo, o watchOS lo
    /// cortó). Se guarda lo medido hasta esa hora (no se pierde) y la sesión sigue en el reloj sin Salud; si mandaba el
    /// iPhone, el reloj sigue con su copia y lo que haga va a la cola.
    func healthEnded(at date: Date) async { await healthEnded(at: date, builder: releaseHealth()) }

    /// La sesión cambia primero y guardar va al final: mientras Salud guarda se puede marcar, terminar o empezar otra, y
    /// este cierre ya no toca la que siga.
    private func healthEnded(at date: Date, builder: HKLiveWorkoutBuilder?) async {
        watchLog.info("El entrenamiento de Salud terminó por fuera; la sesión sigue en el reloj")
        // Se cortó mientras empezaba: no hay nada medido y `start` sigue sin Salud.
        guard phase != .starting else {
            builder?.discardWorkout()
            return
        }
        let discarded = discardedOnWatch
        // Por la cola del sistema: llega aunque el iPhone esté lejos ahora.
        if phase == .running, !startedAlone {
            if let workoutID { sendSafely(.healthTaken(workout: workoutID, at: date)) } else { cutBeforeKnown = Cut(at: date, start: workoutStart) }
        }
        let end = min(date, finishedAt ?? date)
        let routineName = (offline ?? replica)?.routineName ?? phoneState?.routineName
        let wasFinished = phase == .finished
        // En «Terminaste» ya se midió todo: no falta ninguna parte.
        if !wasFinished { healthStoppedAt = .now }
        syncRestNotice()
        // Con el iPhone cerca se sigue con él (los mensajes van por WatchConnectivity); sin él, con la copia. El aviso es
        // «Salud dejó de medir», no «Se guarda en tu reloj».
        if phase == .running, offline == nil, phoneState?.isFinished != true,
           !(phoneState != nil && WatchConnector.shared.isPhoneReachable), let taken = replicaWithUnconfirmed() {
            offline = taken.workout
            tookOver = true
            for ref in taken.sent where ref != prompt?.ref {
                if let item = taken.workout.item(for: ref) { WatchConnector.shared.enqueue(item) }
            }
            detector.setProfile(profile(for: currentState))
        }
        let mine = workoutStart
        let workout = workoutID
        if let builder { await keep(builder, until: end, routineName: routineName, discarded: discarded, startedAt: mine, workout: workout) }
        guard wasFinished, phase == .finished, workoutStart == mine, session == nil else { return }
        finishTimer?.cancel()
        discardedOnWatch = false
        phase = .idle
        clearRecovery()
    }

    /// Guarda lo medido hasta `end`, o lo tira si ya se había descartado en el reloj.
    private func keep(_ builder: HKLiveWorkoutBuilder, until end: Date, routineName: String?, discarded: Bool, startedAt: Date?,
                      workout: WatchWorkoutID?) async {
        do { try await builder.endCollection(at: end) } catch {
            watchLog.error("No se cerró el entrenamiento que cortó Salud: \(error.localizedDescription, privacy: .public)")
        }
        guard !discarded else {
            builder.discardWorkout()
            return
        }
        // m3: aunque cerrar fallara, se intenta guardar: lo medido no se pierde.
        try? await builder.addMetadata(Self.metadata(routineName: routineName))
        do {
            let saved = try await builder.finishWorkout()
            // Lo que guardó Salud (una parte) es el entrenamiento al que se liga el esfuerzo del final.
            if session == nil { lastSaved = saved }
            guard let saved else { return }
            guard let workout = workout ?? (workoutStart == startedAt ? workoutID : nil) else {
                if cutBeforeKnown?.start == startedAt { cutBeforeKnown?.part = saved.uuid }
                return
            }
            Self.cutParts.append(CutPart(workout: workout, id: saved.uuid))
            // Se descartó mientras Salud guardaba.
            if droppedWorkout == workout { dropCutParts(of: workout) }
        } catch {
            watchLog.error("No se guardó lo que cortó Salud: \(error.localizedDescription, privacy: .public)")
            // Si ya empezó otro entrenamiento, este aviso no es suyo.
            guard session == nil, workoutStart == startedAt else { return }
            lastError = error.localizedDescription
            healthSaveFailed = true
        }
    }

    /// Lo que se guardó en Salud cuando otra app tomó el entrenamiento. Si después lo descartas, también se quita: antes se
    /// quedaba en Salud una parte de algo que ya no existe en Cénit. Va a disco: el descarte puede llegar con la app
    /// cerrada.
    struct CutPart: Codable, Equatable {
        var workout: WatchWorkoutID
        var id: UUID
    }
    /// Un corte que llegó antes de saber de qué entrenamiento es (el estado del iPhone tardó): se dice y se apunta al saberlo.
    struct Cut {
        var at: Date
        var start: Date?
        var part: UUID?
    }
    @ObservationIgnored var cutBeforeKnown: Cut?
    private func tellCut() {
        guard let cut = cutBeforeKnown, phase == .running, let workoutID else { return }
        cutBeforeKnown = nil
        guard cut.start == workoutStart else { return }
        if let part = cut.part { Self.cutParts.append(CutPart(workout: workoutID, id: part)) }
        sendSafely(.healthTaken(workout: workoutID, at: cut.at))
    }
    static let cutPartKey = "cenit.reloj.parteEnSalud"
    /// Puede haber varias: otra app pudo interrumpir la misma sesión más de una vez.
    static var cutParts: [CutPart] {
        get { parts(cutPartKey) }
        set { setParts(newValue, cutPartKey) }
    }
    static let savedPartKey = "cenit.reloj.guardadosEnSalud"
    /// Lo último que el reloj guardó en Salud. Terminaste en el reloj y, al llegar al iPhone, tocas «Descartar» en su Fin: Cénit lo
    /// borra y en Salud se quedaba.
    static var savedParts: [CutPart] {
        get { parts(savedPartKey) }
        set { setParts(newValue, savedPartKey) }
    }
    private static func rememberSaved(_ parts: [CutPart]) { savedParts = Array((savedParts + parts).suffix(20)) }
    private static func parts(_ key: String) -> [CutPart] {
        UserDefaults.standard.data(forKey: key).flatMap { try? WatchJSON.decoder().decode([CutPart].self, from: $0) } ?? []
    }
    private static func setParts(_ parts: [CutPart], _ key: String) {
        UserDefaults.standard.set(parts.isEmpty ? nil : try? WatchJSON.encoder().encode(parts), forKey: key)
    }
    @ObservationIgnored private var droppedWorkout: WatchWorkoutID?
    @ObservationIgnored var removePart: @MainActor (UUID) async -> Void = { id in
        _ = await WatchHealthEditor.handle(WatchHealthRequest(workoutUUID: id, start: .now, end: .now, action: .delete))
    }

    /// Solo las partes de ESE entrenamiento, por su identificador en Salud. Salen de la lista antes de borrarlas: si Salud no
    /// deja, no se vuelve a intentar.
    private func dropCutParts(of workout: WatchWorkoutID?) {
        guard let workout else { return }
        droppedWorkout = workout
        let parts = (Self.cutParts + Self.savedParts).filter { $0.workout == workout }
        guard !parts.isEmpty else { return }
        Self.cutParts.removeAll { $0.workout == workout }
        Self.savedParts.removeAll { $0.workout == workout }
        Task { for part in parts { await removePart(part.id) } }
    }

    // MARK: La copia viva

    /// Una copia nueva del iPhone. En línea, solo se guarda. Si el reloj siguió solo, se toma encima con lo que el iPhone
    /// aún no tiene (la cola); y si ya hay conexión y no falta nada por llegar, el iPhone vuelve a mandar.
    private func adopt(_ snapshot: WatchSessionSnapshot) {
        var copy = OfflineWorkout(snapshot: snapshot)
        // La copia viva no incluye imágenes ni historial. Reutiliza la ficha que ya llegó con la rutina.
        if let routine = WatchConnector.shared.routine(chosen: copy.routineKey), routine.key == copy.routineKey {
            copy.exerciseDetails = routine.exerciseDetails
        }
        // Libre: la copia no trae de dónde elegir; con esto, sin iPhone, se puede agregar otro.
        if copy.routineKey == WatchSetDisplay.freeRoutineKey { copy.offerChoices(WatchConnector.shared.freeChoices()) }
        guard tookOver else {
            replica = copy
            confirm(with: copy)
            return
        }
        // Solo se toma la copia del mismo entrenamiento que lleva el reloj.
        if let mine = offline?.workoutID, mine != snapshot.workoutID { return }
        if prompt != nil { deferredSnapshot = snapshot; return }
        // «Terminaste» ya está en pantalla: el reloj la cierra, el iPhone no la vuelve a abrir.
        guard !offlineDone else { return }
        var pending = WatchConnector.shared.queue.items.filter { snapshot.owns($0) }
        for var item in pending {
            // La serie y su corrección pueden ir por separado y en desorden: siempre lo último que tiene el reloj.
            if case .set(let log, let target) = item.kind, let latest = offline?.session.receivedLog(log) {
                item.kind = .set(latest, target: target)
            }
            copy.replay(item)
        }
        // El toque sí había llegado y el iPhone contestó tarde: su plan ya lo trae, no se suma otra vez.
        if planChanged, let mine = offline, pending.isEmpty, copy.samePlan(as: mine) { planChanged = false }
        if planChanged, let mine = offline, pending.isEmpty {
            copy.keepPlan(of: mine)
            if !copy.changedPlan {
                planChanged = false
            } else if let item = copy.planItem() {
                // Se manda una vez con lo último hecho; si el iPhone ya cambió ese ejercicio, manda lo suyo.
                planChanged = false
                WatchConnector.shared.enqueue(item)
                pending = [item]
            } else {
                // Todavía sin series: el cambio viaja con la primera.
                offline = copy
                detector.setProfile(profile(for: currentState))
                return
            }
        }
        if isMirrored, pending.isEmpty {
            offline = nil
            tookOver = false
            startedAlone = false
            replica = copy
            offlineSince = nil
            watchLog.info("AR3: el iPhone vuelve a llevar la sesión")
        } else {
            offline = copy
        }
        detector.setProfile(profile(for: currentState))
    }

    /// Se cortó la sesión reflejada a media rutina: el reloj sigue con la copia del iPhone, en la misma pantalla. Lo que se
    /// haga va a la cola y llega al mismo entrenamiento del iPhone. Mientras, se intenta reconectar.
    private func mirrorLost(_ session: HKWorkoutSession) {
        guard session === self.session else { return }
        connectionLost()
    }

    /// La conexión con el iPhone se cortó. Siempre se vuelve a buscar. Si mandaba el iPhone, el reloj sigue con su copia;
    /// primero pasa a la copia y después cierra la pregunta abierta, para que la corrección vaya a la cola.
    func connectionLost() {
        isMirrored = false
        defer { if phase != .idle, session != nil { remirror() } }
        takeCopy()
    }

    /// El reloj sigue con la copia del iPhone. No da por cortada la sesión reflejada: si el iPhone vuelve a hablar, él manda.
    private func takeCopy() {
        guard phase == .running, offline == nil, phoneState?.isFinished != true, let taken = replicaWithUnconfirmed() else { return }
        offline = taken.workout
        tookOver = true
        offlineSince = .now
        finishAfterPrompt = nil
        let asking = prompt?.ref
        if let open = prompt { resolve(open.review) }
        // Lo marcado que el iPhone no confirmó llega por la cola (la de la pregunta abierta ya salió con sus reps).
        for ref in taken.sent where ref != asking {
            if let item = taken.workout.item(for: ref) { WatchConnector.shared.enqueue(item) }
        }
        finishOfflineIfDone()
        detector.setProfile(profile(for: currentState))
        watchLog.info("AR3: sin iPhone, el reloj sigue con su copia")
    }

    /// Reintenta la sesión reflejada cada 20 s mientras se entrena. Al volver, pide el estado.
    private func remirror() {
        remirrorTask?.cancel()
        remirrorTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                guard let self, !Task.isCancelled, self.phase != .idle, !self.isMirrored, let session = self.session else { return }
                do {
                    try await session.startMirroringToCompanionDevice()
                    guard self.session === session else { return }
                    self.isMirrored = true
                    self.sayHello()
                    return
                } catch {
                    watchLog.debug("AR3: el iPhone sigue lejos")
                }
            }
        }
    }

    /// Al volver la conexión: si el reloj lleva la sesión, se la ofrece al iPhone (que la toma si no la tiene); si no, pide
    /// el estado diciendo de qué entrenamiento es (si ya terminó en el iPhone, el iPhone contesta con su fin).
    private func sayHello() {
        if var offline {
            // Las fichas son del reloj: el iPhone tiene las suyas, y pesan más que la sesión.
            offline.exerciseDetails = nil
            send(.startRequested(WatchStartRequest(routineKey: offline.routineKey, workout: offline)))
        } else if phoneState == nil, startedOnWatch, phase == .running {
            // Empezó en el reloj sin iPhone y sin rutina que llevar: el iPhone abre la que toque.
            send(.startRequested(WatchStartRequest(routineKey: startKey(on: workoutStart ?? .now))))
        } else {
            send(.stateRequested(workoutID))
        }
    }

    /// Una vez por entrenamiento de Salud, en cuanto corre y se sabe de cuál es (con la hora de ahora: `startDate` es la del
    /// inicio de la sesión, y parecería de antes del corte): el iPhone deja de decir que el reloj no mide.
    fileprivate func tellMeasuring() {
        guard phase == .running, let session, session.state == .running, let workoutID, !toldMeasuring else { return }
        toldMeasuring = true
        sendSafely(.healthBack(workout: workoutID, at: .now))
    }

    /// Cénit vuelve a la pantalla y ya no mide (otra app tomó el entrenamiento): mientras no se veía pudo terminar en el iPhone. Se
    /// pregunta en vez de esperar a que llegue el aviso.
    func askIfStillOpen() {
        guard phase == .running, session == nil, !startedAlone, let workoutID else { return }
        send(.stateRequested(workoutID), quiet: true)
    }

    /// El iPhone despertó al reloj con un entrenamiento ya abierto: se intenta el espejo ya, sin esperar los 20 s.
    ///
    /// Aunque el reloj crea que el espejo sigue, se vuelve a armar: si el iPhone despierta al reloj es porque perdió el suyo
    /// (la app del iPhone se cerró y al volver su copia del espejo ya no servía: «Session client is not set up»). Si el
    /// sistema dice que ya está armado, solo se pide el estado. El iPhone perdió la sesión reflejada: solo se arma si el
    /// reloj sigue midiendo ese mismo entrenamiento.
    func canMirror(_ workout: WatchWorkoutID) -> Bool { phase == .running && session != nil && workoutID == workout }

    /// El iPhone se cerró y volvió mientras otra app tenía el entrenamiento: ya no sabía que el reloj dejó de medir y no ofrecía
    /// «Volver a medir».
    private func sayNotMeasuring(_ workout: WatchWorkoutID) {
        guard phase == .running, session == nil, workoutID == workout, let healthStoppedAt else { return }
        sendSafely(.healthTaken(workout: workout, at: healthStoppedAt))
    }

    /// Sin permiso de Salud (o si otra app lo tomó) no hay sesión reflejada, pero el iPhone sí puede llevar la que empezó el reloj:
    /// se la ofrece por WatchConnectivity en cuanto está al alcance.
    func offerWithoutHealth() {
        guard phase == .running, session == nil, offline != nil else { return }
        sayHello()
    }

    /// Lo que sale por WatchConnectivity. Con la sesión en el reloj, nada (abriría otra), salvo ofrecerle esa misma.
    nonisolated static func goesDirect(_ message: WatchMessage, watchLeads: Bool, measuring: Bool) -> Bool {
        !watchLeads || (!measuring && message.offersWorkout)
    }

    func reconnectNow() {
        guard phase != .idle else { return }
        // Sin permiso de Salud no hay entrenamiento que reflejar, pero el reloj sí contesta (por WatchConnectivity).
        guard let session else { return sayHello() }
        Task {
            do {
                try await session.startMirroringToCompanionDevice()
                self.isMirrored = self.session === session
                self.remirrorTask?.cancel()
                #if DEBUG
                WatchTrace.log("el iPhone me despertó: espejo armado de nuevo")
                #endif
            } catch {
                #if DEBUG
                WatchTrace.log("el iPhone me despertó; espejo: \(error)")
                #endif
                if !self.isMirrored { self.remirror() }
            }
            self.sayHello()
        }
    }

    /// Ya llegó todo lo de la cola. Si el reloj llevaba la copia con conexión, pide el estado para devolverle el mando.
    func queueDrained() {
        guard tookOver, isMirrored, phase == .running else { return }
        sayHello()
    }

    // MARK: Si watchOS cierra la app a media rutina

    /// Lo que se guarda en un archivo con cada cambio para retomar el entrenamiento.
    struct Recovery: Codable, Equatable {
        var offline: OfflineWorkout?
        var replica: OfflineWorkout?
        var tookOver: Bool
        var startedAlone: Bool
        var finishedAt: Date?
        var workoutStart: Date?
        /// Descartaste en el final y el iPhone no lo ha confirmado: al retomar, nunca se guarda.
        var discarded: Bool?
        /// El final con iPhone («Terminaste»), para que no se pierda si watchOS cierra la app.
        var summary: FinishedSummary?
        /// La serie de «¿Cuántas reps?»: ya está hecha, pero sale a la cola al cerrar la pregunta.
        var asking: SetRef?
    }

    static var recoveryURL = WatchFiles.workout

    private var recovery: Recovery {
        Recovery(offline: offline, replica: replica, tookOver: tookOver, startedAlone: startedAlone, finishedAt: finishedAt,
                 workoutStart: workoutStart, discarded: discardedOnWatch ? true : nil,
                 summary: finishedOffline ? nil : finishedSummary, asking: offline == nil ? nil : prompt?.ref)
    }

    /// Escribe el archivo si algo cambió. Sin cambios desde la última vez (`recoveryDirty`), el tic de medio segundo no arma
    /// el estado ni calcula el hash.
    private func persistRecovery() {
        guard persistsRecovery, phase != .idle, recoveryDirty else { return }
        recoveryDirty = false
        let current = recovery
        var hasher = Hasher()
        hasher.combine(current.offline)
        hasher.combine(current.replica)
        hasher.combine(current.tookOver)
        hasher.combine(current.finishedAt)
        hasher.combine(current.discarded)
        hasher.combine(current.summary)
        hasher.combine(current.asking)
        let hash = hasher.finalize()
        guard hash != persistedHash else { return }
        persistedHash = hash
        do {
            let url = Self.recoveryURL
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Self.write(current, to: url)
        } catch {
            watchLog.error("No se guardó el entrenamiento en curso: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func clearRecovery() {
        persistedHash = nil
        recoveryDirty = true
        guard persistsRecovery else { return }
        try? FileManager.default.removeItem(at: Self.recoveryURL)
    }

    /// Con `WatchJSON`: la zona de pulso más alta no tiene techo y el JSON normal no la escribe (no quedaba nada que retomar).
    static func write(_ recovery: Recovery, to url: URL) throws {
        try WatchJSON.encoder().encode(recovery).write(to: url, options: .atomic)
    }

    static func loadRecovery(from url: URL = recoveryURL) -> Recovery? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? WatchJSON.decoder().decode(Recovery.self, from: data)
    }

    /// Lo que se manda de un entrenamiento que watchOS cerró y no se pudo retomar: si el reloj lo llevaba solo y marcó
    /// algo, su fin (a la hora de su última serie), para que el historial no quede abierto. La copia del iPhone no se
    /// termina desde aquí: esa sesión es del iPhone.
    static func leftoverFinish(_ saved: Recovery) -> WatchOfflineItem? {
        guard saved.startedAlone, var workout = saved.offline, !workout.session.logs.isEmpty, workout.session.endedAt == nil
        else { return nil }
        let last = workout.session.logs.map(\.completedAt).max() ?? workout.startedAt
        return workout.finish(at: last)
    }

    /// La serie que se quedó en la pregunta cuando watchOS cerró la app: se manda como está.
    static func unsentSet(_ saved: Recovery) -> WatchOfflineItem? {
        guard saved.discarded != true, let ref = saved.asking else { return nil }
        return saved.offline?.item(for: ref)
    }

    /// Un «Guardar» o «Descartar» del iPhone que llegó con la app recién abierta, antes de saber qué quedó a medias. Va a
    /// disco: watchOS abre la app unos segundos en segundo plano para entregarlo y la puede cerrar antes de atenderlo
    /// (descartado en el iPhone, el reloj seguía con ese entrenamiento abierto).
    private struct LateEnd: Codable {
        var saved: Bool
        var workout: WatchWorkoutID
        var endedAt: Date?
    }

    static let lateEndKey = "cenit.reloj.finPendiente"
    private static var savedLateEnd: LateEnd? {
        get { UserDefaults.standard.data(forKey: lateEndKey).flatMap { try? WatchJSON.decoder().decode(LateEnd.self, from: $0) } }
        set { UserDefaults.standard.set(newValue.flatMap { try? WatchJSON.encoder().encode($0) }, forKey: lateEndKey) }
    }

    #if DEBUG
    /// Los mensajes salen sin error y nadie contesta, como con el iPhone recién puesto en modo avión (pruebas).
    @ObservationIgnored var losesMessages: Bool {
        get { Self.losing }
        set { Self.losing = newValue }
    }
    /// Lo que sale hacia el iPhone (pruebas).
    static var onSend: ((WatchMessage) -> Void)?
    private static var losing = false
    /// Lo que se queda en memoria se pierde cuando watchOS cierra la app (pruebas).
    func forgetLateEnd() { lateEnd = nil }
    #endif

    /// Guardado o descartado en el iPhone con la app del reloj cerrada: ya no hay nada que seguir. Si hay series que el iPhone no
    /// ha visto, se sigue preguntando: lo hecho no se tira.
    func settleLateEnd() {
        guard let end = lateEnd ?? Self.savedLateEnd else { return }
        lateEnd = nil
        Self.savedLateEnd = nil
        let workout = end.workout
        guard phase == .idle else {
            sessionEnded(saved: end.saved, workout: workout, endedAt: end.endedAt)
            return
        }
        guard session == nil, let saved = leftover, (saved.offline ?? saved.replica)?.workoutID == workout, !hasUnseenSet(of: workout) else { return }
        leftover = nil
        clearRecovery()
        primaryChanged()
    }

    /// RETOMAR-A: hasta cuándo se pregunta por lo que quedó a medias (desde su última serie). Después ya no se va a seguir.
    static let resumable: TimeInterval = 2 * 3600

    /// RETOMAR-A: lo que quedó a medias, si todavía tiene sentido seguirlo.
    static func canResume(_ saved: Recovery, now: Date) -> OfflineWorkout? {
        guard saved.finishedAt == nil, saved.discarded != true, saved.summary == nil,
              let workout = saved.offline ?? saved.replica, workout.session.endedAt == nil,
              let last = workout.session.logs.map(\.completedAt).max(), now.timeIntervalSince(last) < resumable else { return nil }
        return workout
    }

    /// RETOMAR-A: al abrir, si watchOS no retomó solo lo que quedó a medias, se pregunta: «Seguir» o «Terminar». Lo de hace
    /// más de dos horas se cierra, y se dice.
    func offerLeftover(now: Date = .now) {
        guard persistsRecovery, session == nil, phase == .idle, leftover == nil, let saved = Self.loadRecovery() else { return }
        leftover = saved
        // Primero lo que ya se cerró en el iPhone: uno descartado nunca se manda de vuelta, por viejo que sea.
        settleLateEnd()
        guard leftover != nil else { return }
        if Self.canResume(saved, now: now) != nil { primaryChanged() } else { closeLeftover(saying: true) }
    }

    /// Cierra lo que quedó en el archivo sin perder lo hecho. `saying`: el inicio dice que Salud no lo guardó y las series sí.
    func closeLeftover(saying: Bool = false) {
        leftover = nil
        guard persistsRecovery, session == nil, phase == .idle || phase == .starting,
              let saved = Self.loadRecovery() else { return }
        if let item = Self.unsentSet(saved) { WatchConnector.shared.enqueue(item) }
        if let item = Self.leftoverFinish(saved) {
            WatchConnector.shared.enqueue(item)
            if saying { outcome = .healthFailed }
        }
        clearRecovery()
        watchLog.info("Se cerró un entrenamiento que quedó a medias")
    }

    /// RETOMAR-A: «Terminar» lo que quedó a medias. También lo que llevaba el iPhone: su sesión se cierra con lo que tenga.
    func finishLeftover() {
        guard let saved = leftover, phase == .idle, var workout = Self.canResume(saved, now: .distantPast) else { return }
        leftover = nil
        let last = workout.session.logs.map(\.completedAt).max() ?? workout.startedAt
        if let item = Self.unsentSet(saved) { WatchConnector.shared.enqueue(item) }
        WatchConnector.shared.enqueue(workout.finish(at: last))
        clearRecovery()
        outcome = .healthFailed
        Haptics.play(.click)
    }

    /// RETOMAR-A: «Seguir». Si Salud todavía tiene su entrenamiento abierto, es ese; si no, abre otro y la rutina sigue en la
    /// serie donde iba.
    func resumeLeftover() async {
        guard let saved = leftover, phase == .idle, session == nil else { return }
        leftover = nil
        phase = .starting
        if persistsRecovery, let alive = try? await store.recoverActiveWorkoutSession(), alive.state == .running || alive.state == .paused {
            recover(alive)
            return
        }
        // Mientras tanto pudo retomarse solo.
        guard phase == .starting, session == nil else { return }
        restore(saved)
        checkHealthPermission()
        do { _ = try await openHealth(at: .now) } catch {
            // Sin Salud la rutina sigue igual, sin pulso.
            lastError = "Sin entrenamiento: \(error.localizedDescription)"
            pulseWatch.stop()
            session?.end()
            session = nil
            builder = nil
            workoutStart = .now
        }
        // Lo de antes de cerrarse no quedó en Salud: el final lo dice («Salud guardó una parte»).
        healthStoppedAt = .distantPast
        phase = .running
        // Se cerró en pausa: «Seguir» sigue de verdad, no abre la pausa.
        resumeOfflineIfPaused(at: .now)
        startMotion(nil)
        startClock()
        persistRecovery()
        // Se cerró con todo hecho: va al final. Antes enseñaba el inicio y seguía midiendo.
        finishOfflineIfDone()
        reconnectNow()
        Haptics.play(.start)
    }

    /// Lo que decía el archivo, de vuelta en el reloj. Si mandaba el iPhone, el reloj sigue con la copia hasta que vuelva.
    func restore(_ saved: Recovery?) {
        if let item = saved.flatMap(Self.unsentSet) { WatchConnector.shared.enqueue(item) }
        offline = saved?.offline
        replica = saved?.replica
        tookOver = saved?.tookOver ?? false
        startedAlone = saved?.startedAlone ?? false
        finishedAt = saved?.finishedAt
        phoneState = nil
        isMirrored = false
        if offline == nil, finishedAt == nil, let replica {
            offline = replica
            tookOver = true
        }
        offlineSince = offline != nil ? .now : nil
        // Lo que se cambió del plan sin iPhone y él todavía no tiene: su copia no lo deshace al volver.
        planChanged = offline?.changedPlan ?? false
        // Sin nada en el archivo se le pide al iPhone; si no contesta, la pantalla ofrece seguir en el reloj.
        if offline == nil, finishedAt == nil { requestStateUntilShown(since: .now) }
    }

    /// Pide el estado al iPhone (pruebas).
    var isAskingPhone: Bool { stateRequests.map { !$0.isCancelled } ?? false }

    /// `WKApplicationDelegate.handleActiveWorkoutRecovery`: watchOS cerró la app a media rutina y la vuelve a abrir.
    func recoverActiveWorkout() {
        store.recoverActiveWorkoutSession { session, error in
            if let error { watchLog.error("No se recuperó el entrenamiento: \(error.localizedDescription, privacy: .public)") }
            guard let session else { return }
            Task { @MainActor in WorkoutManager.shared.recover(session) }
        }
    }

    /// Retoma el entrenamiento de Salud y la sesión del reloj (la del archivo) donde iban; luego busca al iPhone.
    func recover(_ session: HKWorkoutSession) {
        guard self.session == nil else { return }
        leftover = nil
        session.delegate = self
        let builder = session.associatedWorkoutBuilder()
        builder.delegate = self
        if builder.dataSource == nil {
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: session.workoutConfiguration)
        }
        self.session = session
        self.builder = builder
        // El pulso vuelve a vigilarse desde ahora (watchOS reabrió la app a media rutina).
        pulseWatch.begin(at: .now)
        let saved = Self.loadRecovery()
        workoutStart = saved?.workoutStart ?? builder.startDate ?? session.startDate ?? .now
        restore(saved)
        if finishedAt != nil {
            phase = .finished
            // Lo que descartaste no se guarda al retomar; el final vuelve a la pantalla.
            discardedOnWatch = saved?.discarded == true
            if !discardedOnWatch { finishedSummary = saved?.summary }
            startFinishTimer(save: !discardedOnWatch)
        } else {
            phase = .running
            startMotion(nil)
            finishOfflineIfDone()
        }
        startClock()
        remirror()
        watchLog.info("Se retomó el entrenamiento")
        settleLateEnd()
    }

    private func collected(heartRate bpm: Double, at date: Date) {
        guard session != nil else { return }
        heartRate = bpm
        pulseWatch.sample(at: date)
        pulseStatus = .live
        relayPulse(bpm, at: date)
    }

    /// Cada tic: una lectura de hace más de 15 s ya no se enseña (ni decide el descanso por pulso); si Salud quedó en pausa
    /// sin que la sesión lo esté, se reanuda; si corre callado, se le vuelve a pedir el pulso.
    private func checkPulse(at date: Date) {
        let health: PulseWatchdog.HealthSession? = session.map {
            switch $0.state {
            case .running: .running
            case .paused: .paused
            case .ended, .stopped: .ended
            default: .running
            }
        }
        let paused = isPaused || phase != .running
        switch pulseWatch.check(at: date, session: health, workoutPaused: paused) {
        case .resume:
            watchLog.info("Pulso: Salud estaba en pausa sin que la sesión lo estuviera; se reanuda")
            session?.resume()
        case .requestAgain:
            watchLog.info("Pulso: 15 s sin lecturas; se le vuelve a pedir a Salud")
            (builder?.dataSource)?.enableCollection(for: HKQuantityType(.heartRate), predicate: nil)
        case .none:
            break
        }
        if heartRate != nil, !pulseWatch.isFresh(at: date) { heartRate = nil }
        let status = pulseWatch.status(at: date, session: health, workoutPaused: paused)
        if pulseStatus != status { pulseStatus = status }
    }

    /// Sin sesión reflejada el iPhone no lee el pulso de su `HKLiveWorkoutBuilder`: el reloj se lo manda por
    /// WatchConnectivity (si el iPhone está al alcance; un pulso viejo no sirve, así que no va a la cola).
    ///
    /// Con la sesión reflejada abierta, el iPhone dependía solo de que su `HKLiveWorkoutBuilder` reflejado juntara el pulso,
    /// y a veces no llega nada aunque la sesión siga viva. Ahora el reloj también lo manda cada 5 s por la misma sesión
    /// reflejada (o por WatchConnectivity sin ella).
    private func relayPulse(_ bpm: Double, at date: Date) {
        guard PulseWatchdog.shouldRelay(mirrored: false, lastRelayAt: lastPulseRelayAt, at: date) else { return }
        lastPulseRelayAt = date
        if isMirrored {
            send(.heartRate(bpm: bpm, at: date), quiet: true)
        } else if let data = try? WatchMessage.heartRate(bpm: bpm, at: date).encoded(), !WatchConnector.shared.sendDirect(data) {
            lastPulseRelayAt = nil
        }
    }
}

extension WorkoutManager: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState, date: Date) {
        guard Self.isOver(toState) else {
            if toState == .running { Task { @MainActor in WorkoutManager.shared.tellMeasuring() } }
            return
        }
        Task { @MainActor in WorkoutManager.shared.sessionStopped(workoutSession, at: date) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {
        watchLog.error("Entrenamiento: \(error.localizedDescription, privacy: .public)")
        let text = error.localizedDescription
        let ends = Self.endsSession(error, state: workoutSession.state)
        // m7: si el entrenamiento ya no corre, se guarda lo medido (no se queda «midiendo» sin medir).
        Task { @MainActor in
            WorkoutManager.shared.lastError = text
            if ends {
                WorkoutManager.shared.sessionStopped(workoutSession, at: .now)
            }
        }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {
        Task { @MainActor in WorkoutManager.shared.receive(data) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: (any Error)?) {
        Task { @MainActor in WorkoutManager.shared.mirrorLost(workoutSession) }
    }
}

extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let type = HKQuantityType(.heartRate)
        guard collectedTypes.contains(type), let quantity = workoutBuilder.statistics(for: type)?.mostRecentQuantity() else { return }
        let bpm = quantity.doubleValue(for: .count().unitDivided(by: .minute()))
        let date = workoutBuilder.statistics(for: type)?.mostRecentQuantityDateInterval()?.end ?? .now
        Task { @MainActor in WorkoutManager.shared.collected(heartRate: bpm, at: date) }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}

/// Los toques en la muñeca.
enum Haptics {
    static func play(_ type: WKHapticType) {
        WKInterfaceDevice.current().play(type)
    }
}

/// Reloj puro de descanso. El aviso del teléfono y el cero local comparten el mismo final.
struct WatchRestCountdown {
    enum Signal: Equatable { case click, finished }
    private var buzzedEnd: Date?
    private var countdownSecond: Int?

    static func delay(until end: Date?, at date: Date) -> Double {
        guard let end else { return 0.5 }
        let left = end.timeIntervalSince(date)
        guard left > 0, left <= 4 else { return 0.5 }
        let fraction = left - left.rounded(.down)
        return min(0.5, max(0.01, (fraction == 0 ? 1 : fraction) + 0.005))
    }

    mutating func silence(_ end: Date?) {
        buzzedEnd = end
        countdownSecond = nil
    }

    mutating func finish(_ end: Date) -> Bool {
        guard buzzedEnd != end else { return false }
        silence(end)
        return true
    }

    mutating func signal(until end: Date?, at date: Date) -> Signal? {
        guard let end else { countdownSecond = nil; return nil }
        let left = end.timeIntervalSince(date)
        if left <= 0 { return left > -5 && finish(end) ? .finished : nil }
        guard left <= 3, end != buzzedEnd else { return nil }
        let second = Int(left.rounded(.up))
        guard second != countdownSecond else { return nil }
        countdownSecond = second
        return .click
    }
}
