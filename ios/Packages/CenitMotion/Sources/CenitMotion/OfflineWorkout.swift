import Foundation
import CenitCore

/// Algo que el reloj hizo sin iPhone y tiene que llegarle: una serie o el fin del entrenamiento.
///
/// Viaja por WatchConnectivity (`transferUserInfo`, en `WatchOfflineItem.userInfoKey`). El iPhone lo aplica sin duplicar:
/// el entrenamiento se reconoce por su inicio y su rutina, y la serie por su lugar (`SetRef`); una serie que llega otra vez
/// (reenvío o corrección) reemplaza a la que ya estaba.
public struct WatchOfflineItem: Codable, Hashable, Sendable, Identifiable {
    public static let userInfoKey = "cenit.offline"
    /// Se negocia fuera del JSON para que ambos extremos puedan actualizarse en distinto orden.
    /// Un acuse de procesamiento también puede corresponder a un descarte. Solo este campo confirma el cierre guardado.
    public static let savedFinishKey = "cenit.offline.finishPersisted"
    public static let receiptKey = "cenit.offline.saved"
    public static let requestReceiptKey = "cenit.offline.confirm"

    /// Hasta recibir un plan que identifique a un iPhone antiguo se conserva la copia local.
    public static func requiresReceipt(context: [String: Any]) -> Bool {
        context[WatchPlan.contextKey] == nil || context[requestReceiptKey] as? Bool == true
    }

    public enum Kind: Codable, Hashable, Sendable {
        /// Una serie hecha, con lo que tocaba (para la progresión).
        case set(SetLog, target: SetSpec?)
        /// El fin: la sesión completa (orden, saltos) para retomarla en el historial.
        case finished(WorkoutSession)
        /// "Deshacer": la serie ya mandada se quita.
        case removed(SetRef)
        /// «Descartar» en el reloj sin iPhone: el entrenamiento no se guarda; lo que ya llegó al iPhone se quita.
        case discarded
    }

    public var id: UUID
    /// El entrenamiento del reloj (`OfflineWorkout.id`).
    public var workoutID: UUID
    public var workoutStart: Date
    public var routineKey: String
    public var routineName: String
    public var trainingType: String
    public var unit: WeightUnit
    public var kind: Kind
    /// Cuándo lo hizo el reloj: si un reenvío viejo llega después de uno nuevo de la misma serie, el iPhone se queda con el
    /// nuevo. Nil: un reloj de antes (se aplica siempre).
    public var issuedAt: Date?
    /// Cómo tenía el iPhone esa serie cuando el reloj siguió solo (la copia). Con eso el iPhone sabe si los dos la cambiaron
    /// (y gana el cambio más reciente) o solo el reloj. Nil: no se sabe (un reloj de antes, o empezó sin iPhone).
    public var baseline: WatchBaseline?
    /// El esfuerzo que se eligió en el final del reloj (`EffortLevel.rawValue`), con el cierre. Nil: no se eligió, o un
    /// reloj de antes.
    public var effort: String?
    /// Los ejercicios como los tiene el reloj, si ahí se cambió el plan sin iPhone (otra serie, uno agregado, uno cambiado) y lo
    /// que saltó. Nil: el plan es el del iPhone, o un reloj de antes.
    public var plan: [SessionExercise]?
    public var skipped: [SetRef]?
    /// La serie que se deshizo (`removed`): su lugar pudo quedar en otro ejercicio si el iPhone lo cambió. Nil: un reloj de antes.
    public var removedLog: SetLog?
    /// Con el cierre: las series que ya estaban en el iPhone cuando el reloj tomó su copia. Si allá falta una, se borró allá, no
    /// viene en camino. Nil: un reloj de antes.
    public var onPhone: [SetRef]?

    public init(id: UUID = UUID(), workoutID: UUID, workoutStart: Date, routineKey: String, routineName: String, trainingType: String,
                unit: WeightUnit, kind: Kind, issuedAt: Date? = nil, baseline: WatchBaseline? = nil) {
        self.id = id
        self.workoutID = workoutID
        self.workoutStart = workoutStart
        self.routineKey = routineKey
        self.routineName = routineName
        self.trainingType = trainingType
        self.unit = unit
        self.kind = kind
        self.issuedAt = issuedAt
        self.baseline = baseline
    }

    /// La serie de la que habla (una serie o una quitada). Nil: el fin.
    public var ref: SetRef? {
        switch kind {
        case .set(let log, _): log.ref
        case .removed(let ref): ref
        case .finished, .discarded: nil
        }
    }

    /// La serie que se deshizo, si sigue en esa sesión. Una hecha después de deshacer, en el mismo lugar, es otra: no se quita.
    public func undoneLog(in session: WorkoutSession) -> SetLog? {
        guard let removedLog, let mine = session.receivedLog(removedLog) else { return nil }
        if let issuedAt, mine.completedAt > issuedAt { return nil }
        return mine
    }

