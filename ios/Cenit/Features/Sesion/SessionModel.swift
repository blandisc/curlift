import Foundation
import Observation
import SwiftUI
import UIKit
import SwiftData
import CenitCore
import CenitDesign
import CenitActivity
import CenitInsights
import CenitMotion

/// El reloj de la sesión. En las capturas (`-cenitScreen`) queda quieto.
protocol SessionClock: Sendable {
    var now: Date { get }
}

struct SystemClock: SessionClock {
    var now: Date { .now }
}

/// Otro día, con el reloj andando (`-cenitHoyEs`).
struct ShiftedClock: SessionClock {
    let shift: TimeInterval
    var now: Date { .now + shift }
}

struct FixedClock: SessionClock {
    var now: Date
}

/// Un descanso en curso.
struct RestRun: Hashable, Sendable {
    var plan: RestPlan
    var startedAt: Date
    /// La serie después de la cual se descansa y lo que sigue.
    var after: SetRef
    var then: Upcoming
}

extension RestRun {
    /// El descanso viaja en la foto de la sesión (`WorkoutSession.openRest`) para sobrevivir a que iOS cierre la app.
    init(_ open: OpenRest) {
        self.init(plan: open.plan, startedAt: open.startedAt, after: open.after, then: open.then)
    }

    var open: OpenRest { OpenRest(plan: plan, startedAt: startedAt, after: after, then: then) }
}

/// Qué se está cambiando en la placa.
enum PlateEditor: Hashable, Sendable {
    case weight, reps, keypad
}

/// El aviso con "Deshacer": "Serie 2 hecha" o "Quitaste press inclinado".
struct UndoNotice: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// Se marcó una serie.
        case set(SetRef)
        /// Se quitó un ejercicio de la sesión: se guarda la sesión de antes y sus series para volver.
        case removed(name: String, before: WorkoutSession, logs: [SetLog])
        /// Se saltó una serie: se guarda la sesión de antes para volver.
        case skipped(SetRef, before: WorkoutSession)
        /// Se saltó un ejercicio entero (SK): se guarda la sesión de antes para volver.
        case skippedExercise(name: String, before: WorkoutSession)
        /// Se cambió de ejercicio desde la lista; deshacer regresa al de antes.
        case switched(name: String, before: WorkoutSession)
    }

    var kind: Kind
    var shownAt: Date

    init(ref: SetRef, shownAt: Date) {
        self.kind = .set(ref)
        self.shownAt = shownAt
    }

    init(kind: Kind, shownAt: Date) {
        self.kind = kind
        self.shownAt = shownAt
    }
}

/// La sesión en curso para la pantalla: envuelve `WorkoutSession` (el dominio puro) con lo que se está capturando,
/// el descanso, el aviso de deshacer, la persistencia y los avisos hápticos.
@MainActor
@Observable
final class SessionModel: Identifiable {
    let id = UUID()
    private(set) var session: WorkoutSession
    let type: TrainingType
    let routineKey: String
    /// Datos de pantalla por ejercicio del catálogo (nombre, equipo, nota, la vez pasada, la propuesta).
    private(set) var info: [String: ExerciseInfo]

    // Lo que se está capturando para la serie actual.
    var draftWeight: Double = 0 { didSet { if draftWeight != 0 { zeroWeightChosen = false } } }
    /// Pusiste 0 a propósito (teclado, regla o «−»), así que «Hecha» registra 0 kg en vez de volver a pedir el peso. También
    /// sirve para la barra sola.
    var zeroWeightChosen = false
    /// La marca que tenía el récord que se acaba de romper (`celebratingRecord`).
    var recordBefore: SetPerformance?
    var draftReps: Int = 0
    /// El peso de una serie por tiempo con "peso y tiempo" (el paseo del granjero). En una serie por tiempo `draftWeight`
    /// lleva los segundos (T1-B); el peso va aquí.
    var draftLoad: Double = 0
    /// El lado de una serie por lado. "Los dos" (reps de cada lado) o uno; tras uno solo, la siguiente propone el otro.
    var draftSide: SetSide = .both
    private(set) var draftRef: SetRef?
    var editor: PlateEditor?
    /// Lo que se escribe en el teclado ("34,5").
    private(set) var keypadText = ""
    private var keypadUnit: MassUnit?
    private var keypadAssisted = false

    /// La serie de la que se pregunta "¿Qué tan dura fue?".
    private(set) var effortPrompt: SetRef?
    /// Identificadores recientes del reloj. También se confirma una orden que llegó después del descanso.
    private(set) var acknowledgedRestRequests: [UUID] = []

    /// El descanso que corre. Se guarda en la foto de la sesión al cambiar (corrida de entrenar): si iOS cierra la app a
    /// media pausa, al volver sigue contando y la Live Activity no pierde la cuenta.
    private(set) var rest: RestRun? {
        get { restRun }
        set {
            guard newValue != restRun else { return }
            restRun = newValue
            guard summary == nil, !isDiscarded, session.endedAt == nil else { return }
            session.openRest = newValue?.open
            store?.save(session)
        }
    }
    private var restRun: RestRun?
    private(set) var undo: UndoNotice?
    /// Los subflujos (hojas y pantallas) que salen de la sesión.
    var destination: SessionDestination?
    /// El resumen, al terminar.
    private(set) var summary: WorkoutSummary? {
        // `-cenitScreen fin-sin-records`: Salud vuelve a armar el resumen; sigue sin récords.
        didSet {
            guard demoDropsRecords, var copy = summary, copy.hasDemoRecords else { return }
            copy.clearDemoRecords()
            summary = copy
        }
    }
    private var demoDropsRecords = false
    private(set) var effort: EffortLevel?
    private(set) var now: Date
    /// La leyenda de los puntos debajo de la lista (solo la demo de todos los tipos de serie).
    var showsLegend = false
    /// "Cambiar el orden": la lista se pliega y se arrastra.
    var isReordering = false
    /// El bloque que se está arrastrando (se levanta).
    var liftedBlock: [String]?
    /// "Calentamiento sugerido" y "Modo banca" (Plan de hoy).
    private(set) var suggestedWarmup = true
    private(set) var benchMode = false
    /// La Live Activity de la sesión. Nil en las pruebas y en las demos.
    var activity: SessionActivitySink?
    /// El Apple Watch: recibe el estado de la sesión y marca las series que detecta. Nil sin reloj.
    var watch: (any WatchSessionSink)?
    var recordsOnlyInCenit: Bool { session.recordsOnlyInCenit == true }

    func keepOnlyInCenit() {
        session.recordsOnlyInCenit = true
        store?.save(session)
    }
    /// El Apple Watch abrió su entrenamiento y lo refleja aquí (`WatchLink.attach`). Entonces el entrenamiento de Salud es
    /// el del reloj (con pulso, calorías y anillos) y el iPhone no guarda otro: lo liga cuando llega.
    var watchRecords: Bool {
        get { closing.watchRecords }
        set { closing.watchRecords = newValue }
    }
    /// Si el reloj sigue la sesión. `.connected` mientras su entrenamiento está reflejado aquí; `.alone` si se cortó a media
    /// rutina (el reloj sigue con su copia); `.none` sin reloj.
    var watchLink: WatchLinkStatus = {
        #if DEBUG
        // `-cenitRelojSesion calling|connected|unanswered|alone|stopped|opening`: fotografiar cada estado sin un reloj.
        if let demo = LaunchFlags.string("cenitRelojSesion"),
           let state = WatchLinkStatus.allCases.first(where: { "\($0)" == demo }) { return state }
        #endif
        return .none
    }()
    /// El último choque entre el reloj y el iPhone, para la línea «Usamos tu cambio del iPhone · 80 en el reloj».
    var watchMerge: WatchMerge.Notice?
    /// Cuántas veces y cada cuánto se busca el entrenamiento del reloj tras "Guardar" (el reloj lo guarda y tarda en llegar
    /// al iPhone). Si no llega, `HealthBackfill` lo liga al abrir la app (o guarda el de Cénit si el reloj nunca lo guardó).
    var watchWaitAttempts: Int {
        get { closing.watchWaitAttempts }
        set { closing.watchWaitAttempts = newValue }
    }
    var watchWaitInterval: Duration {
        get { closing.watchWaitInterval }
        set { closing.watchWaitInterval = newValue }
    }
    /// El aviso del fin del descanso con la app en segundo plano (`RestAlert`). Nil en las pruebas y en las demos.
    var restAlert: RestAlertSink?
    /// Si Ajustes deja encendido el aviso del fin del descanso.
    @ObservationIgnored var restAlertsOn: () -> Bool = { RestAlerts.isOn() }
    /// El aviso programado ahora (para no reprogramar lo mismo con cada cambio).
    var restAlertRequest: RestAlertRequest?
    /// Se descartó (a mano, o al terminar sin ninguna serie): la app cierra la cubierta y suelta la sesión.
    private(set) var isDiscarded = false
    /// Cuándo se le mandó el último estado a la Live Activity (el pulso se manda como mucho cada 5 s).
    private(set) var activityPublishedAt: Date?
    /// Quien propone sustitutos al instante (determinista). El modelo elige después entre los mismos (`refinedAlternatives`).
    var alternativesProvider: any AlternativesProvider = CatalogAlternatives()
    /// Los textos de ayuda: plantilla al instante y el modelo del teléfono después.
    var insights: Insights = InsightServices.current
    /// La frase del Fin: la plantilla en cuanto termina la sesión; el texto del modelo la reemplaza cuando llega.
    private(set) var summaryInsight: InsightText?
    /// "Levantaste 8 % más que la vez pasada.": su propio renglón en el Fin cuando los récords van en lista.
    private(set) var summaryComparison: String?
    private(set) var previousVolume: Double?
    /// La tarea del texto del Fin (las pruebas la esperan).
    private(set) var insightTask: Task<Void, Never>?
    /// Lo que pasó con el Training Max si esta sesión cerró un ciclo del 5/3/1 (`trainingMaxLog`): el Fin muestra los
    /// que subieron como un récord más.
    private(set) var trainingMaxUpdates: [TrainingMaxUpdate] = []

    // Avisos hápticos: cada cambio dispara uno.
    private(set) var tickCount = 0
    private(set) var readyCount = 0
    private(set) var recordCount = 0
    private(set) var noRestCount = 0
    /// El cronómetro llegó al objetivo de la serie (un aviso, una vez por serie).
    private(set) var stopwatchReachedCount = 0
    private var stopwatchNoticed: SetRef?
    /// Deshacer: un toque ligero.
    private(set) var undoCount = 0
    /// Los últimos tres segundos del descanso: un toque ligero en 3, 2 y 1.
    private(set) var countdownCount = 0
    /// El segundo que ya se contó (para no contarlo dos veces).
    private var countedSecond: Int?
    /// El tic anterior del reloj de la app (un hueco largo es que la app no estaba corriendo). La serie que acaba de romper
    /// un récord: su aro se cierra una sola vez, al marcarla; al reaparecer el punto (al desplazar o abrir el plan) ya está
    /// puesto. Se suelta con la siguiente acción.
    private(set) var celebratingRecord: SetRef?
    /// El descanso que acaba de terminar solo: la placa lo deja ver un momento, con el anillo cerrado en menta, antes de
    /// volver al número. La vista lo suelta (`settleReadyRest`); cualquier acción también.
    private(set) var readyRest: RestRun?
    /// "Seguimos · Press inclinado, serie 3": al volver a la app con la sesión abierta. Se va sola o con la siguiente
    /// acción.
    private(set) var resumeLine: String?
    private var resumeShownAt: Date?
    /// Lo último que se anunció a VoiceOver (las pruebas lo leen).
    private(set) var lastAnnouncement: String?
    /// Si VoiceOver está encendido: el aviso de deshacer se queda hasta que se cierre. Las pruebas lo cambian.
    var isVoiceOverRunning: () -> Bool = { UIAccessibility.isVoiceOverRunning }

    let clock: SessionClock
    let heartRate: HeartRateSource
    let health: HealthSource
    private let store: SessionStore?
    private var watchRoutineName: WatchLocalizedName?

    // Una lectura del historial previo a la sesión. Ajustar el peso en la corona no recalcula la biblioteca.
    @ObservationIgnored private lazy var watchCards = store.map {
        WatchExerciseCards(context: $0.context, history: $0.history(), now: $0.workout.startedAt)
    }

    func watchCard(for key: String) -> WatchExerciseDetail? {
        guard let exercise = store?.exercise(key) else { return nil }
        return watchCards?.card(exercise, note: info[key]?.note, today: Set(session.exercises.map(\.exerciseID)), withFigure: true)
    }

    private let closing = SessionHealthClosing()
    var healthReport: HealthReport? { closing.report }
    var healthTask: Task<Void, Never>? { closing.task }
    var healthSaveOutcome: HealthSaveOutcome? { closing.outcome }
    private var effortChosen = false

    /// Segundos que dura el aviso de deshacer si no se hace nada más (antes 5; ahora espera a la siguiente acción o 10 s, y
    /// con VoiceOver se queda).
    static let undoSeconds: TimeInterval = 10
    /// Con VoiceOver «Deshacer» no se va solo.
    var undoHasDeadline: Bool { !isVoiceOverRunning() }
    /// Lo que dura "Seguimos · …".
    static let resumeSeconds: TimeInterval = 6
    /// Volver a la app antes de esto con la sesión abierta la abre directo.
    static let resumeWindow: TimeInterval = 2 * 60 * 60
    /// Lo más seguido que se actualiza la Live Activity con el pulso.
    static let activityPulseInterval: TimeInterval = 5
    /// Notas de hoy cuando no hay almacén (demos).
    private var demoTodayNotes: [String: String] = [:]
    /// Lo que escribiste hoy y las notas rápidas que elegiste, por separado, para que la hoja Nota se abra como la dejaste.
    /// En el historial van juntas (lo escrito primero).
    private(set) var todayNoteParts: [String: TodayNoteParts] = [:]

    init(session: WorkoutSession, info: [String: ExerciseInfo], type: TrainingType, routineKey: String, store: SessionStore?,
         clock: SessionClock = SystemClock(), heartRate: HeartRateSource = HealthServices.makeHeartRate(),
         health: HealthSource = HealthServices.health) {
        self.session = session
        self.info = info
        self.type = type
        self.routineKey = routineKey
        self.store = store
        self.clock = clock
        self.heartRate = heartRate
        self.health = health
        self.now = clock.now
        // El descanso que corría cuando se cerró la app sigue (si ya terminó, `tick` lo cierra sin sonar tarde).
        if session.endedAt == nil { restRun = session.openRest.map(RestRun.init) }
        heartRate.start(at: session.startedAt)
        if let prefs = store?.preferences {
            suggestedWarmup = prefs.suggestedWarmup
            benchMode = prefs.benchMode
        }
        syncDraft()
    }

