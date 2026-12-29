import Foundation
import CenitCore

/// Lo que el iPhone le cuenta al reloj de la sesión: qué serie toca, de qué ejercicio y si se está descansando.
/// Con eso el reloj elige el perfil del motor (muñeca móvil o fija) y sabe a qué serie corresponde lo que detecte.
public struct WatchSessionState: Codable, Hashable, Sendable {
    public var routineName: String
    public var current: SetRef?
    public var exerciseKey: String?
    public var exerciseName: String?
    public var mobility: WristMobility?
    public var weight: Double?
    public var plannedReps: Int?
    /// Serie por tiempo (plancha): el reloj no detecta nada.
    public var isTimed: Bool
    public var isResting: Bool
    public var isFinished: Bool
    /// Lo que dibujan las pantallas del reloj (Apple Watch v1): la serie, la carga, los puntos y el descanso. Nil si el
    /// iPhone es de antes de las pantallas del reloj.
    public var display: WatchSetDisplay?
    /// La sesión completa del iPhone, para que el reloj siga con ella si se pierde la conexión. Nil si el iPhone es de
    /// antes.
    public var snapshot: WatchSessionSnapshot?
    /// De qué entrenamiento es (inicio y rutina). Con él, el reloj no mezcla el estado de una sesión con otra (m4). Nil si el
    /// iPhone es de antes.
    public var workout: WatchWorkoutID?
    /// Los cambios de descanso ya recibidos. Nil en un iPhone anterior a este protocolo.
    public var acknowledgedRestRequests: [UUID]?
    public var names: WatchWorkoutNames?
    /// Cuándo lo mandó el iPhone (se pone al salir). Nil: un iPhone de antes.
    public var sentAt: Date?

    public func localized(in language: String) -> Self {
        guard let names else { return self }
        let exerciseNames = names.exercises.mapValues { $0.name(in: language) }
        var result = self
        result.routineName = names.routine?.name(in: language) ?? routineName
        if let exerciseKey, let name = exerciseNames[exerciseKey] { result.exerciseName = name }
        if let session = snapshot?.session { result.snapshot?.session = names.localized(session, in: language) }
        if var display {
            if let key = display.exerciseID, let name = exerciseNames[key] { display.exercise = name }
            display.exercises = display.exercises?.map { row in
                var row = row
                if let key = row.exerciseID, let name = exerciseNames[key] { row.name = name }
                return row
            }
            display.freeChoices = display.freeChoices?.map { choice in
                var choice = choice
                if let name = exerciseNames[choice.key] { choice.name = name }
                return choice
            }
            if var summary = display.summary {
                summary.recordLines = summary.recordLines?.map { record in
                    var record = record
                    if let key = record.exerciseID, let name = exerciseNames[key] { record.name = name }
                    return record
                }
                display.summary = summary
            }
            result.display = display
        }
        return result
    }

    public init(routineName: String, current: SetRef?, exerciseKey: String?, exerciseName: String?, mobility: WristMobility?,
                weight: Double?, plannedReps: Int?, isTimed: Bool, isResting: Bool, isFinished: Bool,
                display: WatchSetDisplay? = nil, snapshot: WatchSessionSnapshot? = nil, workout: WatchWorkoutID? = nil) {
        self.routineName = routineName
        self.current = current
        self.exerciseKey = exerciseKey
        self.exerciseName = exerciseName
        self.mobility = mobility
        self.weight = weight
        self.plannedReps = plannedReps
        self.isTimed = isTimed
        self.isResting = isResting
        self.isFinished = isFinished
        self.display = display
        self.snapshot = snapshot
        self.workout = workout
        acknowledgedRestRequests = nil
    }

    /// Si el reloj debe estar buscando una serie ahora.
    public var detects: Bool { current != nil && !isTimed && !isFinished }
}

/// El estado viaja por dos caminos (la sesión reflejada y WatchConnectivity) y uno viejo puede llegar después del nuevo. El
/// reloj regresaba a la serie de antes y ahí se quedaba: en el descanso no sale otro estado que lo corrija.
public struct WatchStateOrder: Sendable {
    /// Más atrás que esto no es un mensaje atrasado: al iPhone le cambiaron la hora.
    public static let window: TimeInterval = 60
    private var latest: Date?

    public init() {}