    /// La serie, si es una serie.
    public var setLog: SetLog? {
        if case .set(let log, _) = kind { return log }
        return nil
    }

    /// Trae una serie que el iPhone no tenía, o la tenía distinta. Un cambio de plan viaja con la última serie aunque el
    /// iPhone ya la conozca (`planItem`): eso no es algo hecho que se pueda perder.
    public var bringsNewSet: Bool {
        guard let setLog else { return false }
        if case .logged(let known)? = baseline { return known != setLog.performance }
        return true
    }

    public func encoded() throws -> Data { try WatchJSON.encoder().encode(self) }
    public static func decode(_ data: Data) throws -> WatchOfflineItem { try WatchJSON.decoder().decode(WatchOfflineItem.self, from: data) }

    /// Para `transferUserInfo` (solo tipos de lista de propiedades).
    public var userInfo: [String: Any] { [Self.userInfoKey: (try? encoded()) ?? Data()] }

    public static func from(userInfo: [String: Any]) -> WatchOfflineItem? {
        guard let data = userInfo[userInfoKey] as? Data else { return nil }
        return try? decode(data)
    }
}

/// El entrenamiento que el reloj lleva solo, sin iPhone, con la rutina que bajó (`WatchPlannedRoutine`).
///
/// Usa la misma `WorkoutSession` de CenitCore que el iPhone: el orden (superseries, calentamiento), lo que sigue y el
/// descanso salen de las mismas reglas. Sin iPhone el descanso siempre es por tiempo: el de pulso usa su tiempo de
/// respaldo. Cada serie hecha (y el fin) sale como `WatchOfflineItem` para la cola.
public struct OfflineWorkout: Codable, Hashable, Sendable {
    public let id: UUID
    public let routineKey: String
    public let routineName: String
    public let trainingType: String
    public let unit: WeightUnit
    public private(set) var lastTimes: [String: WatchLoad]
    public var exerciseDetails: [String: WatchExerciseDetail]?
    public private(set) var session: WorkoutSession
    public private(set) var rest: WatchSetDisplay.Rest?
    /// El peso que eligió la corona para la serie que toca. Nil: lo planeado.
    public private(set) var draftWeight: Double?
    /// Las zonas de pulso (las manda el iPhone).
    public private(set) var zones: HeartRateZones?
    /// Las series como las tenía el iPhone al tomar su copia. Nil: el reloj empezó solo (no hay iPhone que haya cambiado
    /// nada).
    public private(set) var phoneLogs: [SetRef: SetPerformance]?
    /// El plan y lo saltado como los tenía el iPhone al tomar su copia: si el reloj los cambia, viajan con la serie.
    private var phonePlan: [PlanSlot]?
    private var phoneSkipped: Set<SetRef>?
    /// Cuándo se marcó cada serie que tenía el iPhone: la misma serie deshecha y vuelta a marcar aquí ya es otra.
    private var phoneMarks: [SetRef: Date]?
    /// El plan del descanso en curso (por tiempo: sin iPhone, el de pulso va con su respaldo), para «−30».
    public private(set) var restPlan: RestPlan?
    /// Libre sin iPhone: los ejercicios para elegir (los de tus rutinas, con su última serie).
    public private(set) var freeChoices: [WatchSetDisplay.FreeChoice]?
    /// Los ejercicios de Libre que llegaron sin carga previa (falta elegir el peso). Nil: ninguno.
    public private(set) var weightless: Set<String>?
    /// El descanso en curso iba por pulso y va por su tiempo de respaldo.
    public private(set) var restIsPulseFallback: Bool?

    public init(id: UUID = UUID(), routine: WatchPlannedRoutine, unit: WeightUnit, startedAt: Date) {
        self.id = id
        routineKey = routine.key
        routineName = routine.name
        trainingType = routine.trainingType
        self.unit = unit
        lastTimes = routine.lastTimes
        exerciseDetails = routine.exerciseDetails
        // La misma sesión, de cero y con la hora real (lo planeado es lo que bajó).
        let template = routine.session
        session = WorkoutSession(routineID: template.routineID, routineName: template.routineName, exercises: template.exercises,
                                 restPreferences: template.restPreferences, restDurations: template.restDurations,
                                 startedAt: startedAt)
        // Lo que el iPhone ya dejó saltado (el calentamiento sugerido apagado) sigue saltado.
        let skipsWarmups = template.exercises.contains { exercise in
            exercise.sets.indices.contains { template.status(of: SetRef(slot: exercise.id, index: $0)) == .skipped }
        }
        if skipsWarmups { session.setWarmupsSkipped(true) }
        weightless = routine.weightless
    }