    /// Empieza una rutina.
    convenience init(routine: Routine, context: ModelContext, clock: SessionClock = SystemClock(),
                     heartRate: HeartRateSource = HealthServices.makeHeartRate(), health: HealthSource = HealthServices.health,
                     livePulse: Bool = HealthServices.hasLivePulse, preparedPlan: Planner.Plan? = nil) {
        let start = clock.now
        let history = TrainingHistory(context: context, before: start)
        let plan = preparedPlan ?? Planner.plan(for: routine, history: history, now: start)
        let prefs = Preferences.current(in: context)
        var preferences = RestPreferences.session(prefs.restSetting, info: plan.info)
        if !livePulse { preferences = Self.timedRest(preferences) }
        var session = WorkoutSession(routineID: routine.key, routineName: routine.localizedName, exercises: plan.exercises,
                                     history: history.recordBook(), restPreferences: preferences, startedAt: start)
        // "Calentamiento sugerido": aproximación para los pesados sin calentamiento; apagado, los calentamientos se saltan.
        if prefs.suggestedWarmup { Self.addSuggestedWarmups(&session, info: plan.info) } else { session.setWarmupsSkipped(true) }
        let store = SessionStore(context: context, routineName: routine.localizedName, routineKey: routine.key,
                                 type: routine.trainingType, startedAt: start)
        ProgramStore.tag(store.workout, routine: routine, context: context, now: start)
        self.init(session: session, info: plan.info, type: routine.trainingType, routineKey: routine.key, store: store, clock: clock,
                  heartRate: heartRate, health: health)
        watchRoutineName = WatchLocalizedName(spanish: routine.name, english: routine.nameEN)
        store.save(session)
    }

    /// Sesión libre ("Empezar sin plan" de Entrenar y "Libre" de Hoy): sin rutina y sin ejercicios. Se agregan uno por uno
    /// con la hoja de agregar; al terminar, el Fin ofrece "Guardar como rutina".
    convenience init(freeWith context: ModelContext, clock: SessionClock = SystemClock(), start: Date? = nil,
                     heartRate: HeartRateSource = HealthServices.makeHeartRate(), health: HealthSource = HealthServices.health,
                     livePulse: Bool = HealthServices.hasLivePulse) {
        let start = start ?? clock.now
        let history = TrainingHistory(context: context, before: start)
        let prefs = Preferences.current(in: context)
        let name = String(localized: "Sesión libre")
        var session = WorkoutSession(routineID: Self.freeRoutineKey, routineName: name, exercises: [], history: history.recordBook(),
                                     restPreferences: Self.restPreferences(prefs.restSetting, livePulse: livePulse), startedAt: start)
        if !prefs.suggestedWarmup { session.setWarmupsSkipped(true) }
        let store = SessionStore(context: context, routineName: name, routineKey: Self.freeRoutineKey, type: Self.freeType, startedAt: start)
        self.init(session: session, info: [:], type: Self.freeType, routineKey: Self.freeRoutineKey, store: store, clock: clock,
                  heartRate: heartRate, health: health)
        store.save(session)
    }

    /// El descanso de siempre para una sesión nueva; sin pulso en vivo, por tiempo.
    static func restPreferences(_ setting: RestSetting?, livePulse: Bool) -> RestPreferences {
        let preferences = RestPreferences(always: setting ?? .defaultRecovery)
        return livePulse ? preferences : timedRest(preferences)
    }

    /// Sin reloj no hay pulso que esperar: lo que iba por pulso va por tiempo (automático) en esta sesión. Lo guardado en
    /// Ajustes y en cada ejercicio no cambia: con el reloj vuelve el pulso.
    static func timedRest(_ preferences: RestPreferences) -> RestPreferences {
        func timed(_ setting: RestSetting) -> RestSetting { setting.usesHeartRate ? .automatic : setting }
        return RestPreferences(always: timed(preferences.always), byExercise: preferences.byExercise.mapValues(timed),
                               bySet: preferences.bySet.mapValues(timed))
    }

    /// La sesión libre no tiene rutina: su clave va vacía (así no se compara con otra "vez pasada").
    static let freeRoutineKey = ""
    /// El tipo de la sesión libre (de todo un poco).
    static let freeType: TrainingType = .full

    /// Es una sesión libre (sin rutina).
    var isFree: Bool { routineKey == Self.freeRoutineKey }

    /// El nombre de la rutina que se guardó desde esta sesión libre ("Guardar como rutina" del Fin). Nil: no se ha guardado.
    private(set) var savedRoutineName: String?

    /// "Guardar como rutina" (Fin de una sesión libre): crea la rutina con lo que se hizo y liga esta sesión a ella (así
    /// es "la vez pasada" de la rutina nueva). Nil si no hay nada hecho.
    @discardableResult
    func saveAsRoutine(named name: String) -> Routine? {
        guard let store, savedRoutineName == nil else { return nil }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let draft = FreeSessionRoutine.draft(from: session, name: trimmed.isEmpty ? FreeSessionRoutine.suggestedName(for: session.startedAt) : trimmed,
                                             exercise: { store.exercise($0) })
        guard !draft.items.isEmpty else { return nil }
        let routine = draft.save(into: nil, context: store.context, now: clock.now)
        store.linkRoutine(routine)
        savedRoutineName = routine.localizedName
        return routine
    }