    /// Si este estado vale. El mismo dos veces sí (el que llegó antes de abrir el entrenamiento se vuelve a leer).
    public mutating func accepts(_ state: WatchSessionState) -> Bool {
        guard let sent = state.sentAt else { return true }
        if let latest, sent < latest, latest.timeIntervalSince(sent) < Self.window { return false }
        latest = sent
        return true
    }
}

/// Quién es un entrenamiento entre el reloj y el iPhone: su inicio y su rutina (lo mismo que reconoce la cola, `owns`).
/// Todo aviso que cierra o cambia una sesión lo lleva, para que uno tardío no toque la siguiente (m4).
public struct WatchWorkoutID: Codable, Hashable, Sendable {
    public var startedAt: Date
    public var routineKey: String

    public init(startedAt: Date, routineKey: String) {
        self.startedAt = startedAt
        self.routineKey = routineKey
    }

    /// Si un elemento de la cola es de este entrenamiento.
    public func owns(_ item: WatchOfflineItem) -> Bool {
        item.workoutStart == startedAt && item.routineKey == routineKey
    }
}

/// Lo que manda el reloj al empezar por su cuenta.
public struct WatchStartRequest: Codable, Hashable, Sendable {
    /// La rutina que enseñaba el reloj («Hoy · Pierna»): el iPhone abre esa y no otra. Nil: la que toque hoy.
    public var routineKey: String?
    /// El entrenamiento que el reloj ya lleva solo (empezó sin iPhone y el iPhone volvió): el iPhone lo toma como su
    /// sesión abierta en vez de abrir otra.
    public var workout: OfflineWorkout?

    public init(routineKey: String?, workout: OfflineWorkout? = nil) {
        self.routineKey = routineKey
        self.workout = workout
    }
}

/// La copia viva de la sesión del iPhone. Viaja en cada `state`; si se corta la conexión, el reloj sigue con ella
/// (`OfflineWorkout(snapshot)`) y lo que haga llega al mismo entrenamiento del iPhone (mismo inicio y rutina).
public struct WatchSessionSnapshot: Codable, Hashable, Sendable {
    public var routineKey: String
    public var trainingType: String
    public var unit: WeightUnit
    /// La sesión sin el historial de récords (pesa poco; sin iPhone el reloj no celebra récords).
    public var session: WorkoutSession
    public var lastTimes: [String: WatchLoad]
    /// El descanso que corre en el iPhone.
    public var rest: WatchSetDisplay.Rest?
    public var zones: HeartRateZones?
    /// El peso preparado para la serie que toca, si no es el planeado: si se corta la conexión, no se pierde.
    public var draftWeight: Double?
    /// Los ejercicios que piden elegir el peso antes de marcar.
    public var weightless: Set<String>?
    /// El plan de ese descanso: sin iPhone, «−30» tampoco baja una pesada de 2:00. Nil: un iPhone de antes.
    public var restPlan: RestPlan?

    public init(routineKey: String, trainingType: String, unit: WeightUnit, session: WorkoutSession,
                lastTimes: [String: WatchLoad], rest: WatchSetDisplay.Rest?, zones: HeartRateZones?,
                draftWeight: Double? = nil, weightless: Set<String>? = nil, restPlan: RestPlan? = nil) {
        self.restPlan = restPlan
        self.draftWeight = draftWeight
        self.weightless = weightless
        self.routineKey = routineKey
        self.trainingType = trainingType
        self.unit = unit
        self.session = session.rebased(on: RecordBook())
        self.lastTimes = lastTimes
        self.rest = rest
        self.zones = zones
    }

    /// Si un elemento de la cola es de este entrenamiento.
    public func owns(_ item: WatchOfflineItem) -> Bool { workoutID.owns(item) }

    public var workoutID: WatchWorkoutID { WatchWorkoutID(startedAt: session.startedAt, routineKey: routineKey) }
}