    /// Libre sin iPhone: una sesión sin rutina ni ejercicios. Se elige cada ejercicio en el reloj (`addExercise`) y llega al
    /// iPhone como cualquier sesión del reloj (la clave vacía es la de la sesión libre del iPhone).
    public init(id: UUID = UUID(), freeNamed name: String, choices: [WatchSetDisplay.FreeChoice], unit: WeightUnit,
                startedAt: Date) {
        self.id = id
        routineKey = WatchSetDisplay.freeRoutineKey
        routineName = name
        trainingType = "full"
        self.unit = unit
        lastTimes = Dictionary(choices.compactMap { choice in choice.last.map { (choice.key, $0) } }, uniquingKeysWith: { a, _ in a })
        // El selector y la sesión comparten los datos sin codificar dos veces cada ficha al guardar el reloj.
        var details: [String: WatchExerciseDetail] = [:]
        freeChoices = choices.map { choice in
            var row = choice
            if var card = choice.exerciseDetail {
                card.note = nil
                details[choice.key] = card
                row.exerciseDetail = nil
            }
            return row
        }
        exerciseDetails = details.isEmpty ? nil : details
        session = WorkoutSession(routineID: WatchSetDisplay.freeRoutineKey, routineName: name, exercises: [],
                                 restPreferences: RestPreferences(always: .automatic), startedAt: startedAt)
    }

    /// Libre: agrega el ejercicio elegido al final de hoy, tres series con su última carga (como «Agregar ejercicio» del
    /// iPhone). Devuelve su lugar.
    @discardableResult
    public mutating func addExercise(key: String) -> String? {
        guard let choice = freeChoices?.first(where: { $0.key == key }) ?? freeChoices?.first(where: { $0.name == key }) else { return nil }
        let last = choice.last ?? WatchLoad(weight: 0, reps: 10)
        let spec = choice.target ?? SetSpec(weight: last.weight, reps: max(last.reps, 1))
        rest = nil
        restPlan = nil
        restIsPulseFallback = nil
        draftWeight = nil
        // Sin carga previa no se inventa «0 kg»: se pide elegir el peso (salvo los de peso corporal).
        if choice.last == nil, !spec.kind.isTimed, spec.weight == 0, !Self.bodyweight.contains(choice.key) {
            weightless = (weightless ?? []).union([choice.key])
        }
        return session.addExercise(SessionExercise(exerciseID: choice.key, name: choice.name, sets: Array(repeating: spec, count: 3)))
    }

    /// Los básicos que se hacen con el peso del cuerpo («0 kg» sí es el dato).
    public static let bodyweight: Set<String> = ["pull-up", "push-up", "dip", "plank"]

    /// La copia viva del iPhone. Mismo inicio y rutina que el entrenamiento del iPhone: lo que salga de aquí cae en ese
    /// entrenamiento, sin duplicarlo.
    public init(id: UUID = UUID(), snapshot: WatchSessionSnapshot) {
        self.id = id
        routineKey = snapshot.routineKey
        routineName = snapshot.session.routineName
        trainingType = snapshot.trainingType
        unit = snapshot.unit
        lastTimes = snapshot.lastTimes
        session = snapshot.session
        rest = snapshot.rest
        if let plan = snapshot.restPlan, let rest, let endsAt = rest.endsAt {
            restPlan = .timer(seconds: Int(endsAt.timeIntervalSince(rest.startedAt).rounded()), category: Self.category(of: plan))
        }
        zones = snapshot.zones
        draftWeight = snapshot.draftWeight
        weightless = snapshot.weightless
        phonePlan = Self.shape(session)
        phoneSkipped = Set(session.skipped)
        phoneLogs = Dictionary(snapshot.session.logs.map { ($0.ref, $0.performance) }, uniquingKeysWith: { _, last in last })
        phoneMarks = Dictionary(snapshot.session.logs.map { ($0.ref, $0.completedAt) }, uniquingKeysWith: { _, last in last })
    }

    /// Vuelve a aplicar lo que el reloj hizo y el iPhone todavía no tiene (la cola), encima de una copia nueva.
    public mutating func replay(_ item: WatchOfflineItem) {
        if let plan = item.plan { session.adoptPlan(plan, skipped: item.skipped ?? []) }
        switch item.kind {
        case .set(let sent, _):
            // Entera (tramos de un drop, lado, segundos) y en su lugar, igual que la guarda el iPhone: el cierre del reloj la
            // manda otra vez y no debe pisar la buena con una incompleta.
            guard session.inProgress == nil || session.receivedLog(sent) != nil else { return }
            let name = (item.plan ?? session.exercises).first { $0.exerciseID == sent.exerciseID }?.name ?? sent.exerciseID
            var log = session.makeRoom(for: sent, name: name)
            if let mine = session.log(log.ref) {
                // La corrección que el iPhone todavía no tiene; si él la cambió después, se queda la suya.
                guard mine.phoneEditedAt.map({ $0 <= (item.issuedAt ?? sent.completedAt) }) ?? true else { return }
                log.importedFromWatch = mine.importedFromWatch
                log.phoneEditedAt = mine.phoneEditedAt
                session.replaceLateLog(log)
                return
            }
            guard session.aim(at: log.ref), session.logCompleted(log) != nil else { return }
            session.carryWeight(from: log.ref)
            draftWeight = nil
        case .removed(let sent):
            let ref: SetRef? = if item.removedLog != nil { item.undoneLog(in: session)?.ref } else { sent }
            if let ref, session.logs.last?.ref == ref, session.inProgress == nil { session.undoLast() }
        case .finished, .discarded:
            break
        }
    }