    /// Retoma un entrenamiento sin terminar.
    convenience init?(resuming workout: Workout, context: ModelContext, clock: SessionClock = SystemClock()) {
        guard let session = workout.session else { return nil }
        let history = TrainingHistory(context: context, before: workout.startedAt)
        let key = workout.routineKey
        var info: [String: ExerciseInfo] = [:]
        let routine = try? context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
        if let routine {
            info = Planner.plan(for: routine, history: history, now: workout.startedAt).info
        }
        for ex in session.exercises where info[ex.exerciseID] == nil {
            let id = ex.exerciseID
            if let exercise = try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == id })).first {
                info[id] = Planner.info(for: exercise, history: history)
            }
        }
        self.init(session: session, info: info, type: workout.trainingType, routineKey: key,
                  store: SessionStore(context: context, resuming: workout), clock: clock)
        watchRoutineName = routine.map { WatchLocalizedName(spanish: $0.name, english: $0.nameEN) }
    }

    // MARK: Estado

    var current: SetRef? { session.current }
    var currentSpec: SetSpec? { current.flatMap { session.spec($0) } }
    var currentExercise: SessionExercise? { current.flatMap { session.exercise($0.slot) } }
    func info(for exercise: SessionExercise) -> ExerciseInfo? { info[exercise.exerciseID] }
    var pairIDs: Set<String> { Set(info.values.filter(\.isPair).map(\.key)) }
    var bodyweightIDs: Set<String> { Set(info.values.filter(\.isBodyweight).map(\.key)) }
    var isResting: Bool { rest != nil }
    var isFinished: Bool { summary != nil }
    /// Ya hay al menos una serie registrada (sin ninguna, terminar es descartar).
    var hasLoggedSets: Bool { !session.logs.isEmpty || session.inProgress != nil }
    var progress: SessionProgress { session.progress }
    var elapsed: TimeInterval { session.activeDuration(at: now) }

    /// El bloque (ejercicio suelto o superserie) donde está la serie actual.
    var currentBlock: [String]? {
        guard let slot = current?.slot else { return nil }
        return session.blocks.first { $0.contains(slot) }
    }

    /// Un bloque está hecho si ya no le queda nada pendiente.
    func isBlockDone(_ block: [String]) -> Bool {
        block.allSatisfy { slot in
            guard let ex = session.exercise(slot) else { return true }
            return ex.sets.indices.allSatisfy { session.status(of: SetRef(slot: slot, index: $0)) != .pending && SetRef(slot: slot, index: $0) != current }
        }
    }

    func isBlockSkipped(_ block: [String]) -> Bool {
        block.allSatisfy { slot in
            guard let ex = session.exercise(slot) else { return true }
            return ex.sets.indices.allSatisfy { session.status(of: SetRef(slot: slot, index: $0)) == .skipped }
        }
    }

    var isPaused: Bool { session.pausedAt != nil }

    /// El "ahora" del descanso: en pausa se queda donde se pausó.
    var restNow: Date { session.pausedAt ?? now }

    /// Segundos de descanso que van.
    var restElapsed: TimeInterval {
        guard let rest else { return 0 }
        return max(0, restNow.timeIntervalSince(rest.startedAt))
    }

    /// El estado del descanso ahora.
    var restStatus: RestStatus? {
        guard let rest else { return nil }
        return RestClock.status(rest.plan, elapsed: restElapsed,
                                heartRate: heartRate.heartRate(at: restNow, restStartedAt: rest.startedAt),
                                peak: heartRate.peak(restStartedAt: rest.startedAt), zones: heartRate.zones)
    }

    var currentHeartRate: Double? { heartRate.heartRate(at: restNow, restStartedAt: rest?.startedAt) }

    /// El modo de descanso de la serie actual (para la cápsula).
    var currentRestSetting: RestSetting {
        guard let ref = current else { return session.restPreferences.always }
        return restSetting(for: ref)
    }

    func restSetting(for ref: SetRef) -> RestSetting {
        guard let ex = session.exercise(ref.slot) else { return session.restPreferences.always }
        return session.restPreferences.setting(for: ref, exerciseID: ex.exerciseID)
    }

    /// Lo que viene después de la serie actual, con lo que se está capturando. En un drop, tramo por tramo (T3-B): lo que
    /// sigue a un tramo es el siguiente, sin descanso.
    var nextStep: NextStep { session.nextStep(for: currentSpec.map { pendingEntry($0) }) }

    // MARK: Reloj

    /// Avanza el reloj: termina el descanso cuando toca y quita el aviso de deshacer.
    func tick(shortenedRest: Bool = false) {
        now = clock.now
        if let undo, now.timeIntervalSince(undo.shownAt) > Self.undoSeconds, !isVoiceOverRunning() { self.undo = nil }
        if let shown = resumeShownAt, now.timeIntervalSince(shown) > Self.resumeSeconds { clearResumeLine() }
        guard !isPaused else { return }
        noticeStopwatchTarget()
        expireEffortPrompt()
        countDown()
        if let status = restStatus, status.isFinished, rest?.plan.isOpen == false {
            // Si terminó hace rato (la app estaba cerrada o en segundo plano; ya avisó la notificación), se cierra sin sonar
            // ni vibrar fuera de tiempo.
            let late = restOverdue(fallback: status.phase == .fallbackDone)
            let block: Duration = shortenedRest ? Self.manualRestBlock : (late > 1 ? .zero : .milliseconds(300))
            endRest(ready: late <= Self.lateRestSeconds, blockFor: block)
        } else if let rest, case .heartRate = rest.plan {
            // El pulso cambia la curva y el número: a la Live Activity se le manda como mucho cada 5 s.
            publishActivity(throttled: true)
        }
    }

    /// Las muestras del reloj despiertan el iPhone aunque el temporizador de la interfaz no esté corriendo.
    func refreshPulseRest() {
        guard let rest, case .heartRate = rest.plan else { return }
        tick()
    }

    // MARK: Acciones

    // El botón se reconstruye al entrar al descanso. El último toque pertenece a la sesión.
    @ObservationIgnored private var lastPrimaryTap: ContinuousClock.Instant?

    @ObservationIgnored private var blockedUntil: ContinuousClock.Instant?
    private static let manualRestBlock: Duration = .milliseconds(500)

    func primaryTap(at instant: ContinuousClock.Instant = .now) {
        // Pedir el peso no registra nada. La minibarra también debe abrir el teclado al acabar el descanso.
        let interval: Duration = isResting ? Self.manualRestBlock : .milliseconds(300)
        if !needsWeight {
            if let lastPrimaryTap, lastPrimaryTap.duration(to: instant) < interval { return }
            if let blockedUntil, instant < blockedUntil { return }
        }
        let leaving = isResting
        lastPrimaryTap = instant
        primaryAction()
        if leaving && !isResting { blockedUntil = instant.advanced(by: Self.manualRestBlock) }
    }

    func primaryAction() {
        guard !isReordering else { return }
        clearResumeLine()
        if isPaused { resume(); return }
        if isResting {
            // En el descanso el principal dice «Empezar serie 3»: termina el descanso y nada más. La serie se marca después,
            // con «Hecha».
            skipRest()
            return
        }
        if current == nil { finish(); return }
        if needsWeight { if editor != .keypad { toggle(.keypad) }; return }
        complete()
    }

    /// La forma fija del ejercicio de ahora (curl 21), si tiene.
    var currentFixedForm: FixedForm? { currentExercise.flatMap { FixedForm.of($0.exerciseID) } }

    /// Deslizar el aviso de lado lo quita.
    func dismissUndo() { undo = nil }

    /// "Saltar descanso" (el botón de abajo del principal en el descanso): termina el descanso sin marcar nada.
    func skipRest() {
        undo = nil
        endRest(ready: false)
    }

    /// El botón principal abre el teclado en lugar de marcar (sin peso todavía), también desde el descanso.
    var primaryOpensKeypad: Bool { needsWeight || (isResting && !isPaused && weightMissing) }

    /// La serie no tiene peso todavía (primera vez, o una rutina sin peso): la placa lo pide en lugar de registrar un 0
    /// en silencio. El peso corporal, los calentamientos y las series por tiempo sí van en 0.
    var needsWeight: Bool {
        guard !isResting, !isPaused, effortPrompt == nil, let spec = currentSpec, let ex = currentExercise else { return false }
        guard spec.kind.isWorking, !spec.kind.isTimed, info(for: ex)?.isBodyweight != true else { return false }
        return draftWeight <= 0 && !zeroWeightChosen
    }

    /// Discos por lado: lo que va en la barra con el peso de la placa, con los discos del gimnasio activo. El peso son
    /// los discos, sin la barra: 20 kg son 10 por lado y 0 es la barra sola. Solo en ejercicios con barra y trabajando (no
    /// en el descanso ni en los de peso corporal).
    var plateLoading: PlateLoading? {
        guard !isResting, !isPaused, effortPrompt == nil, let spec = currentSpec, !spec.kind.isTimed, let ex = currentExercise,
              let info = info(for: ex), info.loadKind == .barbell, !info.isBodyweight, draftWeight >= 0 else { return nil }
        let gym = ActiveGym.setup
        return PlateMath.loading(total: draftWeight, bar: 0, plates: gym.plates, unit: gym.unit)
    }

    // MARK: Cronómetro

    /// La serie por tiempo de un ejercicio que lleva peso ("peso y tiempo", o un lastre planeado): la placa lleva los dos.
    var weighsTimed: Bool {
        guard let spec = currentSpec, spec.kind.isTimed, let ex = currentExercise else { return false }
        return info(for: ex)?.measure == .weightAndTime || spec.weight > 0
    }

    /// La regla de peso edita el peso de la serie por tiempo cuando la placa lo lleva.
    private var editsLoad: Bool { editor == .weight && weighsTimed }

    /// El peso que muestra la regla: el de la serie, o el de la serie por tiempo con peso.
    var rulerWeight: Double { editsLoad ? draftLoad : isBodyweightNow ? abs(draftWeight) : draftWeight }

    // MARK: Tu peso, lastre o ayuda

    /// Cómo se carga un ejercicio con tu peso: la máquina te ayuda (peso negativo), solo tu peso (0) o con lastre (positivo).
    enum BodyLoad: Hashable { case assist, own, added }

    /// La serie que toca es de un ejercicio con tu peso y lleva peso (no por tiempo).
    var isBodyweightNow: Bool {
        guard let ex = currentExercise, currentSpec?.kind.isTimed != true else { return false }
        return info(for: ex)?.isBodyweight == true
    }

    /// Se ofrece «Ayuda · Tu peso · Lastre» sobre el número.
    var offersBodyLoad: Bool {
        isBodyweightNow && !isResting && !isPaused && effortPrompt == nil
            && !LibraryCatalog.bandKeys.contains(currentExercise?.exerciseID ?? "")
    }

    var bodyLoad: BodyLoad { draftWeight < 0 ? .assist : draftWeight > 0 ? .added : .own }

    /// El selector toma el paso de la estación que se usa en esta serie.
    var weightControlKind: LoadKind {
        if isBodyweightNow { return bodyLoad == .assist ? .machine : .bodyweight }
        return currentExercise.flatMap { info(for: $0)?.loadKind } ?? .barbell
    }

    func selectBodyLoad(_ mode: BodyLoad) {
        if mode == .assist {
            if editor != .weight { toggle(.weight) }
            let machine = LoadKind.machine
            let amount = bodyLoad == .assist ? rulerWeight : machine.equipment.rounded(rulerWeight)
            setBodyLoad(mode, step: machine.step)
            setWeight(max(machine.step, amount))
        } else {
            setBodyLoad(mode, step: LoadKind.bodyweight.step)
        }
    }

    /// En la tarjeta, + sube el esfuerzo: menos contrapeso, en los pasos de la máquina.
    func nudgeWeightControl(by delta: Double) {
        guard isBodyweightNow, bodyLoad == .assist else { nudgeWeight(by: delta); return }
        let equipment = weightControlKind.equipment
        let next = delta > 0 ? equipment.next(below: rulerWeight) : equipment.next(above: rulerWeight)
        if let next { setWeight(next) }
        keypadText = ""
    }

    /// Cambia el modo conservando los kilos: de lastre 10 a ayuda queda −10; a «Tu peso», 0.
    func setBodyLoad(_ mode: BodyLoad, step: Double) {
        clearTransient()
        let magnitude = abs(draftWeight) > 0 ? abs(draftWeight) : step
        switch mode {
        case .own: draftWeight = 0
        case .added: draftWeight = magnitude
        case .assist: draftWeight = -magnitude
        }
        keypadText = ""
    }

    /// Corre el cronómetro de la serie que toca.
    var isStopwatchRunning: Bool { session.runningStopwatch != nil }

    /// Los segundos que lleva el cronómetro, contados desde la hora en que empezó (sobrevive a salir de la app).
    var stopwatchSeconds: Int? { session.stopwatchSeconds(at: now) }

    /// Se puede usar el cronómetro: una serie por tiempo, trabajando (no en el descanso, ni en pausa, ni en el esfuerzo).
    var offersStopwatch: Bool {
        !isResting && !isPaused && effortPrompt == nil && currentSpec?.kind.isTimed == true
    }

    /// "Empezar": el cronómetro cuenta hacia arriba desde ahora.
    func startStopwatch() {
        clearTransient()
        editor = nil
        keypadText = ""
        guard session.startStopwatch(at: clock.now) else { return }
        stopwatchNoticed = nil
        now = clock.now
        store?.save(session)
        announce(String(localized: "Cronómetro en marcha"))
    }

    /// "Parar": los segundos contados quedan en la placa, listos para marcar la serie.
    func stopStopwatch() {
        guard let seconds = session.stopStopwatch(at: clock.now) else { return }
        draftWeight = Double(seconds)
        now = clock.now
        store?.save(session, stoppedSeconds: seconds)
        announce(SessionText.seconds(seconds))
    }

    /// Al llegar al objetivo, un aviso (una vez por serie). Si se vuelve a la app ya pasado el objetivo, no suena tarde.
    private func noticeStopwatchTarget() {
        guard let running = session.runningStopwatch, stopwatchNoticed != running.ref,
              let seconds = session.stopwatchSeconds(at: now), let target = session.spec(running.ref)?.seconds, target > 0,
              seconds >= target else { return }
        stopwatchNoticed = running.ref
        guard seconds - target <= 2 else { return }
        stopwatchReachedCount += 1
        announce(String(localized: "Llegaste a \(SessionText.seconds(target))", comment: "Cronómetro: llegó al objetivo de la serie"))
    }

    /// Ajustes y «Hecha» leen la misma placa. Por tiempo, la placa principal mide segundos.
    func pendingEntry(_ spec: SetSpec, reps: Int? = nil, source: RepSource = .manual) -> SetEntry {
        if spec.kind.isTimed {
            let seconds = stopwatchSeconds ?? Int(draftWeight.rounded())
            return SetEntry(weight: weighsTimed ? draftLoad : spec.weight, reps: 0, seconds: seconds, source: source)
        }
        return SetEntry(weight: draftWeight, reps: reps ?? draftReps,
                        side: spec.kind == .unilateral ? draftSide : nil, source: source)
    }

    /// Marca la serie actual con lo que hay en la placa. Un drop se registra tramo por tramo (T3-B): cada toque anota uno
    /// con su peso y sus reps y la placa pasa al siguiente sin descanso; el último cierra la serie. El reloj la marca con su
    /// origen (`watchAutomatic`), sus reps y la hora en que se soltó la pesa (el descanso cuenta desde ahí); fuera de eso es
    /// igual que el botón. `finishOnLast` en false: marcada desde fuera de la app (Live Activity, Centro de control, Siri),
    /// la última serie no termina la sesión sola: queda "Terminar sesión" en la app, con su "Deshacer", para corregir antes
    /// de cerrar.
    func complete(source: RepSource = .manual, reps: Int? = nil, at completedAt: Date? = nil, finishOnLast: Bool = true,
                  offlineLog: SetLog? = nil) {
        guard let ref = current, let spec = session.spec(ref) else { return }
        // "Hecha" con el cronómetro corriendo lo para y marca lo contado.
        if isStopwatchRunning { stopStopwatch() }
        let date = completedAt.map { min($0, clock.now) } ?? clock.now
        editor = nil
        celebratingRecord = nil
        readyRest = nil
        clearResumeLine()
        let entry = pendingEntry(spec, reps: reps, source: source)
        let result: LogOutcome?
        if var received = offlineLog {
            received.completedAt = date
            if received.kind.isTimed, received.seconds == nil { received.seconds = spec.seconds }
            result = session.logCompleted(received)
        } else {
            result = session.logCurrent(entry, at: date)
        }
        guard let outcome = result else { return }
        guard let log = outcome.log else {
            // Un tramo del drop: sigue el siguiente con su peso, sin descanso. Deshacer quita este tramo.
            rest = nil
            effortPrompt = nil
            undo = UndoNotice(ref: ref, shownAt: clock.now)
            store?.save(session)
            syncDraft(force: true)
            now = clock.now
            publishActivity()
            return
        }
        // El peso anotado sigue en las series que faltan de este ejercicio (planeadas con el mismo peso).
        session.carryWeight(from: ref)
        store?.record(log, target: spec, session: session)
        tickCount += 1
        if !outcome.records.isEmpty {
            recordCount += 1
            celebratingRecord = ref
            // La marca que tenía el récord, para que el reloj diga «antes 34 × 8».
            recordBefore = outcome.records.min { (RecordKind.allCases.firstIndex(of: $0.kind) ?? 0) < (RecordKind.allCases.firstIndex(of: $1.kind) ?? 0) }?.previous
        }
        // El aviso de deshacer dura desde que se ve (la serie del reloj llega unos segundos después de soltar la pesa).
        undo = UndoNotice(ref: ref, shownAt: clock.now)
        effortPrompt = nil
        effortAnsweredAt = nil
        switch outcome.next {
        case .rest(let plan, let then):
            if case .none = plan {
                rest = nil
            } else {
                rest = RestRun(plan: plan, startedAt: date, after: ref, then: then)
                if spec.kind.isWorking { effortPrompt = ref }
            }
        case .supersetNoRest:
            rest = nil
            noRestCount += 1
        case .dropNoRest:
            rest = nil
        case .finish:
            rest = nil
            guard finishOnLast else { break }
            announce(SessionAnnouncement.done(set: setNumber(ref), warmup: spec.kind == .warmup, records: outcome.records,
                                              name: session.exercise(ref.slot)?.name, rest: nil, finished: true))
            finish()
            return
        }
        announce(SessionAnnouncement.done(set: setNumber(ref), warmup: spec.kind == .warmup, records: outcome.records,
                                          name: session.exercise(ref.slot)?.name, rest: rest?.plan.displaySeconds, finished: false))
        syncDraft()
        now = clock.now
        restEndedForActivity = false
        publishActivity()
    }

    /// El descanso terminó solo y la serie que sigue no se ha hecho: la Live Activity dice «Se acabó el descanso».
    var restEndedForActivity = false

    /// Saltar o terminar el descanso. Terminado solo (`ready`), la Live Activity avisa al frente.
    func endRest(ready: Bool, blockFor: Duration? = nil) {
        guard let run = rest else { return }
        let delay = blockFor ?? (ready ? .milliseconds(300) : Self.manualRestBlock)
        blockedUntil = delay == .zero ? nil : ContinuousClock.now.advanced(by: delay)
        rest = nil
        restEndedForActivity = ready
        effortPrompt = nil
        countedSecond = nil
        if ready {
            readyCount += 1
            readyRest = run
            announce(String(localized: "Descanso terminado"))
        }
        publishActivity(alert: ready)
    }

    /// Lo que puede tardar el aviso de "Descanso terminado" en sonar dentro de la app; más tarde ya no suena.
    static let lateRestSeconds: TimeInterval = 5

    private func restOverdue(fallback: Bool) -> TimeInterval {
        guard let rest else { return 0 }
        let planned: TimeInterval? = switch rest.plan {
        case .timer(let seconds, _): TimeInterval(seconds)
        case .heartRate(_, _, let maximum, let seconds, _): TimeInterval(fallback ? seconds : maximum)
        case .open, .none: nil
        }
        guard let planned else { return 0 }
        return restElapsed - planned
    }

    /// La placa ya mostró el anillo en menta: vuelve el número de la serie.
    func settleReadyRest() { readyRest = nil }

    /// Los últimos tres segundos de un descanso con fin: un toque por segundo.
    private func countDown() {
        guard let remaining = restStatus?.remaining, rest?.plan.isOpen == false else { return }
        let second = Int(remaining.rounded(.up))
        guard (1...3).contains(second), second != countedSecond else { return }
        countedSecond = second
        countdownCount += 1
    }

    /// "+30 s" y "−30 s" (la fila de abajo del descanso, la Live Activity y el reloj). Con negativo quita sin bajar de «ya»
    /// (`RestPlan.adjusted(by:elapsed)`); por pulso mueve el mínimo.
    func extendRest(by seconds: Int = 30) {
        guard var run = rest, !isPaused || seconds > 0 else { return }
        if seconds < 0, !canShortenRest { return }
        run.plan = run.plan.adjusted(by: seconds, elapsed: restElapsed)
        rest = run
        // Quitar puede cerrar el descanso ya (faltaban menos de 30): se revisa ahora, sin esperar al siguiente segundo.
        if seconds < 0 { tick(shortenedRest: true) }
        if isResting { publishActivity() }
    }

    /// Lo que suma o quita cada toque de «+30 s» / «−30 s».
    static let restStep = 30

    /// "−30 s" todavía quita algo: falta tiempo (o, por pulso, el mínimo no ha pasado). Si no, el botón se apaga.
    var canShortenRest: Bool {
        guard let rest, !isPaused else { return false }
        return rest.plan.canShorten(elapsed: restElapsed)
    }

    /// "+30 s" tiene sentido: el descanso tiene fin (por tiempo o por pulso). El manual cuenta sin límite.
    var canExtendRest: Bool {
        guard let rest, !isPaused else { return false }
        switch rest.plan {
        case .timer, .heartRate: return true
        case .open, .none: return false
        }
    }

    /// "Saltar" la serie (desde la Live Activity). Un drop a medias se cierra con lo hecho y queda en el historial.
    /// `finishWhenDone` en false: si era la última, la sesión no termina sola; queda "Terminar sesión" con "Deshacer".
    func skipCurrent(finishWhenDone: Bool = true) {
        let before = session
        dropSnapshotUndo()
        closingOpenDrop { $0.skipCurrent() }
        rest = nil
        effortPrompt = nil
        syncDraft(force: true)
        // El menú y la actividad en vivo cierran en un segundo toque. Un drop a medias
        // se registra al salir y no equivale a saltar la serie.
        rememberFinalSkip(after: before)
        if current == nil, finishWhenDone {
            finish()
            return
        }
        publishActivity()
    }

    /// Todo lo que cierra un drop a medias (saltar la serie o el ejercicio, reemplazarlo, empezar desde otro, terminar) pasa
    /// por aquí: el tramo hecho se escribe en el historial, no solo en la foto de la sesión. Guarda la sesión.
    private func closingOpenDrop(_ change: (inout WorkoutSession) -> Void) {
        let openDrop = session.inProgress?.ref
        change(&session)
        if let openDrop, session.inProgress?.ref != openDrop, let log = session.log(openDrop) {
            store?.record(log, target: session.spec(openDrop), session: session)
        } else {
            store?.save(session)
        }
    }

    /// "Saltar esta serie": desde el menú ··· del ejercicio (la que toca de ese ejercicio) o al mantener presionado un punto
    /// pendiente. Sale con su aviso de deshacer y el punto con la raya de saltada.
    func skip(_ ref: SetRef) {
        let status = session.status(of: ref)
        guard status == .pending || status == .current else { return }
        let before = session
        clearTransient()
        if ref == current {
            skipCurrent(finishWhenDone: false)
        } else {
            session.skip(ref)
            store?.save(session)
            publishActivity()
        }
        guard !isFinished else { return }
        undo = UndoNotice(kind: .skipped(ref, before: before), shownAt: clock.now)
        announce(String(localized: "Serie \(setNumber(ref)) saltada"))
    }

    /// «Hacer este ahora»: otro ejercicio pasa a ser el que toca, sin acabar el de ahora (sus series se quedan para después).
    /// Solo con series pendientes y si no es ya el de ahora.
    func canDoNow(_ slot: String) -> Bool {
        guard current?.slot != slot, let exercise = session.exercise(slot) else { return false }
        return exercise.sets.indices.contains { session.status(of: SetRef(slot: slot, index: $0)) == .pending }
    }

    /// - Parameter undoable: desde la lista deja el aviso «Ahora: B · Deshacer»; el descanso que corre sigue.
    func doNow(_ slot: String, undoable: Bool = false) {
        guard canDoNow(slot) else { return }
        let before = session
        clearTransient()
        closingOpenDrop { $0.jump(to: slot) }
        retargetRest()
        if undoable { undo = UndoNotice(kind: .switched(name: session.exercise(slot)?.name ?? "", before: before), shownAt: clock.now) }
        restEndedForActivity = false
        syncDraft()
        store?.save(session)
        publishActivity()
        announce(String(localized: "Sigue \(session.exercise(slot)?.name ?? "")"))
    }

    /// La serie que "Saltar esta serie" salta en un ejercicio: la actual si es de ese ejercicio; si no, su primera pendiente.
    func nextSkippable(in slot: String) -> SetRef? {
        if let current, current.slot == slot { return current }
        guard let exercise = session.exercise(slot) else { return nil }
        return exercise.sets.indices.map { SetRef(slot: slot, index: $0) }.first { session.status(of: $0) == .pending }
    }

    /// El botón del aviso: deshace la serie o vuelve a poner el ejercicio quitado.
    func performUndo() {
        guard let undo else { return }
        undoCount += 1
        switch undo.kind {
        case .skipped(_, let before), .skippedExercise(_, let before):
            restore(before)
            self.undo = nil
            rest = nil
            effortPrompt = nil
            syncDraft(force: true)
            publishActivity()
        case .switched(_, let before):
            restore(before)
            retargetRest()
            self.undo = nil
            syncDraft(force: true)
            publishActivity()
        case .set: undoLast()
        case .removed(_, let before, let logs):
            session = before
            for log in logs { store?.record(log, target: session.spec(log.ref), session: session) }
            store?.save(session)
            self.undo = nil
            syncDraft(force: true)
            publishActivity()
        }
    }

    /// Lo que sigue tras el descanso que corre: al cambiar de ejercicio, el aviso y la pantalla bloqueada dicen el nuevo.
    private func retargetRest() {
        guard var run = rest, let next = current, let then = upcoming(next, after: run.after) else { return }
        run.then = then
        rest = run
    }

    private func upcoming(_ next: SetRef, after last: SetRef) -> Upcoming? {
        guard let ex = session.exercise(next.slot) else { return nil }
        return next.slot == last.slot
            ? .set(next, number: session.number(of: next)?.number ?? next.index + 1, count: session.number(of: next)?.count ?? ex.sets.count,
                   kind: session.spec(next)?.kind ?? .normal)
            : .exercise(next, exerciseID: ex.exerciseID, name: ex.name)
    }

    /// «Deshacer» un salto, un cambio o un ejercicio quitado repone la sesión de ese momento: si después se tocó otra cosa,
    /// el aviso se va, para no llevarse también lo nuevo. El de la última serie no depende de esa foto y se queda.
    private func dropSnapshotUndo() {
        if let undo, case .set = undo.kind { return }
        undo = nil
    }

    /// Regresa la sesión a como estaba antes de un salto. Un drop a medias que se cerró al saltar ya se escribió en el
    /// historial; al deshacer se quita (si no, al terminar el drop quedaba dos veces).
    private func restore(_ before: WorkoutSession) {
        let added = session.logs.map(\.ref).filter { ref in !before.logs.contains { $0.ref == ref } }
        session = before
        for ref in added { store?.remove(ref, session: session) }
        store?.save(session)
    }

    /// Deshace la última serie (o el último tramo de un drop).
    func undoLast() {
        guard let ref = session.undoLast() else { return }
        store?.remove(ref, session: session)
        celebratingRecord = nil
        readyRest = nil
        rest = nil
        effortPrompt = nil
        undo = nil
        syncDraft(force: true)
        publishActivity()
    }

    /// "¿Qué tan dura fue la serie 2?": guarda el RPE de esa serie.
    /// Contestada, la pregunta cede su lugar a la cuenta del descanso (un momento después, para que se vea lo elegido).
    func setEffort(_ level: EffortLevel, for ref: SetRef) {
        undo = nil
        session.editLog(ref, rpe: .some(level.rpe))
        // En la última serie del ejercicio la pregunta es por el ejercicio entero; se guarda también así.
        if session.isLastWorkingSet(ref) {
            var efforts = session.exerciseEffort ?? [:]
            efforts[ref.slot] = level.rpe
            session.exerciseEffort = efforts
            store?.save(session)
        }
        store?.updateRPE(ref, rpe: level.rpe, session: session)
        effortAnsweredAt = clock.now
    }

    /// Cuándo se contestó la pregunta del esfuerzo (se quita `effortAnsweredSeconds` después).
    private var effortAnsweredAt: Date?
    /// Lo que se queda la pregunta contestada.
    static let effortAnsweredSeconds: TimeInterval = 1.2
    /// Ignorada, la pregunta se va sola a los 12 s y deja ver el descanso (sigue en el punto de la serie para editarla).
    static let effortPromptSeconds: TimeInterval = 12

    /// La pregunta del esfuerzo se quita al contestarla o al ignorarla.
    private func expireEffortPrompt() {
        guard let prompt = effortPrompt else { return }
        if let answered = effortAnsweredAt {
            if now.timeIntervalSince(answered) >= Self.effortAnsweredSeconds { effortPrompt = nil; effortAnsweredAt = nil }
        } else if let rest, rest.after == prompt, restElapsed >= Self.effortPromptSeconds {
            effortPrompt = nil
        }
    }

    func effort(of ref: SetRef) -> EffortLevel? {
        session.log(ref)?.rpe.map { EffortLevel(rpe: $0) }
    }

    /// Agrega una serie igual a la última del ejercicio.
    func addSet(to slot: String) {
        undo = nil
        session.addSet(to: slot)
        store?.save(session)
        syncDraft()
        retargetRest()
        publishActivity()
    }

    // MARK: Captura

    func loggedZero(in slot: String) -> Bool {
        session.logs.contains { $0.ref.slot == slot && $0.kind.isWorking && !$0.kind.isTimed && $0.performance.weight == 0 }
    }

    func toggle(_ editor: PlateEditor) {
        clearTransient()
        captureEditStart()
        self.editor = self.editor == editor ? nil : editor
        if editor == .keypad { keypadText = "" }
    }

    /// Mantener presionado el peso abre el teclado directo.
    func openKeypad() {
        clearTransient()
        captureEditStart()
        editor = .keypad
        keypadText = ""
    }

    /// El peso y las reps de antes de abrir el editor, para "Deshacer".
    private(set) var editStart: (weight: Double, reps: Int, zeroChosen: Bool, missing: Bool)?

    private func captureEditStart() {
        guard editor == nil else { return }
        editStart = (draftWeight, draftReps, zeroWeightChosen, weightMissing)
        editStartLoad = draftLoad
    }

    private var editStartLoad: Double?

    /// Regresa al peso y las reps de antes y cierra el editor.
    func cancelEdit() {
        if let start = editStart {
            draftWeight = start.weight
            draftReps = start.reps
            zeroWeightChosen = start.zeroChosen
        }
        if let load = editStartLoad { draftLoad = load }
        editStartLoad = nil
        keypadText = ""
        editor = nil
        editStart = nil
        publishDraft()
    }

    private var draftPublish: Task<Void, Never>?

    /// El peso o las reps cambiaron con el dedo: al soltar un momento, el reloj enseña lo mismo.
    func publishDraft() {
        guard watch != nil else { return }
        draftPublish?.cancel()
        draftPublish = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            self?.publishActivity()
        }
    }

    /// Deslizar sobre las reps las sube o baja de una en una.
    func stepReps(by delta: Int) {
        clearTransient()
        draftReps = max(1, draftReps + delta)
        publishDraft()
    }

    func setWeight(_ value: Double) {
        // El mismo redondeo que − y +: en libras, la regla y el teclado dejaban gramos distintos y un récord falso.
        let weight = Weight.clean(value)
        if editsLoad { draftLoad = max(0, weight) }
        else if isBodyweightNow && bodyLoad == .assist { draftWeight = -max(0, weight) }
        else { draftWeight = max(0, weight) }
        if !editsLoad, draftWeight == 0 { zeroWeightChosen = true }
        publishDraft()
    }
    func setReps(_ reps: Int) {
        draftReps = max(0, reps)
        publishDraft()
    }

    func nudgeWeight(by delta: Double) {
        defer { publishDraft() }
        if editsLoad { draftLoad = max(0, Weight.clean(draftLoad + delta)); return }
        if isBodyweightNow && bodyLoad == .assist {
            // Con ayuda, «+» quita ayuda (más mérito) y «−» la agrega; al llegar a cero queda «Tu peso».
            draftWeight = min(0, Weight.clean(draftWeight + delta))
        } else {
            draftWeight = max(0, Weight.clean(draftWeight + delta))
            if draftWeight == 0 { zeroWeightChosen = true }
        }
        keypadText = ""
    }

    /// "Igual que la anterior": el peso y las reps de la última serie hecha de este ejercicio (antes solo el peso).
    func sameAsPrevious() {
        guard let last = previousSet else { return }
        defer { publishDraft() }
        if last.kind.isTimed {
            guard let seconds = last.seconds else { return }
            draftWeight = Double(seconds)
            if weighsTimed { draftLoad = last.performance.weight }
        } else {
            draftWeight = last.performance.weight
            draftReps = last.performance.reps
        }
        keypadText = ""
    }

    /// El atajo y la pista solo usan la anterior si se mide igual que la serie actual.
    private var previousSet: SetLog? {
        guard let ref = current, let spec = session.spec(ref),
              let last = session.logs.last(where: { $0.ref.slot == ref.slot && $0.kind.isWorking }),
              last.kind.isTimed == spec.kind.isTimed, !last.kind.isTimed || last.seconds != nil else { return nil }
        return last
    }

    var hasPreviousSet: Bool { previousSet != nil }
    /// Peso y reps de tu serie anterior de este ejercicio hoy (la pista de la primera vez).
    var previousSetPerformance: SetPerformance? { previousSet?.performance }

    func key(_ key: NumberPad.Key, decimalSeparator: String) {
        let timed = currentSpec?.kind.isTimed == true
        // Al cambiar unidades, conservar la carga y empezar otra entrada con la siguiente cifra.
        if !timed, keypadUnit != WeightDisplay.unit {
            keypadUnit = WeightDisplay.unit
            keypadText = ""
            if key == .delete { return }
        }
        if keypadText.isEmpty { keypadAssisted = isBodyweightNow && bodyLoad == .assist }
        switch key {
        case .digit(let n):
            if keypadText.count < 6 { keypadText.append(String(n)) }
        case .decimal:
            if !keypadText.contains(decimalSeparator) { keypadText.append(keypadText.isEmpty ? "0" + decimalSeparator : decimalSeparator) }
        case .delete:
            if !keypadText.isEmpty { keypadText.removeLast() }
        }
        let normalized = keypadText.replacingOccurrences(of: decimalSeparator, with: ".")
        // Se escribe en la unidad que se muestra; se guarda en kilos (135 lb → 61.23496995 kg, sin redondear).
        // Por tiempo se escriben segundos (T1-B), sin unidad de peso.
        if let value = Double(normalized) {
            draftWeight = timed ? value.rounded() : Weight.clean(MassText.kilograms(keypadAssisted ? -value : value))
        } else if keypadText.isEmpty { draftWeight = 0 }
        zeroWeightChosen = !keypadText.isEmpty && draftWeight == 0
    }

    /// Valores de la regla de peso: 13 marcas alrededor del peso actual, con el paso del equipo.
    func rulerValues(step: Double) -> [Double] {
        SetWeightRuler.values(around: rulerWeight, step: step, kind: weightControlKind, assisted: isBodyweightNow && bodyLoad == .assist)
    }

    // MARK: Terminar

    /// Termina y guarda. Con series pendientes, es "terminar antes". Sin ninguna serie no hay entrenamiento que guardar:
    /// se descarta (no cuenta para la semana, Constancia ni Salud).
    /// `-cenitScreen fin-sin-records` (capturas): el mismo Fin, sin récords.
    func demoDropRecords() {
        demoDropsRecords = true
        summary?.clearDemoRecords()
        insightTask?.cancel()
        startSummaryInsight()
    }

    func finish() { finish(watchEnd: nil) }

    func finish(watchEnd: Date?) {
        guard summary == nil, !isDiscarded else { return }
        guard hasLoggedSets else { discard(); return }
        let date: Date
        if let watchEnd {
            let last = max(session.startedAt, session.logs.map(\.completedAt).max() ?? session.startedAt)
            date = max(last, min(clock.now, watchEnd))
        } else {
            date = clock.now
        }
        rest = nil
        effortPrompt = nil
        undo = nil
        // Un drop a medias se cierra con lo hecho: también va al historial.
        closingOpenDrop { $0.finish(at: date) }
        now = date
        heartRate.stop()
        let range = healthRange
        let immediate = health.immediateReport(for: range)
        if let report = immediate {
            // Simulado: todo al instante.
            summary = session.summary(health: report.health, now: date)
            effort = summary?.effort
            trainingMaxUpdates = store?.finish(session, health: report.health ?? WorkoutHealth()) ?? []
        } else {
            // Salud: el Fin aparece ya ("–") y las cifras llegan al leer. En cuanto se leen, el entrenamiento se guarda en
            // Salud solo: si la persona cierra la app en el Fin sin tocar "Guardar", igual llega.
            summary = session.summary(now: date)
            trainingMaxUpdates = store?.finish(session, health: WorkoutHealth()) ?? []
        }
        closing.recordsOnlyInCenit = recordsOnlyInCenit
        closing.begin(health: health, range: range, immediate: immediate, store: store) { [weak self] report in
            self?.applyHealth(report)
        }
        startSummaryInsight()
        endActivity()
        // El reloj deja de medir; guarda su entrenamiento con "Guardar" (o lo tira con "Descartar").
        watch?.publish(watchState)
    }

    /// La frase del Fin: la plantilla ya, el modelo después.
    private func startSummaryInsight() {
        guard let summary, let id = closing.id else { return }
        let input = WorkoutInsightInput(summary: summary, previous: store?.previousWorkout())
        let insights = insights
        summaryInsight = insights.workoutSummaryTemplate(input)
        summaryComparison = insights.workoutComparison(input)
        previousVolume = input.previous?.volume
        insightTask = Task { [weak self] in
            let text = await insights.workoutSummary(input)
            guard !Task.isCancelled, self?.closing.id == id else { return }
            self?.summaryInsight = text
        }
    }

    /// Lo que leyó Salud llega al Fin y al entrenamiento guardado.
    private func applyHealth(_ report: HealthReport) {
        guard let summary else { return }
        self.summary = session.summary(effort: effortChosen ? effort : nil, health: report.health, now: summary.endedAt)
        if !effortChosen { effort = self.summary?.effort }
    }

    /// El rango de esta sesión para Salud.
    var healthRange: HealthWorkoutRange {
        // Las pausas viajan en la sesión: si iOS cerró la app en medio, Salud también las descuenta.
        session.healthRange(end: clock.now, pauses: session.pauseIntervals ?? [], bodyMassKilograms: store?.profileBodyMass)
    }

    /// El esfuerzo de la sesión, del Fin. La nota de la sesión, escrita en el Fin. Se guarda al soltar el campo y al salir.
    var note: String { store?.note ?? "" }

    func setNote(_ text: String) {
        store?.saveNote(text)
    }

    func setSessionEffort(_ level: EffortLevel) {
        effort = level
        effortChosen = true
        if let summary { self.summary = session.summary(effort: level, health: summary.health, now: summary.endedAt) }
    }

    /// "Guardar" en el Fin: el esfuerzo en el entrenamiento. El entrenamiento ya se guardó solo en Salud al terminar; aquí
    /// solo se liga el esfuerzo que eligió el usuario (y se vuelve a mirar si llegó el del reloj). Si no se pudo guardar
    /// antes, se intenta otra vez.
    func save() {
        store?.saveEffort(effort)
        // El reloj guarda su entrenamiento (queda uno solo en Salud), cerrado a la hora del Fin.
        watch?.end(saved: true, workout: watchWorkoutID, endedAt: session.endedAt)
        syncHealth(effort: effortChosen ? effort : nil)
    }

    /// La app pasa a segundo plano en el Fin sin "Guardar": lo elegido se guarda igual. Devuelve la tarea de Salud para
    /// que la vista la espere con tiempo de segundo plano.
    @discardableResult
    func persistForBackground() -> Task<Void, Never>? {
        guard summary != nil else { return nil }
        guard effortChosen else { return healthTask }
        store?.saveEffort(effort)
        return syncHealth(effort: effort)
    }

    /// Después de lo que ya se guardó en Salud: liga el esfuerzo (una sola vez por valor) y revisa el reloj.
    @discardableResult
    private func syncHealth(effort: EffortLevel?) -> Task<Void, Never>? {
        closing.sync(health: health, range: healthRange, effort: effort, store: store)
    }

    /// Captura lo necesario antes de que SwiftData invalide la sesión. No vuelve a guardar.
    func afterDataReset() -> () -> Void {
        let range = healthRange
        let workout = watchWorkoutID
        return { [self] in
            isDiscarded = true
            closing.clear(health: health, range: range)
            watch?.end(saved: false, workout: workout, endedAt: nil)
            release()
        }
    }

    /// Descartar: no se guarda nada y la Live Activity se quita.
    func discard() {
        guard !isDiscarded else { return }
        isDiscarded = true
        closing.clear(health: health, range: healthRange)
        rest = nil
        undo = nil
        heartRate.stop()
        store?.discard()
        endActivity()
        watch?.end(saved: false, workout: watchWorkoutID, endedAt: nil)
    }

    // MARK: Seguir entrenando

    /// El Fin ofrece «Seguir entrenando» (si terminó por error, o la última serie la marcó el reloj o la pantalla
    /// bloqueada). No se ofrece si la sesión cerró un ciclo del 5/3/1: el Training Max ya subió con ella.
    var canContinueTraining: Bool { summary != nil && !isDiscarded && trainingMaxUpdates.isEmpty }

    /// Guardamos solo las referencias. Reponer una foto anterior también
    /// borraría una pausa o una corrección posterior al salto.
    private var finishedBySkip: (refs: [SetRef], completed: [SetRef])?

    private func rememberFinalSkip(after before: WorkoutSession) {
        let refs = Array(session.skipped.dropFirst(before.skipped.count))
        finishedBySkip = current == nil && !refs.isEmpty ? (refs, session.logs.map(\.ref)) : nil
    }

    private var restorableSkip: [SetRef]? {
        guard let skip = finishedBySkip, session.logs.map(\.ref) == skip.completed else { return nil }
        var open = session
        open.reopen()
        return open.resumeFinalSkip(skip.refs) ? skip.refs : nil
    }

    /// Al terminar la rutina, añadir y deshacer son intenciones distintas.
    var extraSetExercise: String? {
        guard canContinueTraining, !isFree, restorableSkip == nil,
              let slot = session.logs.last?.ref.slot, let exercise = session.exercise(slot),
              !exercise.sets.isEmpty else { return nil }
        var open = session
        open.reopen()
        return open.current == nil ? exercise.name : nil
    }

    func continueTraining(undoFinalSet: Bool = false) {
        guard canContinueTraining else { return }
        let requiresChoice = extraSetExercise != nil
        guard !undoFinalSet || requiresChoice else { return }
        var reopened = session
        reopened.reopen()
        if !isFree, let refs = restorableSkip {
            reopened.resumeFinalSkip(refs)
        } else if requiresChoice && !undoFinalSet {
            guard let slot = reopened.logs.last?.ref.slot, reopened.addSet(to: slot) != nil,
                  reopened.current != nil else { return }
        }
        closing.clear(health: health, range: healthRange)
        insightTask?.cancel()
        insightTask = nil
        summaryInsight = nil
        effort = nil
        effortChosen = false
        summary = nil
        session = reopened
        store?.reopen(session)
        if current == nil, !isFree, undoFinalSet { undoLast() }
        finishedBySkip = nil
        undo = nil
        heartRate.start(at: session.startedAt)
        syncDraft(force: true)
        now = clock.now
        startActivity()
        publishActivity()
        announce(String(localized: "Sigues entrenando", comment: "VoiceOver: se reabrió la sesión desde el Fin"))
    }

    /// Soltar la sesión sin tocar lo guardado (restaurar un respaldo la reemplaza): se quitan la Live Activity, el aviso del
    /// descanso y el pulso, pero el entrenamiento queda en el almacén tal cual. Si la restauración falla, se vuelve a
    /// retomar desde ahí. Al reloj no se le dice «Descartar»: su entrenamiento de Salud es de verdad y no se tira.
    func release() {
        restRun = nil
        undo = nil
        heartRate.stop()
        endActivity()
        watch = nil
    }

    // MARK: Pausa

    /// Pausar: el tiempo de la sesión y el descanso se detienen.
    func pause() {
        guard !isPaused, summary == nil else { return }
        dropSnapshotUndo()
        editor = nil
        session.pause(at: clock.now)
        store?.save(session)
        now = clock.now
        publishActivity()
    }

    func resume() {
        guard let pausedAt = session.pausedAt else { return }
        let date = clock.now
        // El descanso sigue donde se quedó.
        if var run = rest {
            run.startedAt.addTimeInterval(max(0, date.timeIntervalSince(pausedAt)))
            rest = run
        }
        session.resume(at: date)
        now = date
        store?.save(session)
        publishActivity()
    }

    // MARK: Privado

    /// Pone en la placa lo planeado de la serie actual cuando cambia.
    private func syncDraft(force: Bool = false) {
        guard let ref = current, let spec = session.spec(ref) else { draftRef = nil; return }
        guard force || ref != draftRef else { return }
        draftRef = ref
        draftWeight = spec.kind.isTimed ? Double(store?.stoppedSeconds(for: ref, in: session) ?? spec.seconds ?? 0)
            : (session.currentWeight ?? spec.weight)
        // Repetir un ajuste de lastre solo entre series con la misma carga prevista.
        draftLoad = spec.kind.isTimed ? spec.weight : 0
        if spec.kind.isTimed, let last = session.logs.last(where: { $0.ref.slot == ref.slot && $0.kind.isTimed }),
           last.performance.weight > 0, session.spec(last.ref)?.weight == spec.weight {
            draftLoad = last.performance.weight
        }
        draftSide = Self.suggestedSide(for: spec, after: session.logs.last { $0.ref.slot == ref.slot && $0.kind == .unilateral })
        // Un tramo del drop pesa menos que el que se acaba de hacer: si lo planeado no (se hizo con más o con menos peso),
        // va al 60 % de lo hecho (T2-C).
        if let open = session.inProgress {
            let previous = open.dropSegments.last?.weight ?? open.performance.weight
            if draftWeight <= 0 || draftWeight >= previous - 1e-9 {
                let equipment = session.exercise(ref.slot).flatMap { info(for: $0) }?.loadKind.equipment ?? .free
                draftWeight = SetSpec.followingDrops([], from: 0, to: previous, equipment: equipment).first ?? draftWeight
            }
        }
        // Si hoy ya hiciste este ejercicio con 0 a propósito, la serie que sigue no vuelve a pedir el peso.
        zeroWeightChosen = draftWeight == 0 && !spec.kind.isTimed
            && loggedZero(in: ref.slot)
        draftReps = spec.reps ?? 0
        // Con forma fija las reps vienen puestas.
        if let form = session.exercise(ref.slot).flatMap({ FixedForm.of($0.exerciseID) }), !spec.kind.isTimed { draftReps = form.reps }
        keypadText = ""
        editor = nil
    }
}