/// Una serie que detectó el reloj, ya con fechas.
public struct WatchSetReport: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    /// La serie que el reloj creía que tocaba (para no marcar otra si el iPhone ya avanzó).
    public var ref: SetRef?
    public var start: Date
    public var end: Date
    public var estimatedReps: Int?
    public var confidence: Double
    public var repConfidence: Double?
    public var mobility: WristMobility

    public init(id: UUID = UUID(), ref: SetRef?, start: Date, end: Date, estimatedReps: Int?, confidence: Double,
                repConfidence: Double?, mobility: WristMobility) {
        self.id = id
        self.ref = ref
        self.start = start
        self.end = end
        self.estimatedReps = estimatedReps
        self.confidence = confidence
        self.repConfidence = repConfidence
        self.mobility = mobility
    }

    /// De una serie del motor. `sampleClockOffset` es lo que se suma al tiempo de las muestras para tener fechas
    /// (en el reloj: `Date.now.timeIntervalSinceReferenceDate − ProcessInfo.systemUptime`).
    public init(_ set: DetectedSet, ref: SetRef?, sampleClockOffset: TimeInterval) {
        self.init(id: set.id, ref: ref, start: Date(timeIntervalSinceReferenceDate: set.start + sampleClockOffset),
                  end: Date(timeIntervalSinceReferenceDate: set.end + sampleClockOffset), estimatedReps: set.estimatedReps,
                  confidence: set.confidence, repConfidence: set.repConfidence, mobility: set.mobility)
    }

    /// Las reps para registrar (las del motor si está seguro; si no, las planeadas).
    public func repsToLog(planned: Int) -> Int { detected.repsToLog(planned: planned) }

    /// Qué tan bien contó.
    public var countQuality: RepCountQuality { detected.countQuality() }

    private var detected: DetectedSet {
        DetectedSet(start: 0, end: 0, estimatedReps: estimatedReps, confidence: confidence, repConfidence: repConfidence,
                    mobility: mobility)
    }
}

/// Los mensajes entre el reloj y el iPhone. Viajan por la sesión de entrenamiento reflejada
/// (`HKWorkoutSession.sendToRemoteWorkoutSession(data:)`), en JSON.
public enum WatchMessage: Codable, Hashable, Sendable {
    /// Para `transferUserInfo` del iPhone al reloj (el fin, que tiene que llegar aunque el reloj esté lejos).
    public static let userInfoKey = "cenit.mensaje"

    // iPhone → reloj
    /// Cómo va la sesión (después de cada cambio).
    case state(WatchSessionState)
    /// "Guardar" o "Descartar" en el iPhone: el reloj guarda su entrenamiento en Salud (uno solo, el del reloj) o lo tira.
    /// Al terminar la sesión (el Fin) el reloj ya dejó de medir: lo dice `state` con `isFinished`. `workout`: de qué
    /// entrenamiento es (uno tardío no cierra el siguiente, m4); `endedAt`: la hora del Fin, con la que el reloj cierra el
    /// suyo. Nil en los dos: un iPhone de antes.
    case sessionEnded(saved: Bool, workout: WatchWorkoutID? = nil, endedAt: Date? = nil)
    /// El iPhone no pudo abrir ninguna sesión para el «Empezar» del reloj: el reloj sigue solo con su rutina.
    case startDeclined
    /// Borrar o mover en Salud un entrenamiento que guardó el reloj (el iPhone no puede: es otra fuente). Viaja por
    /// `transferUserInfo`.
    case healthRequest(WatchHealthRequest)
    /// Se perdió la sesión reflejada: si el reloj sigue midiendo este entrenamiento, la arma otra vez; si no, no hace nada. Nunca
    /// abre uno: podrías estar en una caminata en Entreno. Un reloj de antes no lo entiende y lo ignora.
    case mirrorRequested(workout: WatchWorkoutID)

    // Reloj → iPhone
    /// El reloj detectó el fin de una serie: el iPhone la marca hecha (`watchAutomatic`) y empieza el descanso.
    case setDetected(WatchSetReport)
    /// La persona revisó en el reloj una serie que el reloj marcó.
    case review(setID: UUID, review: SetReview)
    /// El reloj empezó un entrenamiento por su cuenta (botón de acción, «Empezar»): el iPhone abre la rutina que enseñaba el
    /// reloj o, si el reloj ya entrenaba solo, toma la suya. Nil: un reloj de antes.
    case startRequested(WatchStartRequest? = nil)
    /// El reloj pide el estado (al abrir o al reconectar). `workout`: el entrenamiento que lleva; si en el iPhone ya
    /// terminó, el iPhone contesta con su fin.
    case stateRequested(WatchWorkoutID? = nil)
    /// Un botón del reloj: "Hecha" (respaldo manual), "+30 s" o "Saltar" el descanso.
    case action(WatchAction)
    /// Lo que hizo el reloj con lo que pidió el iPhone (por `transferUserInfo`).
    case healthResult(WatchHealthResult)
    /// El pulso del reloj cuando la sesión reflejada se cortó (por WatchConnectivity): sin él, el iPhone se quedaba sin
    /// pulso hasta reconectar (PulseWatchdog). Un iPhone de antes no lo entiende y lo ignora.
    case heartRate(bpm: Double, at: Date)
    /// Otra app tomó el entrenamiento del reloj (o watchOS lo cortó): Cénit ya no mide este desde `at`. El iPhone lo dice. Un
    /// iPhone de antes no lo entiende y lo ignora.
    case healthTaken(workout: WatchWorkoutID, at: Date)
    /// El reloj mide este entrenamiento desde `at`. Con esto el iPhone quita «Tu reloj dejó de medir» sin depender de que llegue
    /// la sesión reflejada ni un pulso.
    case healthBack(workout: WatchWorkoutID, at: Date)