    public var startedAt: Date { session.startedAt }
    /// Terminó, o ya no queda nada (Libre: sin serie que toque no termina, se elige otro ejercicio).
    public var isFinished: Bool {
        session.endedAt != nil || (session.current == nil && routineKey != WatchSetDisplay.freeRoutineKey)
    }
    /// Quién es este entrenamiento (inicio y rutina), el mismo que reconoce el iPhone.
    public var workoutID: WatchWorkoutID { WatchWorkoutID(startedAt: session.startedAt, routineKey: routineKey) }
    /// En pausa: «Pausar» en el reloj o la copia del iPhone llegó pausada.
    public var isPaused: Bool { session.pausedAt != nil && session.endedAt == nil }

    /// «Pausar» sin iPhone. El tiempo de la sesión se detiene, como en el iPhone. Devuelve si se pausó.
    @discardableResult
    public mutating func pause(at date: Date) -> Bool {
        guard !isPaused, session.endedAt == nil else { return false }
        session.pause(at: date)
        return true
    }

    /// "Seguir": la copia llegó en pausa y se cortó la conexión. Devuelve si estaba en pausa.
    @discardableResult
    public mutating func resume(at date: Date) -> Bool {
        guard isPaused else { return false }
        // El descanso también estuvo en pausa: sigue con lo que le faltaba, como en el iPhone.
        if let since = session.pausedAt, let current = rest {
            let paused = max(0, date.timeIntervalSince(max(since, current.startedAt)))
            rest = WatchSetDisplay.Rest(startedAt: current.startedAt.addingTimeInterval(paused),
                                        endsAt: current.endsAt?.addingTimeInterval(paused))
        }
        session.resume(at: date)
        return true
    }

    /// Lo que se muestra ahora.
    public var display: WatchSetDisplay { display(at: .now) }

    /// Lo que se muestra a esa hora («−30» se apaga cuando ya no quita nada).
    public func display(at date: Date) -> WatchSetDisplay {
        let spec = session.current.flatMap { session.spec($0) }
        let draft = draftWeight.flatMap { weight in spec.map { WatchLoad(weight: weight, reps: $0.reps ?? 0) } }
        var display = WatchSetDisplay.make(session: session, trainingType: trainingType, unit: unit, lastTimes: lastTimes,
                                           draft: draft, rest: rest)
        display.zones = zones
        if let key = display.exerciseID, var detail = exerciseDetails?[key] {
            // Los que ya haces hoy (también los que cambiaste o agregaste aquí) no se proponen.
            let today = Set(session.exercises.map(\.exerciseID))
            if let swaps = detail.swaps?.filter({ !today.contains($0.key) }), swaps != detail.swaps {
                detail.swaps = swaps
                detail.alternatives = swaps.map(\.name)
            }
            display.exerciseDetail = detail
        }
        if let rest {
            display.canShortenRest = canShortenRest(at: date, rest: rest)
            display.restPlan = restPlan
        }
        if rest != nil, restIsPulseFallback == true { display.pulseFallback = true }
        // Falta elegir el peso hasta que la corona lo elija o ya haya una serie de ese ejercicio hoy.
        if let key = display.exerciseID, weightless?.contains(key) == true, draftWeight == nil,
           !session.logs.contains(where: { $0.exerciseID == key }) {
            display.needsWeight = true
        }
        if display.phase == .choosing { display.freeChoices = freeChoices }
        if let spec, spec.kind == .unilateral {
            // El lado que sigue: el otro de la última serie por lado de hoy (como la placa del iPhone).
            let previous = session.logs.last { $0.kind == .unilateral && $0.ref.slot == session.current?.slot }
            display.side = switch previous?.side {
            case .left?: SetSide.right.rawValue
            case .right?: SetSide.left.rawValue
            default: spec.side.rawValue
            }
        }
        return display
    }

    /// «−30» todavía quita algo: el plan lo deja (falta tiempo y una pesada no baja de 2:00); sin plan, mientras falte más de
    /// nada.
    public func canShortenRest(at date: Date, rest: WatchSetDisplay.Rest) -> Bool {
        guard !isPaused else { return false }
        let elapsed = date.timeIntervalSince(rest.startedAt)
        if let restPlan { return restPlan.canShorten(elapsed: elapsed) }
        return (rest.remaining(at: date) ?? 0) > 0
    }