extension RestPlan {
    var isOpen: Bool { if case .open = self { true } else { false } }
}

// MARK: - Para las demos y las pruebas

extension SessionModel {
    /// Marca `count` series con lo planeado, `spacing` segundos entre una y otra, sin descansos.
    func simulate(count: Int, from start: Date, spacing: TimeInterval = 150) {
        var date = start
        for _ in 0..<count {
            guard let ref = session.current, let spec = session.spec(ref) else { return }
            session.logCurrent(.target(spec), at: date)
            for weight in spec.dropWeights where session.inProgress != nil {
                session.logCurrent(SetEntry(weight: weight, reps: spec.reps ?? 0), at: date)
            }
            if let log = session.log(ref) { store?.record(log, target: spec, session: session) }
            date.addTimeInterval(spacing)
        }
        rest = nil
        effortPrompt = nil
        syncDraft(force: true)
    }

    /// Abre un descanso como si la última serie hubiera terminado en `startedAt`. El cronómetro de la serie que toca,
    /// empezado a esa hora (capturas).
    func simulateStopwatch(startedAt: Date) {
        session.startStopwatch(at: startedAt)
        now = clock.now
    }

    func simulateRest(startedAt: Date) {
        guard let last = session.logs.last, let next = current, let then = upcoming(next, after: last.ref) else { return }
        let spec = session.spec(last.ref)
        let setting = session.restPreferences.setting(for: last.ref, exerciseID: last.exerciseID)
        let plan = RestEngine.plan(after: spec?.kind ?? .normal, reps: last.performance.reps, planned: spec?.reps, rpe: last.rpe, setting: setting,
                                   durations: session.restDurations)
        rest = RestRun(plan: plan, startedAt: startedAt, after: last.ref, then: then)
    }