    /// Un estado sale con su hora (`WatchStateOrder`); lo demás, igual.
    public func stamped(at date: Date) -> WatchMessage {
        guard case .state(var state) = self else { return self }
        state.sentAt = date
        return .state(state)
    }

    /// El reloj ofrece la sesión que ya lleva: el iPhone toma esa, nunca abre otra.
    public var offersWorkout: Bool {
        if case .startRequested(let request) = self { request?.workout != nil } else { false }
    }

    public func encoded() throws -> Data { try WatchJSON.encoder().encode(self) }
    public static func decode(_ data: Data) throws -> WatchMessage { try WatchJSON.decoder().decode(WatchMessage.self, from: data) }
}

/// Los botones de las pantallas del reloj que cambian la sesión del iPhone (Apple Watch v1).
public enum WatchAction: Codable, Hashable, Sendable {
    /// "Hecha": marca a mano la serie que toca (origen `manual`), como el botón del iPhone. `ref` es la que veía el reloj:
    /// si el iPhone ya avanzó, no se marca otra. `seconds`: en una serie por tiempo, lo que de verdad duró (al «Parar»
    /// antes); nil: lo planeado, o un reloj de antes. Opcional para que un iPhone de antes lo lea igual (lo ignora).
    /// `holdsFinish`: es la última y el reloj todavía pregunta las reps; él manda `finish` al cerrar la pregunta.
    case complete(ref: SetRef?, seconds: Int? = nil, holdsFinish: Bool? = nil)
    /// "+30" (o, con negativo, "−30") al descanso. El iPhone no baja de «ya» ni de 2:00 en una pesada.
    case extendRest(seconds: Int)
    /// "Saltar" el descanso.
    case skipRest
    /// Un cambio que el reloj ya mostró, identificado para confirmarlo sin duplicarlo.
    case restControl(WatchRestRequest)
    /// "Pausar" y "Seguir".
    case pause
    case resume
    /// "Terminar": el iPhone abre el Fin.
    case finish
    /// La rutina en la muñeca: seguir desde otro ejercicio.
    case startExercise(slot: String)
    /// La corona antes de la serie: el peso que toca, en kilos. `ref`: para qué serie se eligió; si el iPhone ya avanzó, no
    /// cambia la que sigue. Nil: un reloj de antes.
    case setWeight(Double, ref: SetRef? = nil)
    /// Después de "Hecha", la corona dijo otras reps. Corrige esa serie, venga de donde venga. CORREGIR-A: `weight` (kilos)
    /// corrige también el peso; nil: solo las reps, o un reloj de antes.
    case adjust(ref: SetRef, reps: Int, weight: Double? = nil)
    /// "Deshacer". Se deshace solo si es la última serie marcada. Nil: la última, sea cual sea. `skippedSlot`: lo que se
    /// deshace es saltar ese ejercicio, nunca una serie. Nil: un reloj de antes, o una serie.
    case undo(ref: SetRef?, skippedSlot: String? = nil)
    /// "Otra serie" en el ejercicio (igual a la última). `id`: cuál toque es; el mismo por dos caminos cuenta una vez. Nil:
    /// un reloj de antes.
    case addSet(slot: String, id: UUID? = nil)
    /// "Saltar ejercicio": lo que falta queda saltado y se pasa al siguiente.
    case skipExercise(slot: String)
    /// «Guardar en Salud» en el resumen del reloj, con el esfuerzo que eligió la corona (`EffortLevel.rawValue`; nil si no
    /// eligió). El iPhone guarda como con su «Guardar» y liga el esfuerzo al entrenamiento del reloj.
    case save(effort: String?)
    /// «No guardar» una sesión muy corta: el iPhone la descarta como con su «Descartar». `workout`: de cuál se habla.
    /// `sentAt`: cuándo se pidió; uno que llega tarde no toca la sesión que empezó después.
    case discard(workout: WatchWorkoutID? = nil, sentAt: Date? = nil)
    /// Libre: el ejercicio que se eligió en el reloj se agrega al final de hoy. `id`: como en `addSet`.
    case addExercise(key: String, id: UUID? = nil)
    case openExerciseVideo(key: String)
    /// CAMBIAR-A: lo que falta de un ejercicio pasa a otro, solo hoy.
    case replaceExercise(slot: String, key: String)