    private func item(_ kind: WatchOfflineItem.Kind) -> WatchOfflineItem {
        WatchOfflineItem(workoutID: id, workoutStart: session.startedAt, routineKey: routineKey, routineName: routineName,
                         trainingType: trainingType, unit: unit, kind: kind, issuedAt: .now)
    }

    /// Lo que se manda de una serie hecha (con cómo la tenía el iPhone, si el reloj siguió con su copia).
    public func item(for ref: SetRef) -> WatchOfflineItem? {
        guard let log = session.log(ref) else { return nil }
        var item = item(.set(log, target: session.spec(ref)))
        if let phoneLogs { item.baseline = phoneLogs[ref].map(WatchBaseline.logged) ?? .notLogged }
        let skippedHere = session.skipped.filter { phoneSkipped?.contains($0) != true }
        if let phonePlan, phonePlan != Self.shape(session) || !skippedHere.isEmpty {
            item.plan = session.exercises
            item.skipped = skippedHere
        }
        return item
    }

    /// Marca una serie que se mandó al iPhone y él no alcanzó a confirmar. Cae en su lugar aunque la copia vaya en otra (se
    /// saltó un ejercicio) o todavía no la tenga (se agregó en el reloj). Devuelve si quedó marcada.
    public mutating func recover(_ ref: SetRef, reps: Int?, weight: Double?, seconds: Int?, at date: Date) -> Bool {
        if session.spec(ref) == nil, session.exercise(ref.slot)?.sets.count == ref.index { session.addSet(to: ref.slot) }
        guard session.aim(at: ref) else { return false }
        return complete(reps: reps, weight: weight, source: .manual, at: date, seconds: seconds) != nil
    }

    /// Lo que hace distinto a un plan: los lugares, su ejercicio y sus series (los pesos cambian solos y no cuentan).
    private struct PlanSlot: Codable, Hashable {
        var slot: String
        var exerciseID: String
        var kinds: [SetKind]
    }

    private static func shape(_ session: WorkoutSession) -> [PlanSlot] {
        session.exercises.map { PlanSlot(slot: $0.id, exerciseID: $0.exerciseID, kinds: $0.sets.map(\.kind)) }
    }

    /// Lo último hecho, otra vez, para que el iPhone sepa el cambio de plan aunque después no hagas otra serie. Nil sin series, o si
    /// el entrenamiento empezó en el reloj (su cierre lleva todo).
    public func planItem() -> WatchOfflineItem? {
        guard phonePlan != nil, let ref = session.logs.last?.ref, let item = item(for: ref), item.plan != nil else { return nil }
        return item
    }

    /// El reloj cambió el plan y el iPhone todavía no lo tiene.
    public var changedPlan: Bool {
        guard let phonePlan else { return false }
        return phonePlan != Self.shape(session) || session.skipped.contains { phoneSkipped?.contains($0) != true }
    }

    /// Los mismos ejercicios con las mismas series y lo mismo saltado, aunque sus lugares se llamen distinto.
    public func samePlan(as other: OfflineWorkout) -> Bool {
        let mine = session.exercises.map { "\($0.exerciseID)·\($0.sets.count)" }
        return mine == other.session.exercises.map { "\($0.exerciseID)·\($0.sets.count)" }
            && session.skipped.count == other.session.skipped.count
    }

    /// La copia nueva del iPhone conserva lo que el reloj cambió del plan mientras no lo reciba.
    public mutating func keepPlan(of other: OfflineWorkout) {
        session.adoptPlan(other.session.exercises, skipped: other.session.skipped)
        weightless = other.weightless ?? weightless
        for (key, load) in other.lastTimes where lastTimes[key] == nil { lastTimes[key] = load }
    }

    /// «Deshacer» un ejercicio saltado. Devuelve si había algo que regresar.
    @discardableResult
    public mutating func unskipExercise(_ slot: String) -> Bool {
        guard session.unskipExercise(slot) else { return false }
        endRest()
        draftWeight = nil
        return true
    }

    /// Libre: los ejercicios para elegir, cuando la copia del iPhone no los traía.
    public mutating func offerChoices(_ choices: [WatchSetDisplay.FreeChoice]) {
        guard routineKey == WatchSetDisplay.freeRoutineKey, freeChoices?.isEmpty != false else { return }
        freeChoices = choices
    }