    /// Los cambios del Training Max que muestra el Fin (las demos no cierran un ciclo de verdad).
    func simulateTrainingMax(_ updates: [TrainingMaxUpdate]) {
        trainingMaxUpdates = updates
    }

    /// Muestra la pregunta de esfuerzo y el aviso de deshacer de la última serie.
    func simulateJustLogged(at date: Date) {
        guard let last = session.logs.last else { return }
        effortPrompt = last.ref
        undo = UndoNotice(ref: last.ref, shownAt: date)
    }

    func skipExercise(_ slot: String) {
        let before = session
        closingOpenDrop { $0.skipExercise(slot) }
        rememberFinalSkip(after: before)
        syncDraft(force: true)
    }

    // MARK: Saltar un ejercicio y superserie (SK)

    /// Le quedan series por hacer.
    func canSkipExercise(_ slot: String) -> Bool { nextSkippable(in: slot) != nil }

    /// Salta lo que falta del ejercicio y pasa al siguiente; queda "Saltado hoy" y se puede deshacer.
    func skipWholeExercise(_ slot: String) {
        guard let ex = session.exercise(slot) else { return }
        let before = session
        clearTransient()
        if rest?.then.ref.slot == slot { rest = nil }
        skipExercise(slot)
        publishActivity()
        guard !isFinished else { return }
        undo = UndoNotice(kind: .skippedExercise(name: ex.name, before: before), shownAt: clock.now)
        announce(String(localized: "Saltaste \(ex.name.inSentence)"))
    }

    /// El nombre del ejercicio con el que se puede hacer superserie (el que sigue), o nil.
    func nextExerciseName(after slot: String) -> String? {
        session.nextOutsideSuperset(after: slot).map { info(for: $0)?.name ?? $0.name }
    }

    /// Une el ejercicio con el que sigue, solo hoy.
    func supersetWithNext(_ slot: String) {
        dropSnapshotUndo()
        session.supersetWithNext(slot)
        store?.save(session)
        syncDraft(force: true)
        retargetRest()
        publishActivity()
    }

    func setInfo(_ value: ExerciseInfo, for key: String) { info[key] = value }
}

// MARK: - Subflujos (hojas de la sesión)

extension SessionModel {
    // MARK: Descanso

    /// La hoja de descanso: aplica el modo a la serie, al ejercicio o siempre, y lo guarda en los datos
    /// (el ejercicio en `Exercise.restSetting`; el general en `Preferences`).
    func applyRest(_ setting: RestSetting, scope: RestScope, for ref: SetRef? = nil) {
        let ref = ref ?? current
        dropSnapshotUndo()
        session.setRest(setting, scope: scope, for: ref)
        if let ref, let ex = session.exercise(ref.slot) {
            switch scope {
            case .thisSet: break
            case .thisExercise:
                store?.saveRest(setting, exerciseKey: ex.exerciseID)
                info[ex.exerciseID]?.restSetting = setting
            case .always:
                saveRestForAll(setting)
            }
        } else if scope == .always {
            saveRestForAll(setting)
        }
        store?.save(session)
        publishActivity()
    }

    private func saveRestForAll(_ setting: RestSetting) {
        store?.saveRestForAll(setting)
        for key in Array(info.keys) {
            info[key]?.restSetting = nil
            info[key]?.programRest = nil
        }
    }

    // MARK: Nota

    /// La nota "solo de hoy" de un ejercicio.
    func todayNote(slot: String) -> String? { store?.todayNotes[slot] ?? demoTodayNotes[slot] }

    /// Las notas de hoy de cada ejercicio (por lugar), para «Lo que hiciste» en el Fin.
    var todayNotes: [String: String] { store?.todayNotes ?? demoTodayNotes }

    /// Un lugar reutilizado no identifica al ejercicio que dejó la nota.
    private func clearReusedSlot(_ slot: String, in snapshot: inout WorkoutSession) {
        snapshot.exerciseNotes?[slot] = nil
        if snapshot.exerciseNotes?.isEmpty == true { snapshot.exerciseNotes = nil }
        todayNoteParts[slot] = nil
        demoTodayNotes[slot] = nil
        store?.forgetTodayNote(slot: slot)
    }

    /// Guarda la nota fijada (en el ejercicio de la rutina) y la de hoy (en las series de hoy). `free` es lo que escribiste
    /// «solo de hoy» («me dolió el codo en la 3»); `today`, las notas rápidas elegidas. Se guardan juntas en las series de
    /// hoy, lo escrito primero, y se ven en el historial de la sesión.
    func saveNote(slot: String, pinned: String?, today: String?, free: String? = nil) {
        guard let ex = session.exercise(slot) else { return }
        dropSnapshotUndo()
        // Nil conserva lo que se mostraba. Solo un cambio explícito fija (o, en blanco, borra) la nota.
        // Si la fila hereda la nota general, escribir «solo de hoy» debe mantener esa herencia.
        if let clean = pinned?.trimmingCharacters(in: .whitespacesAndNewlines),
           clean != (info[ex.exerciseID]?.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines) {
            let value = clean.isEmpty ? nil : clean
            store?.savePinnedNote(value, exerciseKey: ex.exerciseID, inRoutine: !isFree)
            info[ex.exerciseID]?.note = value ?? store?.exercise(ex.exerciseID)?.note
        }
        let parts = TodayNoteParts(free: free ?? "", quick: (today ?? "").components(separatedBy: TodayNoteParts.separator)
            .filter { !$0.isEmpty })
        todayNoteParts[slot] = parts
        let combined = parts.combined
        // También en la foto de la sesión: un ejercicio sin series hechas no tiene dónde guardarla y no llegaba al historial.
        var notes = session.exerciseNotes ?? [:]
        notes[slot] = combined
        session.exerciseNotes = notes.isEmpty ? nil : notes
        if let store {
            store.setTodayNote(combined, slot: slot)
            store.save(session)
        } else {
            demoTodayNotes[slot] = combined
        }
    }

    // MARK: Textos de ayuda

    /// La explicación de "sube 2 kg" (o "igual", "+1 reps"): lo que decidió `Progression`, con su `reason`. Nil la primera
    /// vez (no hay nada que explicar).
    func progressionInsight(for slot: String) -> ProgressionInsightInput? {
        guard let ex = session.exercise(slot), let info = info(for: ex), let proposal = info.proposal, info.lastTime != nil else { return nil }
        return ProgressionInsightInput(exercise: ex.name, lastTime: info.lastTime, proposal: proposal, isBodyweight: info.isBodyweight)
    }

    /// Las sesiones pasadas de un ejercicio, de la más vieja a la más nueva, para dibujar cómo has subido.
    func pastOutcomes(of exerciseKey: String) -> [ExerciseOutcome] { store?.history().outcomes(of: exerciseKey) ?? [] }

    /// Lo que pasó hoy en el ejercicio, para sugerir notas rápidas.
    func notesInsight(for slot: String) -> NotesInsightInput {
        let ex = session.exercise(slot)
        let info = ex.flatMap { info(for: $0) }
        let muscle = ex.flatMap { store?.exercise($0.exerciseID)?.muscle }
        let last = session.logs.filter { $0.ref.slot == slot && $0.kind.isWorking }.max { $0.completedAt < $1.completedAt }
        let facts = last.map { log in
            NoteSetFacts(weight: log.performance.weight, reps: log.performance.reps,
                         targetReps: session.spec(log.ref)?.reps, rpe: log.rpe)
        }
        return NotesInsightInput(exercise: ex?.name ?? "", kind: info?.loadKind.insightEquipment, joint: muscle?.insightJoint,
                                 lastSet: facts)
    }