    /// Cuál toque es, en los que repetidos harían otra cosa.
    public var tapID: UUID? {
        switch self {
        case .addSet(_, let id), .addExercise(_, let id): id
        default: nil
        }
    }

    /// Marca o corrige una serie: si no llega, no se puede perder.
    public var recordsSet: Bool {
        switch self {
        case .complete, .adjust: true
        default: false
        }
    }

    /// «−30», «+30» o «Empezar» del descanso: si no llega, el reloj toma la copia y ahí cuenta el toque.
    public var adjustsRest: Bool {
        if case .restControl = self { true } else { false }
    }
}

/// El botón pertenece a este descanso, incluso si el iPhone ya avanzó cuando lo recibe.
public struct WatchRestRequest: Codable, Hashable, Sendable {
    public enum Change: Codable, Hashable, Sendable {
        case adjust(seconds: Int)
        case skip
    }

    public let id: UUID
    public let workout: WatchWorkoutID
    public let startedAt: Date
    public let nextSet: SetRef?
    public let pressedAt: Date
    public let change: Change
    /// Si el descanso acaba de aparecer en el reloj, el iPhone puede haberlo iniciado unos segundos después.
    public let provisionalStart: Bool

    public init(workout: WatchWorkoutID, startedAt: Date, nextSet: SetRef?, pressedAt: Date, change: Change,
                provisionalStart: Bool = false) {
        id = UUID()
        self.workout = workout
        self.startedAt = startedAt
        self.nextSet = nextSet
        self.pressedAt = pressedAt
        self.change = change
        self.provisionalStart = provisionalStart
    }

    public func matches(workout: WatchWorkoutID?, startedAt: Date?, nextSet: SetRef?) -> Bool {
        guard self.workout == workout, self.nextSet == nextSet, let startedAt else { return false }
        if self.startedAt == startedAt { return true }
        return provisionalStart && abs(startedAt.timeIntervalSince(self.startedAt)) <= 15
    }

    public func preview(on state: WatchSessionState) -> WatchSessionState {
        guard var display = state.display, let rest = display.rest, display.phase == .resting,
              matches(workout: state.workout, startedAt: rest.startedAt, nextSet: display.ref) else { return state }
        var result = state
        switch change {
        case .skip:
            display.phase = .working
            display.rest = nil
            display.restPlan = nil
            display.pulseRest = nil
            display.pulseFallback = nil
            display.canShortenRest = nil
            result.isResting = false
        case .adjust(let seconds):
            guard let plan = display.restPlan else { return state }
            let elapsed = max(0, (display.clockPausedAt ?? pressedAt).timeIntervalSince(rest.startedAt))
            let adjusted = plan.adjusted(by: seconds, elapsed: elapsed)
            display.restPlan = adjusted
            display.canShortenRest = adjusted.canShorten(elapsed: elapsed)
            switch (plan, adjusted) {
            case (_, .timer(let total, _)):
                display.rest?.endsAt = rest.startedAt.addingTimeInterval(TimeInterval(total))
            case (.heartRate(_, _, let oldMaximum, _, _), .heartRate(_, let minimum, let maximum, let fallback, _)):
                let usedMaximum = rest.endsAt == rest.startedAt.addingTimeInterval(TimeInterval(oldMaximum))
                display.rest?.endsAt = rest.startedAt.addingTimeInterval(TimeInterval(usedMaximum ? maximum : fallback))
                display.pulseRest?.minimumSeconds = minimum
            default:
                break
            }
        }
        result.display = display
        return result
    }
}