    /// CAMBIAR-A: lo que falta de un ejercicio pasa a otro, con el peso que propone el iPhone. Las mismas reglas que Reemplazar en
    /// el iPhone: un drop queda en serie normal y, sin peso conocido, hay que elegirlo (sin calentamientos).
    @discardableResult
    public mutating func replaceExercise(_ slot: String, with swap: WatchSwap) -> String? {
        guard session.inProgress == nil, let exercise = session.exercise(slot),
              !session.exercises.contains(where: { $0.exerciseID == swap.key }) else { return nil }
        let pending = exercise.sets.indices.filter { session.status(of: SetRef(slot: slot, index: $0)) == .pending
            || SetRef(slot: slot, index: $0) == session.current }.map { exercise.sets[$0] }
        guard !pending.isEmpty else { return nil }
        let base = pending.first { $0.kind.isWorking }?.weight ?? 0
        let unknown = swap.weight == nil && swap.isBodyweight != true
        var sets = pending.map { spec in
            var spec = spec
            if spec.kind == .drop { spec.kind = .normal; spec.dropWeights = [] }
            if let weight = swap.weight {
                spec.weight = spec.kind == .warmup && base > 0 ? (spec.weight * weight / base / 2.5).rounded() * 2.5 : weight
            } else { spec.weight = 0 }
            return spec
        }
        if unknown, sets.contains(where: { $0.kind != .warmup }) { sets.removeAll { $0.kind == .warmup } }
        guard let new = session.replaceExercise(slot, with: swap.key, name: swap.name, sets: sets, scope: .today, reason: .busy) else { return nil }
        if unknown, sets.contains(where: { !$0.kind.isTimed }) { weightless = (weightless ?? []).union([swap.key]) }
        lastTimes[swap.key] = swap.last
        endRest()
        draftWeight = nil
        return new
    }

    /// Marca la serie que toca y empieza su descanso. `reps` nil: las planeadas. Un drop se marca completo (todos sus
    /// tramos con lo planeado). Devuelve la serie marcada.
    @discardableResult
    public mutating func complete(reps: Int? = nil, weight: Double? = nil, source: RepSource, at date: Date,
                                  side: SetSide? = nil, wholeDrop: Bool = true, seconds: Int? = nil) -> SetLog? {
        rest = nil
        restPlan = nil
        restIsPulseFallback = nil
        // Marcar una serie en pausa la reanuda, como en el iPhone.
        resume(at: date)
        guard let ref = session.current, let spec = session.spec(ref) else { return nil }
        var entry = SetEntry.target(spec, source: source)
        if let reps { entry.reps = reps }
        if let weight = weight ?? draftWeight { entry.weight = weight }
        // Por tiempo, los segundos que de verdad duró (al «Parar» antes), no los planeados.
        if let seconds, spec.kind.isTimed { entry.seconds = max(0, seconds) }
        if spec.kind == .unilateral { entry.side = side ?? display(at: date).side.flatMap(SetSide.init(rawValue:)) }
        // En los tramos 2 y siguientes del drop también vale el peso que eligió la corona.
        if spec.kind == .drop, session.inProgress != nil {
            entry.weight = weight ?? draftWeight ?? session.currentWeight ?? entry.weight
        }
        draftWeight = nil
        var outcome = session.logCurrent(entry, at: date)
        // «Bajar a 18»: un tramo por toque, como en el iPhone; el siguiente, sin descanso.
        if !wholeDrop, outcome?.log == nil, case .dropNoRest? = outcome?.next { return nil }
        // Un drop: los tramos que faltan, con lo planeado.
        var guardCount = 0
        while outcome?.log == nil, case .dropNoRest(let dropWeight)? = outcome?.next, guardCount < 10 {
            outcome = session.logCurrent(SetEntry(weight: dropWeight, reps: entry.reps, source: source), at: date)
            guardCount += 1
        }
        guard let outcome, let log = outcome.log else { return nil }
        // El peso que elegiste sigue en las series que faltan, como en el iPhone.
        session.carryWeight(from: log.ref)
        switch outcome.next {
        case .rest(let plan, _):
            if let seconds = Self.seconds(of: plan) {
                rest = seconds > 0 ? WatchSetDisplay.Rest(startedAt: date, endsAt: date.addingTimeInterval(TimeInterval(seconds))) : nil
                restPlan = rest == nil ? nil : Self.timed(plan)
                if rest != nil, case .heartRate = plan { restIsPulseFallback = true }
            } else {
                rest = WatchSetDisplay.Rest(startedAt: date, endsAt: nil)
            }
        case .supersetNoRest, .dropNoRest, .finish:
            rest = nil
        }
        return log
    }

    /// Los segundos del descanso sin iPhone: el temporizador, o con pulso su tiempo de respaldo. Nil: manual.
    static func seconds(of plan: RestPlan) -> Int? {
        switch plan {
        case .timer(let seconds, _): seconds
        case .heartRate(_, _, _, let fallback, _): fallback
        case .open: nil
        case .none: 0
        }
    }

    /// Sin iPhone el descanso va por tiempo: el de pulso con su respaldo (y su misma categoría, para el piso de 2:00).
    static func timed(_ plan: RestPlan) -> RestPlan {
        if case .heartRate(_, _, _, let fallback, let category) = plan { return .timer(seconds: fallback, category: category) }
        return plan
    }