    /// Los sustitutos que elige el modelo según el motivo, solo de la biblioteca y con el peso de `Substitute.suggest`.
    /// Nil sin modelo o sin con qué elegir (se queda la lista determinista).
    func refinedAlternatives(for slot: String, reason: ReplaceReason) async -> [Alternative]? {
        guard insights.writer != nil, let ex = session.exercise(slot) else { return nil }
        let catalog = catalog()
        guard let original = catalog.first(where: { $0.key == ex.exerciseID }) else { return nil }
        let work = pendingWork(of: slot)
        let request = AlternativesRequest(original: original, originalWeight: work?.weight ?? 0, targetReps: work?.reps ?? 10,
                                          reason: reason, excluded: Set(session.exercises.map(\.exerciseID)),
                                          available: ActiveGym.setup.availableLoads)
        let ranked = Array(CatalogAlternatives().ranked(for: request, catalog: catalog).prefix(Self.modelCandidates))
        guard ranked.count > 1 else { return nil }
        let input = AlternativesInsightInput(
            original: original.name, originalKind: original.loadKind.insightEquipment, reason: reason,
            candidates: ranked.map { AlternativeCandidate(key: $0.key, name: $0.name, equipment: $0.equipment,
                                                          kind: $0.loadKind.insightEquipment, sessions: $0.sessions) })
        let keys = await insights.alternatives(input)
        return keys.compactMap { key in ranked.first { $0.key == key }.map { CatalogAlternatives.alternative($0, request: request) } }
    }

    /// Cuántos candidatos ve el modelo (los primeros del orden determinista; el modelo del teléfono tiene poco contexto).
    static let modelCandidates = 12

    // MARK: Reemplazar

    /// La biblioteca con su historial (vacía sin almacén).
    func catalog() -> [CatalogEntry] {
        guard let store else { return [] }
        return store.catalog(history: store.history())
    }

    /// Lo que falta del ejercicio: de ahí salen el peso y las reps que se comparan.
    private func pendingWork(of slot: String) -> SetSpec? {
        guard let ex = session.exercise(slot) else { return nil }
        let pending = ex.sets.indices.filter { session.status(of: SetRef(slot: slot, index: $0)) != .done }
        return pending.map { ex.sets[$0] }.first { $0.kind.isWorking } ?? ex.sets.last { $0.kind.isWorking }
    }

    /// Los sustitutos propuestos para un ejercicio de hoy, según el motivo.
    func alternatives(for slot: String, reason: ReplaceReason) -> [Alternative] {
        guard let ex = session.exercise(slot) else { return [] }
        let catalog = catalog()
        guard let original = catalog.first(where: { $0.key == ex.exerciseID }) else { return [] }
        let work = pendingWork(of: slot)
        let request = AlternativesRequest(original: original, originalWeight: work?.weight ?? 0, targetReps: work?.reps ?? 10,
                                          reason: reason, excluded: Set(session.exercises.map(\.exerciseID)),
                                          available: ActiveGym.setup.availableLoads)
        return alternativesProvider.alternatives(for: request, catalog: catalog)
    }

    /// Reemplaza un ejercicio de hoy por un sustituto, con el peso propuesto. "Siempre" también cambia la rutina.
    @discardableResult
    func replace(_ slot: String, with alternative: Alternative, scope: ReplaceScope, reason: ReplaceReason) -> String? {
        guard let ex = session.exercise(slot) else { return nil }
        // Un drop con tramos ya hechos se cierra aquí: esa serie no pasa al sustituto.
        var pending = ex.sets.indices.map { SetRef(slot: slot, index: $0) }
            .filter { $0 != session.inProgress?.ref && (session.status(of: $0) == .pending || $0 == current) }
            .map { ex.sets[$0.index] }
        // Si el drop era lo último, el sustituto entra con esa serie: sin ninguna no se podía hacer.
        if pending.isEmpty, let open = session.inProgress?.ref, open.slot == slot { pending = [ex.sets[open.index]] }
        clearTransient()
        let base = pendingWork(of: slot)?.weight ?? 0
        let weight = alternative.suggestion.weight
        // Sin peso propuesto (nunca lo has hecho y no hay estimado), el peso del original no sirve (de sentadilla 100 kg a
        // prensa 100 kg): las de trabajo quedan en 0 para que la placa pida "Elige el peso", y sus calentamientos se quitan
        // (no hay de qué sacar su porcentaje).
        let unknown = !alternative.isBodyweight && weight == nil
        let inRoutine = canReplaceInRoutine(slot: slot)
        let replacement = store?.exercise(alternative.key)
        var defaultSpec: SetSpec?
        if let store, let replacement {
            let details = Planner.info(for: replacement, history: store.history())
            info[alternative.key] = details
            defaultSpec = replacement.defaultSpec(last: details.lastTime, seconds: details.lastSeconds)
        }
        var sets: [SetSpec] = pending.map { spec in
            if let defaultSpec, spec.kind.isWorking, spec.kind.isTimed || defaultSpec.kind.isTimed { return defaultSpec }
            var s = spec
            if s.kind == .drop { s.kind = .normal; s.dropWeights = [] }
            if alternative.isBodyweight || unknown {
                s.weight = 0
            } else if let weight {
                s.weight = s.kind == .warmup && base > 0 ? Weight.clean(alternative.loadKind.equipment.rounded(spec.weight * weight / base)) : weight
            }
            return s
        }
        if unknown || defaultSpec?.kind.isTimed == true, sets.contains(where: { $0.kind != .warmup }) {
            sets.removeAll { $0.kind == .warmup }
        }
        var newSlot: String?
        closingOpenDrop {
            newSlot = $0.replaceExercise(slot, with: alternative.key, name: alternative.name, sets: sets.isEmpty ? nil : sets,
                                         scope: scope, reason: reason)
            if let newSlot { clearReusedSlot(newSlot, in: &$0) }
        }
        if scope == .always, inRoutine, let replacement, let defaultSpec {
            store?.replaceInRoutine(ex.exerciseID, with: replacement, weight: alternative.isBodyweight ? 0 : weight ?? 0,
                                    defaultSpec: defaultSpec)
        }
        store?.save(session)
        rest = nil
        effortPrompt = nil
        syncDraft(force: true)
        publishActivity()
        return newSlot
    }

    /// Las series de trabajo que le faltan a un ejercicio (las que pasan al sustituto): "4 × 12" en Reemplazar.
    func pendingWorkingSets(of slot: String) -> Int {
        guard let ex = session.exercise(slot) else { return 0 }
        let count = ex.sets.indices.filter { index in
            let ref = SetRef(slot: slot, index: index)
            return ex.sets[index].kind.isWorking && ref != session.inProgress?.ref && (session.status(of: ref) == .pending || ref == current)
        }.count
        // Con solo un drop a medias, al sustituto pasa esa serie.
        return count == 0 && session.inProgress?.ref.slot == slot ? 1 : count
    }

    /// "Siempre en …" solo cambia algo si el ejercicio está en la rutina (no en la sesión libre ni en uno agregado hoy).
    func canReplaceInRoutine(slot: String) -> Bool {
        guard !isFree, let ex = session.exercise(slot), let store else { return false }
        return store.routineItem(exerciseKey: ex.exerciseID) != nil
    }

    // MARK: Quitar y ordenar

    /// Quita un ejercicio de hoy (no cambia la rutina) y ofrece deshacer.
    func removeExercise(_ slot: String) {
        guard let ex = session.exercise(slot) else { return }
        let before = session
        let logs = session.logs.filter { $0.ref.slot == slot }
        session.removeExercise(slot)
        store?.removeAll(slot: slot, session: session)
        if rest?.after.slot == slot || rest?.then.ref.slot == slot { rest = nil }
        effortPrompt = nil
        undo = UndoNotice(kind: .removed(name: ex.name, before: before, logs: logs), shownAt: clock.now)
        syncDraft(force: true)
        publishActivity()
    }

    /// Mueve un bloque (ejercicio o superserie), solo hoy.
    func moveBlock(at from: Int, to destination: Int) {
        guard from != destination else { return }
        dropSnapshotUndo()
        session.moveBlock(at: from, to: destination)
        store?.save(session)
        publishActivity()
    }

    func moveBlock(_ block: [String], by offset: Int) {
        guard let index = session.blocks.firstIndex(of: block) else { return }
        let target = index + offset
        guard session.blocks.indices.contains(target) else { return }
        moveBlock(at: index, to: target)
    }

    // MARK: Plan de hoy

    /// "Empezar desde aquí".
    func start(from slot: String) {
        guard session.steps.contains(where: { $0.slot == slot && session.status(of: $0) == .pending }) else { return }
        clearTransient()
        closingOpenDrop { $0.start(fromExercise: slot) }
        rest = nil
        effortPrompt = nil
        syncDraft(force: true)
        publishActivity()
    }

    func setSuggestedWarmup(_ on: Bool) {
        suggestedWarmup = on
        dropSnapshotUndo()
        // Encendido a media sesión: los pesados que no se han tocado reciben su aproximación.
        if on { Self.addSuggestedWarmups(&session, info: info) }
        session.setWarmupsSkipped(!on)
        store?.savePreferences(suggestedWarmup: on)
        store?.save(session)
        syncDraft(force: true)
        retargetRest()
        publishActivity()
    }

    /// Agrega las series de aproximación de `WarmupPlanner` (CenitCore) a los ejercicios pesados sin calentamiento que
    /// todavía no se tocan.
    static func addSuggestedWarmups(_ session: inout WorkoutSession, info: [String: ExerciseInfo]) {
        let candidates = session.exercises.map { exercise in
            WarmupPlanner.Candidate(id: exercise.id, sets: exercise.sets,
                                    equipment: info[exercise.exerciseID]?.loadKind.equipment ?? .free,
                                    isBodyweight: info[exercise.exerciseID]?.isBodyweight ?? false)
        }
        for (slot, warmups) in WarmupPlanner.suggest(candidates) { session.insertWarmups(warmups, into: slot) }
    }

    func setBenchMode(_ on: Bool) {
        benchMode = on
        store?.savePreferences(benchMode: on)
    }

    /// Minutos que faltan, aproximados: cada serie pendiente con su descanso planeado y unos 40 s de trabajo.
    var remainingMinutes: Int {
        let pending = session.steps.filter { session.status(of: $0) == .pending || $0 == current }
        let seconds = pending.reduce(0) { total, ref in
            let spec = session.spec(ref)
            return total + 40 + session.restDurations.automaticSeconds(.work, reps: spec?.kind.isTimed == true ? nil : spec?.reps)
        }
        return Int((Double(seconds) / 60).rounded())
    }

    // MARK: Agregar ejercicio

    /// Agrega un ejercicio de la biblioteca al final de hoy: 3 series con el peso de la última vez.
    @discardableResult
    func addExercise(key: String) -> String? {
        guard let store, let exercise = store.exercise(key) else { return nil }
        let history = store.history()
        let last = history.lastTop(of: key)
        let spec = exercise.defaultSpec(last: last, seconds: history.lastSeconds(of: key))
        clearTransient()
        let slot = session.addExercise(SessionExercise(exerciseID: key, name: exercise.localizedName, sets: Array(repeating: spec, count: 3)))
        clearReusedSlot(slot, in: &session)
        info[key] = Planner.info(for: exercise, history: history)
        store.save(session)
        // Si es lo que toca ahora (sesión libre, o ya no quedaba nada), la tarjeta toma su peso y sus reps.
        syncDraft()
        retargetRest()
        publishActivity()
        return slot
    }

    // MARK: Lado

    /// El lado que propone la placa: si la anterior por lado de hoy fue de un solo lado, el otro (izquierdo, derecho,
    /// izquierdo…); si no, lo planeado (normalmente los dos).
    static func suggestedSide(for spec: SetSpec, after previous: SetLog?) -> SetSide {
        guard spec.kind == .unilateral else { return .both }
        switch previous?.side {
        case .left: return .right
        case .right: return .left
        default: return spec.side
        }
    }

    /// Solo compara series unilaterales de este lugar. La otra pierna puede usar un peso distinto.
    func pendingSide(in slot: String) -> SetSide? {
        let balance = session.logs.reduce(into: 0) { value, log in
            guard log.ref.slot == slot, log.kind == .unilateral else { return }
            switch log.side {
            case .left: value += 1
            case .right: value -= 1
            case .both: break
            }
        }
        guard balance != 0 else { return nil }
        return balance > 0 ? .right : .left
    }

    var pendingWorkCount: Int {
        session.exercises.reduce(0) { $0 + pendingWorkingSets(of: $1.id) }
    }

    /// La serie que toca es por lado: la placa deja elegir el lado.
    var offersSide: Bool {
        !isResting && !isPaused && effortPrompt == nil && currentSpec?.kind == .unilateral
    }

    func setSide(_ side: SetSide) {
        clearTransient()
        draftSide = side
    }

    /// "Crear «…»" en Agregar ejercicio: lo crea en la biblioteca y lo agrega al final de hoy.
    @discardableResult
    func createExercise(_ draft: ExerciseDraft) -> String? {
        guard let store, draft.canSave else { return nil }
        return addExercise(key: store.createExercise(draft, now: clock.now))
    }

    // MARK: Editar una serie hecha

    /// Corrige una serie hecha. Si la había contado el reloj, es "confirmar o corregir": con otro número queda
    /// corregida (`watchCorrected`); guardada como estaba, confirmada (`watchConfirmed`).
    func editDoneSet(_ ref: SetRef, weight: Double, reps: Int, effort: EffortLevel?) {
        guard let log = session.log(ref) else { return }
        editDoneSet(ref, DoneSetChange(weight: weight, reps: reps, effort: effort, seconds: log.seconds, dropSegments: log.dropSegments,
                                       side: log.side))
    }

    /// Corrige una serie hecha con todo lo que se toca: también los segundos (T1-B), los tramos (T3-B) y el lado (T4-B).
    func editDoneSet(_ ref: SetRef, _ change: DoneSetChange) {
        guard let log = session.log(ref) else { return }
        dropSnapshotUndo()
        let weight = change.weight, reps = change.reps
        let changed = log.performance != SetPerformance(weight: weight, reps: reps)
        let source: RepSource = log.source.isFromWatch ? log.source.reviewed(changed: changed) : .manual
        session.editLog(ref, performance: SetPerformance(weight: weight, reps: reps), rpe: .some(change.effort?.rpe),
                        seconds: log.kind.isTimed ? .some(change.seconds) : nil, source: source,
                        dropSegments: change.dropSegments, side: change.side, kind: change.kind, phoneEditedAt: clock.now)
        carryCorrectedWeight(from: ref)
        if let updated = session.log(ref) { store?.updateSet(updated, session: session) }
        if log.source.isFromWatch { dismissWatchNotice(ref) }
        publishActivity()
    }

    /// Corregir el peso de una serie también lo corrige en las que faltan (si la placa no se había cambiado a mano).
    private func carryCorrectedWeight(from ref: SetRef) {
        let shown = currentSpec?.weight
        if session.carryWeight(from: ref), let shown, abs(draftWeight - shown) < 1e-9, let updated = currentSpec, editor == nil {
            draftWeight = updated.weight
        }
    }

    // MARK: Tipo de serie

    /// Los tipos que se eligen en la sesión: los mismos del editor de rutina.
    static let sessionKinds: [SetKind] = RoutineDraft.editableKinds