    /// "Confirmar o corregir" una serie ya marcada.
    public mutating func review(_ ref: SetRef, _ review: SetReview) {
        if review == .notASet { discard(ref); return }
        guard let log = session.log(ref) else { return }
        let performance = SetPerformance(weight: review.weight ?? log.performance.weight, reps: review.reps ?? log.performance.reps)
        let changed = performance != log.performance
        // Un drop: las reps que acabas de decir son las del último tramo.
        if log.kind == .drop, review.weight == nil, let segments = log.correctingLastDrop(reps: review.reps) {
            session.editLog(ref, source: log.source.reviewed(changed: segments != log.dropSegments), dropSegments: segments)
            return
        }
        session.editLog(ref, performance: changed ? performance : nil, source: log.source.reviewed(changed: changed))
        if performance.weight != log.performance.weight { session.carryWeight(from: ref) }
    }

    /// "No fue una serie": deshace la serie si es la última marcada y quita su descanso. Devuelve si se deshizo.
    @discardableResult
    public mutating func discard(_ ref: SetRef) -> Bool {
        guard session.logs.last?.ref == ref, session.inProgress == nil else { return false }
        session.undoLast()
        rest = nil
        return true
    }

    /// La última serie marcada (para "Deshacer"). Nil si no hay o si un drop va a medias.
    public var lastLogged: SetRef? { session.inProgress == nil ? session.logs.last?.ref : nil }

    /// "Deshacer": quita la última serie y la vuelve la que toca. Devuelve lo que se manda (`removed`).
    @discardableResult
    public mutating func undoLast() -> WatchOfflineItem? {
        guard let ref = lastLogged, let log = session.log(ref), discard(ref) else { return nil }
        draftWeight = nil
        var item = item(.removed(ref))
        item.removedLog = log
        return item
    }

    /// "Otra serie": una más en el ejercicio de ahora, igual a la última.
    @discardableResult
    public mutating func addSet(to slot: String) -> SetRef? { session.addSet(to: slot) }

    /// "Saltar ejercicio": lo que falta del ejercicio queda saltado.
    public mutating func skipExercise(_ slot: String) {
        session.skipExercise(slot)
        rest = nil
        draftWeight = nil
    }

    /// La rutina en la muñeca: seguir desde otro ejercicio.
    @discardableResult
    public mutating func startExercise(_ slot: String) -> Bool {
        guard session.start(fromExercise: slot) else { return false }
        rest = nil
        draftWeight = nil
        return true
    }

    /// La corona antes de la serie. Con ayuda de la máquina el peso es negativo, y así se queda.
    public mutating func setWeight(_ kilograms: Double) { draftWeight = kilograms }

    /// "+30" y "−30". Con negativo quita sin bajar de «ya» ni de 2:00 en una pesada, como el iPhone.
    public mutating func extendRest(by seconds: Int, at date: Date = .now) {
        // En pausa el descanso no corre: no se cambia, como en el iPhone.
        guard !isPaused, let current = rest, let endsAt = current.endsAt else { return }
        let elapsed = date.timeIntervalSince(current.startedAt)
        if seconds < 0 {
            guard canShortenRest(at: date, rest: current) else { return }
            if let plan = restPlan {
                let adjusted = plan.adjusted(by: seconds, elapsed: elapsed)
                restPlan = adjusted
                if case .timer(let total, _) = adjusted {
                    rest = WatchSetDisplay.Rest(startedAt: current.startedAt, endsAt: current.startedAt.addingTimeInterval(TimeInterval(total)))
                }
            } else {
                rest = WatchSetDisplay.Rest(startedAt: current.startedAt, endsAt: max(date, endsAt.addingTimeInterval(TimeInterval(seconds))))
            }
            return
        }
        restPlan = restPlan?.adjusted(by: seconds, elapsed: elapsed)
        rest = WatchSetDisplay.Rest(startedAt: current.startedAt, endsAt: endsAt.addingTimeInterval(TimeInterval(seconds)))
    }

    /// Un toque del descanso que el iPhone no confirmó antes de cortarse la conexión: se aplica aquí, a la hora en que se tocó.
    public mutating func apply(_ request: WatchRestRequest) {
        guard request.matches(workout: workoutID, startedAt: rest?.startedAt, nextSet: session.current) else { return }
        switch request.change {
        case .adjust(let seconds): extendRest(by: seconds, at: request.pressedAt)
        case .skip: endRest()
        }
    }

    private static func category(of plan: RestPlan) -> RestCategory {
        switch plan {
        case .timer(_, let category), .heartRate(_, _, _, _, let category): category
        case .none, .open: .work
        }
    }

    /// "Empezar" la serie (o el descanso terminó).
    public mutating func endRest() {
        rest = nil
        restPlan = nil
        restIsPulseFallback = nil
    }

    /// Si el descanso ya terminó a esta hora, se cierra. Devuelve si se cerró.
    @discardableResult
    public mutating func endRestIfDone(at date: Date) -> Bool {
        guard !isPaused, let endsAt = rest?.endsAt, date >= endsAt else { return false }
        endRest()
        return true
    }