    /// Cambia el tipo de una serie que falta, solo hoy: por tiempo con los segundos de la última vez (o 45), de vuelta a
    /// reps con las de otra serie del ejercicio (o 10) y un drop con su tramo al 60 %.
    func setKind(_ kind: SetKind, for ref: SetRef) {
        guard let exercise = session.exercise(ref.slot), let spec = session.spec(ref) else { return }
        let info = info(for: exercise)
        let reps = exercise.sets.compactMap { $0.kind.isTimed ? nil : $0.reps }.first ?? 10
        let weight = ref == current && !spec.kind.isTimed ? draftWeight : spec.weight
        let drops = SetSpec.followingDrops([], from: 0, to: weight, equipment: info?.loadKind.equipment ?? .free).map(Weight.clean)
        guard session.setKind(kind, for: ref, seconds: info?.lastSeconds ?? 45, reps: reps, dropWeights: drops) else { return }
        clearTransient()
        store?.save(session)
        // La placa toma lo planeado del tipo nuevo; el peso que ya se había elegido se queda.
        if ref == current {
            syncDraft(force: true)
            if !kind.isTimed, !spec.kind.isTimed { draftWeight = weight }
        }
        publishActivity()
    }

    /// "Borrar esta serie": vuelve a quedar pendiente.
    func deleteDoneSet(_ ref: SetRef) {
        // «Deshacer» quitaría otra: la última que quede.
        clearTransient()
        session.removeLog(ref)
        store?.remove(ref, session: session)
        if rest?.after == ref { rest = nil }
        if effortPrompt == ref { effortPrompt = nil }
        // Solo el mismo ejercicio puede recuperar un peso anterior al quitar el registro.
        syncDraft(force: current?.slot == ref.slot)
        retargetRest()
        publishActivity()
    }

    // MARK: Apple Watch

    /// El reloj detectó el fin de una serie: se marca como el botón "Hecha", con su origen. Si se estaba descansando, la
    /// persona empezó sin tocar nada: el descanso se cierra y se marca la que toca. Si el reloj hablaba de otra serie (el
    /// iPhone ya avanzó), no se marca nada. Devuelve la serie marcada.
    @discardableResult
    func completeFromWatch(_ report: WatchSetReport) -> SetRef? {
        guard summary == nil, let ref = current, let spec = session.spec(ref), report.ref == nil || report.ref == ref,
              !spec.kind.isTimed else { return nil }
        if isPaused { resume() }
        if isResting { endRest(ready: false) }
        complete(source: .watchAutomatic, reps: report.repsToLog(planned: draftReps), at: report.end)
        return session.log(ref) != nil ? ref : nil
    }

    /// La corrección sin conexión incluye el tiempo, el lado y los tramos. Guardar y publicar una sola vez.
    func applyWatchCorrection(_ received: SetLog) {
        let ref = received.ref
        guard let before = session.log(ref), before.exerciseID == received.exerciseID else { return }
        session.editLog(ref, performance: received.performance, rpe: received.rpe.map { .some($0) },
                        seconds: received.seconds.map { .some($0) }, source: received.source,
                        dropSegments: received.dropSegments, side: received.side, kind: received.kind)
        guard let updated = session.log(ref), updated != before else { return }
        dropSnapshotUndo()
        if updated.performance.weight != before.performance.weight { carryCorrectedWeight(from: ref) }
        store?.updateSet(updated, session: session)
        publishActivity()
    }

    /// Después de "Hecha" en el reloj, la corona dijo otras reps. Corrige esa serie (sea del reloj o manual) sin cambiar su
    /// origen. Devuelve si cambió algo.
    @discardableResult
    func adjustFromWatch(_ ref: SetRef, reps: Int, weight: Double? = nil) -> Bool {
        guard let log = session.log(ref), reps >= 0 else { return false }
        // Un drop: el reloj pregunta por el tramo que acabas de hacer, el último.
        if weight == nil, log.kind == .drop, let segments = log.correctingLastDrop(reps: reps) {
            guard segments != log.dropSegments else { return false }
            dropSnapshotUndo()
            session.editLog(ref, dropSegments: segments)
            if let updated = session.log(ref) { store?.updateSet(updated, session: session) }
            publishActivity()
            return true
        }
        let performance = SetPerformance(weight: weight ?? log.performance.weight, reps: reps)
        guard performance != log.performance else { return false }
        dropSnapshotUndo()
        session.editLog(ref, performance: performance)
        if performance.weight != log.performance.weight { carryCorrectedWeight(from: ref) }
        if let updated = session.log(ref) { store?.updateSet(updated, session: session) }
        publishActivity()
        return true
    }

    /// La corona del reloj manda el peso con su signo: con ayuda de la máquina es negativo, y así se queda.
    func setWeightFromWatch(_ kilograms: Double) {
        guard kilograms < 0 else { setWeight(kilograms); return }
        guard isBodyweightNow else { return }
        draftWeight = kilograms
    }

    /// El esfuerzo que se eligió en el reloj al terminar sin iPhone. El reloj ya lo ligó en Salud: aquí solo se guarda.
    func takeWatchEffort(_ level: EffortLevel) {
        guard !effortChosen else { return }
        effort = level
        if let summary { self.summary = session.summary(effort: level, health: summary.health, now: summary.endedAt) }
        store?.saveEffort(level)
    }

    /// Lo que el reloj mandó con la sesión en su Fin entró al historial: la sesión abierta en pantalla toma esa misma foto.
    /// Sin esto, «Seguir entrenando» la reabría sin esa serie y marcarla otra vez la duplicaba.
    func takeLateSets() {
        guard let summary, isFinished, !isDiscarded, let store, !store.isGone, let saved = store.workout.session, saved != session else { return }
        session = saved
        self.summary = saved.summary(effort: effortChosen ? effort : nil, health: summary.health, now: summary.endedAt)
        if !effortChosen, let effort { self.summary?.effort = effort }
    }

    /// Una serie por tiempo que el reloj paró antes: sus segundos reales. Devuelve si cambió algo.
    @discardableResult
    func setSecondsFromWatch(_ ref: SetRef, seconds: Int) -> Bool {
        guard let log = session.log(ref), log.kind.isTimed, seconds >= 0, log.seconds != seconds else { return false }
        dropSnapshotUndo()
        session.editLog(ref, seconds: .some(seconds))
        if let updated = session.log(ref) { store?.updateSet(updated, session: session) }
        publishActivity()
        return true
    }

    /// El aviso de deshacer es de un salto (de serie o de ejercicio): «Deshacer» del reloj lo regresa.
    var undoesSkip: Bool {
        switch undo?.kind {
        case .skipped?, .skippedExercise?: true
        default: false
        }
    }

    /// «Deshacer» en el reloj regresa el ejercicio que saltaste ahí. Nunca quita una serie.
    @discardableResult
    func unskipFromWatch(_ slot: String) -> Bool {
        if case .skippedExercise? = undo?.kind { performUndo(); return true }
        guard session.unskipExercise(slot) else { return false }
        undo = nil
        rest = nil
        effortPrompt = nil
        store?.save(session)
        syncDraft(force: true)
        publishActivity()
        return true
    }

    /// CAMBIAR-A: «Cambiar por» en el reloj, solo hoy, con el peso que enseñaba la ficha del reloj.
    @discardableResult
    func replaceFromWatch(_ slot: String, with key: String) -> Bool {
        guard let exercise = session.exercise(slot), !session.exercises.contains(where: { $0.exerciseID == key }), pendingWorkingSets(of: slot) > 0,
              var alternative = alternatives(for: slot, reason: .busy).first(where: { $0.key == key }) else { return false }
        if let offered = watchCard(for: exercise.exerciseID)?.swaps?.first(where: { $0.key == key }) { alternative.suggestion.weight = offered.weight }
        return replace(slot, with: alternative, scope: .today, reason: .busy) != nil
    }

    /// Lo que el reloj cambió del plan sin conexión, y un lugar para la serie que hizo. Devuelve la serie con su lugar aquí.
    func receivePlan(_ item: WatchOfflineItem, for log: SetLog) -> SetLog {
        let before = (session.exercises, session.skipped)
        if let plan = item.plan { session.adoptPlan(plan, skipped: item.skipped ?? []) }
        let name = item.plan?.first { $0.exerciseID == log.exerciseID }?.name ?? store?.exercise(log.exerciseID)?.localizedName ?? log.exerciseID
        let placed = session.makeRoom(for: log, name: name)
        guard session.exercises != before.0 || session.skipped != before.1 else { return placed }
        for exercise in session.exercises where !before.0.contains(where: { $0.id == exercise.id && $0.exerciseID == exercise.exerciseID }) {
            clearReusedSlot(exercise.id, in: &session)
        }
        if let store {
            for exercise in session.exercises where info[exercise.exerciseID] == nil {
                if let found = store.exercise(exercise.exerciseID) { info[exercise.exerciseID] = Planner.info(for: found, history: store.history()) }
            }
            store.save(session)
        }
        if !isResting { syncDraft(force: true) }
        publishActivity()
        return placed
    }

    /// Apunta a la serie que el reloj marcó sin conexión, para marcar esa y no otra.
    func aimFromWatch(_ ref: SetRef) -> Bool {
        guard session.aim(at: ref) else { return false }
        syncDraft(force: true)
        return true
    }

    /// "Confirmar o corregir" desde el reloj.
    func reviewWatchSet(_ ref: SetRef, review: SetReview) {
        guard let log = session.log(ref), log.source.isFromWatch else { return }
        dropSnapshotUndo()
        switch review {
        case .notASet:
            // "No fue una serie": se deshace si es la última; si ya hay otra después, queda para corregir a mano.
            dismissWatchNotice(ref)
            if session.logs.last?.ref == ref, session.inProgress == nil { undoLast() }
            return
        case .confirmed:
            session.editLog(ref, source: log.source.reviewed(changed: false))
        case .corrected, .correctedLoad:
            // "Cambiar" en el reloj también corrige el peso.
            let performance = SetPerformance(weight: review.weight ?? log.performance.weight, reps: review.reps ?? log.performance.reps)
            let changed = performance != log.performance
            session.editLog(ref, performance: performance, source: log.source.reviewed(changed: changed))
        }
        if let updated = session.log(ref) { store?.updateSet(updated, session: session) }
        dismissWatchNotice(ref)
        publishActivity()
    }

    /// La serie que contó el reloj y nadie ha revisado (`watchAutomatic`). El aviso de la sesión la nombra con "Corregir"
    /// y la placa le pone el relojito bajo el punto. Nil si la revisaron o si no la contó el reloj.
    func unreviewedWatchSet(_ ref: SetRef) -> SetLog? {
        guard let log = session.log(ref), log.source.needsReview else { return nil }
        return log
    }

    /// El aviso es de una serie del reloj sin revisar: dice "Tu reloj contó…" y su botón es "Corregir".
    var watchNotice: SetRef? {
        guard case .set(let ref) = undo?.kind, unreviewedWatchSet(ref) != nil else { return nil }
        return ref
    }

    /// "Eran N±1": lo más probable del otro lado de lo que contó el reloj, con las reps planeadas de la serie
    /// (`WatchRepAlternative`). Nil si no hay nada que revisar.
    func watchAlternativeReps(_ ref: SetRef) -> Int? {
        guard let log = unreviewedWatchSet(ref), session.spec(ref)?.kind.isTimed != true else { return nil }
        return WatchRepAlternative.likely(counted: log.performance.reps, planned: session.spec(ref)?.reps)
    }

    /// Ya revisada, el aviso de esa serie ("Corregir") ya no tiene qué ofrecer.
    private func dismissWatchNotice(_ ref: SetRef) {
        if case .set(let shown) = undo?.kind, shown == ref { undo = nil }
    }

    func acknowledgeRestRequest(_ id: UUID) -> Bool {
        guard !acknowledgedRestRequests.contains(id) else { return false }
        acknowledgedRestRequests = Array((acknowledgedRestRequests + [id]).suffix(32))
        return true
    }

    private func watchNames(for display: WatchSetDisplay) -> WatchWorkoutNames? {
        guard let store else { return nil }
        var names: [String: WatchLocalizedName] = [:]
        let keys = Set(session.exercises.map(\.exerciseID) + (display.freeChoices ?? []).map(\.key))
        for key in keys {
            if let exercise = store.exercise(key) {
                names[key] = WatchLocalizedName(spanish: exercise.name, english: exercise.nameEN)
            }
        }
        return WatchWorkoutNames(routine: watchRoutineName, exercises: names)
    }

    /// Lo que el reloj necesita saber: la serie que toca, de qué ejercicio, y si se descansa o ya se terminó.
    var watchState: WatchSessionState {
        let ref = summary == nil ? current : nil
        let exercise = ref.flatMap { session.exercise($0.slot) }
        let spec = ref.flatMap { session.spec($0) }
        let display = watchDisplay
        var state = WatchSessionState(routineName: session.routineName, current: ref, exerciseKey: exercise?.exerciseID,
                                 exerciseName: exercise?.name, mobility: exercise.map { WristMobility.guess(exerciseKey: $0.exerciseID) },
                                 // Por tiempo, `draftWeight` son los segundos: el peso es el de la serie.
                                 weight: spec.map { $0.kind.isTimed ? (weighsTimed ? draftLoad : $0.weight) : draftWeight },
                                 plannedReps: spec?.reps, isTimed: spec?.kind.isTimed ?? false,
                                 isResting: isResting, isFinished: summary != nil, display: display,
                                 snapshot: watchSnapshot, workout: watchWorkoutID)
        state.acknowledgedRestRequests = acknowledgedRestRequests
        state.names = watchNames(for: display)
        return state
    }

    // MARK: Live Activity

    /// Empieza la actividad (al empezar la sesión, con la app al frente).
    func startActivity() {
        guard let activity, summary == nil else { return }
        activity.start(activityAttributes, state: activityState(now: clock.now))
        activityPublishedAt = clock.now
    }

    /// Al relanzar la app: retoma la actividad que siga viva o empieza otra.
    func resumeActivity() {
        guard let activity, summary == nil else { return }
        if activity.resume() {
            publishActivity()
        } else {
            startActivity()
        }
    }

    /// Limita las lecturas de pulso a una cada 5 s, salvo el paso del mínimo a la lectura.
    func publishActivity(throttled: Bool = false, alert: Bool = false) {
        if !throttled {
            watch?.publish(watchState)
            syncRestAlert()
        }
        guard let activity, summary == nil else { return }
        let date = clock.now
        if throttled, let last = activityPublishedAt, date.timeIntervalSince(last) < Self.activityPulseInterval {
            guard let rest, case .heartRate(_, let minimum, _, _, _) = rest.plan else { return }
            let cutoff = rest.startedAt.addingTimeInterval(Double(minimum))
            guard last < cutoff, date >= cutoff else { return }
        }
        activityPublishedAt = date
        activity.update(activityState(now: date), alert: alert)
    }

    func endActivity() {
        activity?.end()
        activityPublishedAt = nil
        restAlertRequest = nil
        restAlert?.cancel()
    }

    /// El aviso del descanso suena (y vibra) si Ajustes tiene encendido el sonido o la vibración del fin del descanso.
    var restAlertSound: Bool {
        guard let context = store?.context, let settings = try? context.fetch(FetchDescriptor<AppSettings>()).first else { return true }
        return settings.restEndSound || settings.restEndVibration
    }