    /// «Descartar» sin iPhone. Devuelve lo que se manda: el iPhone quita lo que ya le había llegado.
    public func discardItem() -> WatchOfflineItem { item(.discarded) }

    /// Termina. Devuelve lo que se manda del fin.
    public mutating func finish(at date: Date) -> WatchOfflineItem {
        rest = nil
        session.finish(at: date)
        var item = item(.finished(session))
        if let phoneMarks { item.onPhone = session.logs.filter { phoneMarks[$0.ref] == $0.completedAt }.map(\.ref) }
        return item
    }

    /// El descanso que corre, como lo guarda el iPhone: al tomar esta sesión sigue contando donde iba.
    public var openRest: OpenRest? {
        guard let rest else { return nil }
        let seconds = rest.endsAt.map { Int($0.timeIntervalSince(rest.startedAt).rounded()) }
        let plan: RestPlan = restPlan ?? seconds.map { RestPlan.timer(seconds: $0, category: .work) } ?? .open
        return session.restAfterLast(plan: plan, startedAt: rest.startedAt)
    }
}

/// Cómo tenía el iPhone una serie cuando el reloj siguió solo.
public enum WatchBaseline: Codable, Hashable, Sendable {
    /// No estaba hecha en el iPhone.
    case notLogged
    /// Estaba hecha con esto.
    case logged(SetPerformance)
}

/// Si el reloj y el iPhone cambiaron la misma serie sin conexión, gana el cambio más reciente (por la hora del cambio, no
/// por quién) y el iPhone lo dice en una línea: «Usamos tu cambio del iPhone · 80 en el reloj».
public enum WatchMerge {
    public enum Side: String, Codable, Hashable, Sendable { case phone, watch }

    /// El aviso: qué lado se quedó y lo que traía el otro.
    public struct Notice: Codable, Hashable, Sendable {
        public var kept: Side
        public var ref: SetRef
        /// Lo del lado que no se quedó.
        public var other: SetPerformance
        /// Qué cambió entre los dos: el peso, las reps o los dos.
        public var weightDiffers: Bool
        public var repsDiffer: Bool
        /// Cuándo se decidió (la línea se ve un rato y se va sola).
        public var at: Date

        public init(kept: Side, ref: SetRef, other: SetPerformance, weightDiffers: Bool, repsDiffer: Bool, at: Date) {
            self.kept = kept
            self.ref = ref
            self.other = other
            self.weightDiffers = weightDiffers
            self.repsDiffer = repsDiffer
            self.at = at
        }

        /// Cuánto se ve la línea en la sesión.
        public static let visibleFor: TimeInterval = 120
        public func isVisible(at date: Date) -> Bool { date >= at && date.timeIntervalSince(at) < Self.visibleFor }
    }

    public struct Decision: Hashable, Sendable {
        /// Se aplica lo del reloj (si no, se queda lo del iPhone).
        public var appliesWatch: Bool
        /// Solo si los dos la cambiaron con valores distintos.
        public var notice: Notice?
    }

    /// `phone`: la serie en el iPhone (nil si no está hecha); `phoneChangedAt`: cuándo la cambió el iPhone por última vez
    /// (nil: cuando se marcó). `watch`: la que llega del reloj; `watchChangedAt`: cuándo la hizo el reloj (nil: cuando se
    /// marcó). `baseline`: cómo la tenía el iPhone cuando el reloj siguió solo (nil: no se sabe).
    public static func decide(phone: SetLog?, phoneChangedAt: Date?, watch: SetLog, watchChangedAt: Date?,
                              baseline: WatchBaseline?, now: Date) -> Decision {
        guard let phone else { return Decision(appliesWatch: true, notice: nil) }
        if phone.performance == watch.performance { return Decision(appliesWatch: true, notice: nil) }
        switch baseline {
        case .logged(let before)?:
            // Solo uno la cambió: ese gana, sin aviso.
            if phone.performance == before { return Decision(appliesWatch: true, notice: nil) }
            if watch.performance == before { return Decision(appliesWatch: false, notice: nil) }
        case .notLogged?, nil:
            break
        }
        // Los dos la cambiaron: gana el cambio más reciente.
        let phoneTime = max(phone.completedAt, phoneChangedAt ?? phone.completedAt)
        let watchTime = watchChangedAt ?? watch.completedAt
        let keepsPhone = phoneTime > watchTime
        let other = keepsPhone ? watch.performance : phone.performance
        let notice = Notice(kept: keepsPhone ? .phone : .watch, ref: watch.ref, other: other,
                            weightDiffers: abs(phone.performance.weight - watch.performance.weight) > 1e-9,
                            repsDiffer: phone.performance.reps != watch.performance.reps, at: now)
        return Decision(appliesWatch: !keepsPhone, notice: notice)
    }
}