    /// Siri o Atajos: marca la serie que toca con el peso (kilos) y las reps que se dijeron; lo que no se dijo queda como en
    /// la placa. En una serie por tiempo las reps no aplican y el peso es el lastre (si la serie lleva peso).
    func completeFromIntent(kilograms: Double?, reps: Int?) {
        guard summary == nil else { return }
        // Un peso inválido no debe convertirse en la confirmación implícita de una barra vacía.
        if let kilograms {
            let rounded = Weight.clean(kilograms)
            guard rounded.isFinite, kilograms == 0 || rounded > 0 else { return }
        }
        if isPaused { resume() }
        if isResting { endRest(ready: false) }
        let timed = currentSpec?.kind.isTimed == true
        if let kilograms {
            if !timed {
                draftWeight = Weight.clean(kilograms)
                // Igual que en el teclado, solo dictar cero elige cero. Omitir el peso conserva el borrador.
                zeroWeightChosen = kilograms == 0
            } else if weighsTimed {
                draftLoad = Weight.clean(kilograms)
            }
        }
        if let reps, !timed { draftReps = max(0, reps) }
        // Sin peso elegido no se marca un 0 en silencio; Siri pide abrir Cénit.
        guard !weightMissing else { return }
        complete(finishOnLast: false)
    }

    /// La serie que toca pide peso y no tiene (primera vez): fuera de la app no se puede marcar. Como `needsWeight`, pero
    /// sin mirar el descanso ni la pregunta del esfuerzo.
    var weightMissing: Bool {
        guard let spec = currentSpec, let ex = currentExercise, takesWeight(spec, of: ex) else { return false }
        return draftWeight <= 0 && !zeroWeightChosen
    }

    /// Una serie que aún no toca y no trae peso: falta elegirlo.
    func asksWeight(_ spec: SetSpec, of ex: SessionExercise) -> Bool { takesWeight(spec, of: ex) && spec.weight <= 0 }

    /// El peso corporal, los calentamientos y las series por tiempo sí van en 0.
    private func takesWeight(_ spec: SetSpec, of ex: SessionExercise) -> Bool {
        spec.kind.isWorking && !spec.kind.isTimed && info(for: ex)?.isBodyweight != true
    }

    /// "Elige el peso" desde la Live Activity o la isla: la serie que toca, sin peso, con el teclado abierto. Si no le falta
    /// peso (se eligió mientras tanto) solo queda la sesión abierta.
    func openWeightKeypad() {
        guard summary == nil else { return }
        clearResumeLine()
        if isPaused { resume() }
        guard weightMissing, !isResting else { return }
        if editor != .keypad { openKeypad() }
    }

    /// Un botón de la Live Activity o de la isla.
    func handle(_ action: CenitActivityAction) {
        guard summary == nil else { return }
        if isPaused { resume() }
        switch action {
        case .completeSet:
            if isResting { endRest(ready: false) }
            // Sin peso elegido no se marca un 0 desde la pantalla bloqueada; la placa sigue pidiendo "Elige el peso".
            guard !weightMissing else { publishActivity(); return }
            complete(finishOnLast: false)
        case .skipSet: skipCurrent(finishWhenDone: false)
        case .skipRest: endRest(ready: false)
        case .extendRest: extendRest(by: 30)
        // «−30 s» de la pantalla bloqueada y la isla; `extendRest` cuida que no baje de lo que ya pasó.
        case .shortenRest: extendRest(by: -30)
        }
    }
}

/// La nota «solo de hoy» de un ejercicio: lo que escribiste y las notas rápidas elegidas.
struct TodayNoteParts: Equatable {
    static let separator = " · "
    /// Lo escrito a mano («Me dolió el codo en la 3»).
    var free: String
    /// Las notas rápidas elegidas, en su orden.
    var quick: [String]

    init(free: String, quick: [String]) {
        self.free = free.trimmingCharacters(in: .whitespacesAndNewlines)
        self.quick = quick
    }

    /// Lo que se guarda en las series de hoy: lo escrito primero y luego las rápidas. Nil si no hay nada.
    var combined: String? {
        let parts = (free.isEmpty ? [] : [free]) + quick
        return parts.isEmpty ? nil : parts.joined(separator: Self.separator)
    }

    /// Al retomar una sesión (iOS cerró la app) solo queda la nota junta: lo que coincide con una nota rápida se marca
    /// otra vez y lo demás vuelve al campo de texto.
    init(combined: String?, known: [String]) {
        let pieces = (combined ?? "").components(separatedBy: Self.separator).filter { !$0.isEmpty }
        self.init(free: pieces.filter { !known.contains($0) }.joined(separator: Self.separator),
                  quick: pieces.filter { known.contains($0) })
    }
}

enum Weight {
    /// Quita el ruido de punto flotante (34.000000001 → 34) en la unidad **de los discos del gimnasio activo**: con discos
    /// de libras limpia centésimas de libra (135 lb guardadas, 61.23496995 kg, no se vuelven 61.23 kg); con discos de kilos
    /// y la app en libras, 60 kg se quedan en 60 kg (y se ven 132.3 lb), en lugar de moverse a 132.28 lb = 60.0002 kg.
    static func clean(_ value: Double) -> Double { ActiveGym.setup.unit.clean(value) }
}

// MARK: - Auditoría (parte A): lo que la placa dice y anuncia

extension SessionModel {
    /// La siguiente acción quita el aviso de deshacer y lo que solo dura un momento.
    func clearTransient() {
        undo = nil
        clearResumeLine()
    }

    func clearResumeLine() {
        resumeLine = nil
        resumeShownAt = nil
    }

    /// Lo dice VoiceOver: serie hecha, descanso terminado, récord. Sin VoiceOver no suena nada.
    func announce(_ text: String) {
        lastAnnouncement = text
        AccessibilityNotification.Announcement(text).post()
    }

    /// Al volver a la app con la sesión abierta: "Seguimos · Press inclinado, serie 3".
    func showResume() {
        guard let ref = current, let exercise = session.exercise(ref.slot) else { return }
        resumeLine = session.number(of: ref)?.isWarmup == true
            ? String(localized: "Seguimos · \(exercise.name), calentamiento \(setNumber(ref))",
                     comment: "Al volver a la app con la sesión abierta: el ejercicio y el calentamiento que sigue")
            : String(localized: "Seguimos · \(exercise.name), serie \(setNumber(ref))",
                     comment: "Al volver a la app con la sesión abierta: el ejercicio y la serie que siguen")
        resumeShownAt = clock.now
    }

    /// El número que se dice de una serie. Las de trabajo se cuentan sin el calentamiento ("Serie 1" es la primera de
    /// trabajo) y los calentamientos entre ellos.
    func setNumber(_ ref: SetRef) -> Int { session.number(of: ref)?.number ?? ref.index + 1 }

    /// La última vez que pasó algo en la sesión: la última serie o, sin ninguna, el inicio.
    var lastActivity: Date { session.logs.map(\.completedAt).max() ?? session.startedAt }

    /// La serie actual es la última del entrenamiento: lo que sigue es el Fin (en un drop, después de su último tramo).
    var isLastSet: Bool {
        guard current != nil else { return false }
        if case .finish = session.nextStepAfterSet { return true }
        return false
    }

    /// Este toque termina el entrenamiento (en un drop, solo el último tramo): el botón dice "Hecha y terminar".
    var finishesNow: Bool {
        guard current != nil else { return false }
        if case .finish = session.nextStep { return true }
        return false
    }

    /// Las series de trabajo saltadas de hoy: "quedan 2 sin hacer" en la última (los calentamientos no cuentan).
    var skippedCount: Int { session.skipped.filter { session.spec($0)?.kind.isWorking ?? false }.count }

    /// El récord que rompería la serie con lo que hay en la placa, antes de hacerla.
    var recordPreview: RecordBreak? {
        guard !isResting, effortPrompt == nil, !needsWeight, let ref = current, let spec = session.spec(ref),
              spec.kind.countsForRecords, !spec.kind.isTimed, session.inProgress == nil,
              let exercise = session.exercise(ref.slot), draftWeight > 0 || isBodyweightNow, draftReps > 0 else { return nil }
        let breaks = session.records(ifLogged: SetPerformance(weight: draftWeight, reps: draftReps), exerciseID: exercise.exerciseID)
        return breaks.min { (RecordKind.allCases.firstIndex(of: $0.kind) ?? 0) < (RecordKind.allCases.firstIndex(of: $1.kind) ?? 0) }
    }

    /// El calentamiento con su propia pista: "Calentamiento 1 de 2 · 60 % de 100 kg". Nil si la serie actual no es
    /// calentamiento.
    var warmupLine: String? {
        guard let ref = current, let spec = session.spec(ref), spec.kind == .warmup,
              let exercise = session.exercise(ref.slot) else { return nil }
        let warmups = exercise.sets.indices.filter { exercise.sets[$0].kind == .warmup }
        let number = (warmups.firstIndex(of: ref.index) ?? 0) + 1
        let position = String(localized: "Calentamiento \(number) de \(warmups.count)", comment: "Pista del calentamiento")
        guard let work = exercise.sets.first(where: { $0.kind.isWorking }), work.weight > 0, draftWeight > 0 else { return position }
        let percent = CenitFormat.percent(draftWeight / work.weight)
        return String(localized: "\(position) · \(percent) de \(MassText.string(work.weight))",
                      comment: "Pista del calentamiento: posición, porcentaje y la serie de trabajo")
    }
}

/// Lo que VoiceOver dice al marcar una serie.
enum SessionAnnouncement {
    /// "Serie 2 hecha. Récord: press banca, 100 por 6. Descanso de 2 minutos".
    static func done(set number: Int, warmup: Bool, records: [RecordBreak], name: String?, rest: Int?, finished: Bool) -> String {
        var parts = [warmup ? String(localized: "Calentamiento hecho") : String(localized: "Serie \(number) hecha")]
        if let record = records.first, let name {
            let weight = MassText.number(record.performance.weight)
            parts.append(String(localized: "Récord: \(name), \(weight) por \(record.performance.reps)",
                                comment: "VoiceOver al romper un récord"))
        }
        if finished {
            parts.append(String(localized: "Terminaste el entrenamiento"))
        } else if let rest, rest > 0 {
            parts.append(String(localized: "Descanso de \(Duration.seconds(rest).formatted(.units(allowed: [.minutes, .seconds], width: .wide)))",
                                comment: "VoiceOver: el descanso que empieza"))
        }
        return parts.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }.joined(separator: ". ")
    }
}

// MARK: - Guardado en Salud

/// Una cola por sesión. Cada cierre espera el guardado o la limpieza del anterior, incluso si la
/// pantalla ya se cerró. Solo el cierre vigente puede publicar resultados en el historial.
@MainActor
@Observable
private final class SessionHealthClosing {
    private(set) var id: UUID?
    private(set) var report: HealthReport?
    private(set) var outcome: HealthSaveOutcome?
    private(set) var task: Task<Void, Never>?
    private var linkedEffort: EffortLevel?
    var watchRecords = false
    var recordsOnlyInCenit = false
    var watchWaitAttempts = 6
    var watchWaitInterval: Duration = .seconds(5)

    func begin(health: HealthSource, range: HealthWorkoutRange, immediate: HealthReport?, store: SessionStore?,
               onReport: @escaping @MainActor (HealthReport) -> Void) {
        let token = UUID()
        id = token
        report = immediate
        let previous = task
        task = Task {
            await previous?.value
            guard id == token else { return }
            if immediate == nil {
                let result = await health.report(for: range)
                guard id == token else { return }
                report = result
                onReport(result)
                store?.updateHealth(result.health)
            }
            guard !recordsOnlyInCenit else { return }
            if watchRecords {
                if let result = await health.associateWithWatch(range, effort: nil), id == token {
                    record(result, store: store)
                }
                return
            }
            let result = await health.save(range, report: report, effort: nil)
            await complete(result, prior: nil, token: token, health: health, range: range, store: store)
        }
    }

    func sync(health: HealthSource, range: HealthWorkoutRange, effort: EffortLevel?, store: SessionStore?) -> Task<Void, Never>? {
        guard !recordsOnlyInCenit, let token = id else { return nil }
        let previous = task
        task = Task {
            await previous?.value
            guard id == token else { return }
            if watchRecords, !isAssociated {
                // El reloj guarda el suyo. Si aún no aparece, HealthBackfill lo busca al abrir.
                let attempts = max(0, watchWaitAttempts)
                for attempt in 0..<attempts {
                    guard id == token, !Task.isCancelled else { return }
                    if let result = await health.associateWithWatch(range, effort: effort) {
                        guard id == token else { return }
                        record(result, store: store)
                        linkedEffort = effort
                        return
                    }
                    if attempt + 1 < attempts {
                        do { try await Task.sleep(for: watchWaitInterval) }
                        catch { return }
                    }
                }
                return
            }
            let prior = outcome
            let relate = effort != linkedEffort ? effort : nil
            let result = await health.update(after: prior, range: range, report: report, effort: relate)
            // Si el reloj reemplazó el entrenamiento del teléfono, el esfuerzo anterior
            // quedó ligado al que se acaba de retirar. Volver a ligarlo una vez al nuevo.
            if id == token, result != prior, case .associated = result, relate == nil, let effort {
                _ = await health.update(after: result, range: range, report: report, effort: effort)
            }
            if id == token, let relate, result != .notSaved { linkedEffort = relate }
            await complete(result, prior: prior, token: token, health: health, range: range, store: store)
        }
        return task
    }

    private var isAssociated: Bool {
        if case .associated = outcome { return true }
        return false
    }

    /// La sesión se borró mientras Salud respondía: lo que se acaba de guardar ahí tampoco se queda.
    private func removeIfGone(_ result: HealthSaveOutcome, health: HealthSource, range: HealthWorkoutRange, store: SessionStore?) async -> Bool {
        guard let store, store.isGone else { return false }
        if case .saved(let savedID) = result { _ = await health.removeWorkout(savedID, range: range) }
        return true
    }

    private func record(_ result: HealthSaveOutcome, store: SessionStore?) {
        outcome = result
        store?.setHealthWorkout(result)
    }

    private func complete(_ result: HealthSaveOutcome, prior: HealthSaveOutcome?, token: UUID,
                          health: HealthSource, range: HealthWorkoutRange, store: SessionStore?) async {
        guard id == token else {
            // La reapertura ya retiró el guardado conocido. Solo limpiar uno creado después.
            if case .saved(let newID) = result, result != prior {
                _ = await health.removeWorkout(newID, range: range)
            }
            return
        }
        if await removeIfGone(result, health: health, range: range, store: store) { return }
        record(result, store: store)
    }

    /// Reabrir o descartar solo retira el entrenamiento propio, nunca el del reloj.
    func clear(health: HealthSource, range: HealthWorkoutRange) {
        id = nil
        let saved = outcome
        outcome = nil
        linkedEffort = nil
        report = nil
        if case .saved(let savedID) = saved {
            let previous = task
            task = Task {
                await previous?.value
                _ = await health.removeWorkout(savedID, range: range)
            }
        }
    }
}

extension WorkoutSummary {
    /// Solo para la copia de la demo. El historial y las series de la sesión conservan sus marcas.
    var hasDemoRecords: Bool {
        !records.isEmpty || !highlights.isEmpty || exercises.contains { $0.hasRecord || $0.sets.contains(where: \.isRecord) }
    }

    mutating func clearDemoRecords() {
        records = []
        highlights = []
        for i in exercises.indices {
            for j in exercises[i].sets.indices { exercises[i].sets[j].isRecord = false }
            exercises[i].hasRecord = exercises[i].sets.contains(where: \.isRecord)
        }
    }
}
