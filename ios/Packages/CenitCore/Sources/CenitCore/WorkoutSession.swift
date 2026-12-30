import Foundation

/// La sesión en curso como valor puro: plan, orden de pasos, lo registrado y las reglas de descanso y récords.
/// No sabe de UI ni de persistencia; la app la guarda y la muestra.
public struct WorkoutSession: Codable, Hashable, Sendable {
    public var routineID: String?
    public var routineName: String
    public private(set) var exercises: [SessionExercise]
    /// Series hechas, en el orden en que se hicieron.
    public private(set) var logs: [SetLog]
    public private(set) var skipped: [SetRef]
    /// Drop a medias: la serie sigue siendo la actual hasta terminar sus tramos.
    public private(set) var inProgress: SetLog?
    /// Desde dónde se busca la serie actual.
    public private(set) var anchor: SetRef?
    public var restPreferences: RestPreferences
    public var restDurations: RestDurations
    /// Historial previo a hoy para los récords.
    public private(set) var history: RecordBook
    public private(set) var replacements: [ExerciseReplacement]
    /// Qué tan cansado quedaste de cada ejercicio, como RPE, por su lugar. Nil en sesiones de antes.
    public var exerciseEffort: [String: Double]?
    /// La nota «solo de hoy» de cada ejercicio, por su lugar. También viaja en sus series, pero un ejercicio sin ninguna
    /// serie hecha no tiene dónde guardarla: aquí se queda para el historial. Nil en sesiones de antes.
    public var exerciseNotes: [String: String]?
    public private(set) var startedAt: Date
    public private(set) var endedAt: Date?
    public private(set) var endedEarly: Bool
    public private(set) var pausedAt: Date?
    public private(set) var pausedSeconds: TimeInterval
    /// El cronómetro de la serie por tiempo que toca. Nil en sesiones de antes o sin cronómetro.
    public private(set) var stopwatch: SetStopwatch?
    /// El descanso que corre (la app lo pone y lo quita): viaja en la foto para que sobreviva a que iOS cierre la app.
    public var openRest: OpenRest?
    /// Preferencia de esta sesión. Nil conserva el comportamiento de los entrenamientos anteriores.
    public var recordsOnlyInCenit: Bool?
    /// La identidad de un alta manual viaja con la sesión, incluso al restaurarla en otro almacén.
    public var manualHealthID: UUID?
    /// Las pausas de esta sesión, para descontarlas en Salud aunque la app se haya cerrado en medio. Nil en las de antes.
    public private(set) var pauseIntervals: [DateInterval]?
    /// Los pesos que las series hechas pasaron a las pendientes (para regresarlos al deshacer o borrar). Nil sin ninguno.
    public private(set) var carriedWeights: [CarriedWeight]?
    /// Los ejercicios que dejaste a medias para hacer otro, en el orden en que los dejaste. Al acabar el que tomaste, el
    /// primero que aún tenga series pendientes va antes que el resto. Nil en sesiones de antes.
    public private(set) var postponed: [String]?

    public init(routineID: String? = nil, routineName: String, exercises: [SessionExercise], history: RecordBook = RecordBook(),
                restPreferences: RestPreferences = RestPreferences(), restDurations: RestDurations = .standard, startedAt: Date) {
        self.routineID = routineID
        self.routineName = routineName
        self.exercises = []
        self.logs = []
        self.skipped = []
        self.restPreferences = restPreferences
        self.restDurations = restDurations
        self.history = history
        self.replacements = []
        self.startedAt = startedAt
        self.endedEarly = false
        self.pausedSeconds = 0
        for var exercise in exercises {
            exercise.id = uniqueSlot(exercise.id)
            self.exercises.append(exercise)
        }
    }

    /// Copia para presentar una sesión con los nombres del catálogo en otro idioma.
    public func withNames(routine: String?, exercises names: [String: String]) -> Self {
        var copy = self
        if let routine { copy.routineName = routine }
        for index in copy.exercises.indices {
            if let name = names[copy.exercises[index].exerciseID] { copy.exercises[index].name = name }
        }
        return copy
    }

    // MARK: Orden

    /// Bloques en orden: un ejercicio suelto o los de una superserie.
    public var blocks: [[String]] {
        var result: [[String]] = []
        var i = 0
        while i < exercises.count {
            var group = [i]
            if let id = exercises[i].supersetGroup {
                var j = i + 1
                while j < exercises.count, exercises[j].supersetGroup == id { group.append(j); j += 1 }
            }
            result.append(group.map { exercises[$0].id })
            i = group.last! + 1
        }
        return result
    }

    /// Todas las series en el orden en que se hacen. En una superserie va primero el calentamiento
    /// de cada ejercicio y luego las rondas alternadas (A1, B1, A2, B2…).
    public var steps: [SetRef] {
        var result: [SetRef] = []
        for block in blocks {
            let members = block.compactMap { exercise($0) }
            if members.count == 1 {
                result += members[0].sets.indices.map { SetRef(slot: members[0].id, index: $0) }
                continue
            }
            for member in members {
                result += member.sets.indices.filter { member.sets[$0].kind == .warmup }.map { SetRef(slot: member.id, index: $0) }
            }
            // Un carril por ejercicio. El que reemplaza a otro a media superserie (queda justo después, con lo que faltaba)
            // sigue en el carril del original: así lo que falta continúa la ronda donde iba en lugar de empezar en la
            // ronda 1 y hacer dos seguidas sin alternar (QA de tipos de serie).
            var lanes: [(exerciseID: String, refs: [SetRef])] = []
            for member in members {
                let refs = member.sets.indices.filter { member.sets[$0].kind != .warmup }.map { SetRef(slot: member.id, index: $0) }
                if let replaced = member.replacedExerciseID, let last = lanes.last, last.exerciseID == replaced {
                    lanes[lanes.count - 1] = (member.exerciseID, last.refs + refs)
                } else {
                    lanes.append((member.exerciseID, refs))
                }
            }
            for round in 0..<(lanes.map(\.refs.count).max() ?? 0) {
                for lane in lanes where round < lane.refs.count { result.append(lane.refs[round]) }
            }
        }
        return result
    }

    public func exercise(_ slot: String) -> SessionExercise? { exercises.first { $0.id == slot } }
    public func spec(_ ref: SetRef) -> SetSpec? {
        guard let ex = exercise(ref.slot), ex.sets.indices.contains(ref.index) else { return nil }
        return ex.sets[ref.index]
    }
    public func log(_ ref: SetRef) -> SetLog? { logs.first { $0.ref == ref } }

    public func status(of ref: SetRef) -> SetStatus {
        if logs.contains(where: { $0.ref == ref }) { return .done }
        if skipped.contains(ref) { return .skipped }
        return ref == current ? .current : .pending
    }

    /// La serie que toca. Nil si ya no queda nada o la sesión terminó.
    public var current: SetRef? {
        guard endedAt == nil else { return nil }
        if let inProgress { return inProgress.ref }
        let order = steps
        // Mientras el ejercicio del ancla tenga series se sigue en orden desde ahí (las superseries se alternan). Al
        // acabarlo vuelve primero lo que dejaste pendiente y, si no hay, el primero pendiente de la rutina (A → C → B), no
        // el que venía después del elegido. Cuenta el bloque entero. En una superserie adelantada, al acabar A todavía falta
        // la última de B.
        guard let anchor else { return waitingRef ?? order.first { isPending($0) } }
        let block = Set(blocks.first { $0.contains(anchor.slot) } ?? [anchor.slot])
        let start = order.firstIndex(of: anchor) ?? 0
        let inBlock = (order[start...] + order[..<start]).first { block.contains($0.slot) && isPending($0) }
        return inBlock ?? waitingRef ?? order.first { isPending($0) }
    }

    /// Los ejercicios que dejaste para hacer otro y que aún tienen series pendientes, el primero el que te espera.
    public var waiting: [String] {
        (postponed ?? []).filter { slot in exercise(slot).map { ex in ex.sets.indices.contains { isPending(SetRef(slot: slot, index: $0)) } } ?? false }
    }

    private var waitingRef: SetRef? {
        guard let slot = waiting.first, let ex = exercise(slot) else { return nil }
        return steps.first { $0.slot == slot && isPending($0) } ?? ex.sets.indices.map { SetRef(slot: slot, index: $0) }.first { isPending($0) }
    }

    private func block(of slot: String) -> Int? { blocks.firstIndex { $0.contains(slot) } }

    /// Tramo que toca en la serie actual: 0 es el principal; 1 en adelante, los del drop.
    public var currentSegment: Int { inProgress.map { 1 + $0.dropSegments.count } ?? 0 }

    /// Peso que toca ahora, con el tramo del drop si está a medias.
    public var currentWeight: Double? {
        guard let ref = current, let spec = spec(ref) else { return nil }
        let segment = currentSegment
        return segment == 0 ? spec.weight : spec.dropWeights[min(segment - 1, spec.dropWeights.count - 1)]
    }

    /// "Serie 2 de 4" o "Calentamiento 1 de 2" de una serie de hoy.
    public func number(of ref: SetRef) -> SetNumbering? { exercise(ref.slot)?.number(of: ref.index) }

    public var position: SessionPosition? {
        guard let ref = current, let ex = exercise(ref.slot) else { return nil }
        let blocks = blocks
        let b = blocks.firstIndex { $0.contains(ref.slot) } ?? 0
        let working = ex.sets.indices.filter { ex.sets[$0].kind.isWorking }
        return SessionPosition(block: b + 1, blockCount: blocks.count, isSuperset: blocks[b].count > 1,
                               set: ref.index + 1, setCount: ex.sets.count,
                               workingSet: working.firstIndex(of: ref.index).map { $0 + 1 }, workingSetCount: working.count)
    }

    public var progress: SessionProgress {
        SessionProgress(done: logs.count, total: steps.count - skipped.count)
    }

    /// Lo que viene después de la serie actual, con lo planeado (o con lo ya hecho si es un drop a medias).
    public var nextStep: NextStep { nextStep(for: nil) }

    /// Con una entrada, anticipa el descanso de logCurrent incluso si cambiaron las reps.
    public func nextStep(for entry: SetEntry?) -> NextStep {
        guard let ref = current, let spec = spec(ref) else { return .finish }
        if spec.kind == .drop {
            let logged = inProgress.map { 1 + $0.dropSegments.count } ?? 0
            if logged + 1 < spec.segmentCount { return .dropNoRest(weight: spec.dropWeights[logged]) }
        }
        let reps = spec.kind.isTimed ? nil : (inProgress?.performance.reps ?? entry?.performance.reps ?? spec.reps)
        let rpe = inProgress != nil ? inProgress?.rpe : (entry == nil ? spec.targetRPE : entry?.rpe)
        return transition(from: ref, reps: reps, rpe: rpe)
    }

    /// Lo que viene después de terminar la serie actual completa (en un drop, después de su último tramo).
    /// Sirve cuando la pantalla registra todos los tramos de un drop con un solo toque.
    public var nextStepAfterSet: NextStep {
        guard let ref = current, let spec = spec(ref) else { return .finish }
        let reps = spec.kind.isTimed ? nil : (inProgress?.performance.reps ?? spec.reps)
        return transition(from: ref, reps: reps, rpe: inProgress?.rpe ?? spec.targetRPE)
    }

    /// Récords de hoy, revisados en vivo contra el historial más las series anteriores de hoy. La primera vez de un
    /// ejercicio no hay récord: no se compite contra la serie 1 de hoy.
    public var records: [SessionRecord] {
        var book = history
        var result: [SessionRecord] = []
        for log in logs where log.kind.countsForRecords && !(history.sets[log.exerciseID]?.isEmpty ?? true) {
            for performance in [log.performance] + log.dropSegments {
                result += book.register(performance, exerciseID: log.exerciseID).map { SessionRecord(ref: log.ref, record: $0) }
            }
        }
        return result
    }

    /// Los récords que rompería esta serie si se marcara así, contra el historial más lo hecho hoy (el récord se anuncia
    /// antes de hacerlo). La primera vez de un ejercicio no hay récord.
    public func records(ifLogged performance: SetPerformance, exerciseID: String) -> [RecordBreak] {
        guard !(history.sets[exerciseID]?.isEmpty ?? true) else { return [] }
        var book = history
        for log in logs where log.kind.countsForRecords && log.exerciseID == exerciseID {
            for done in [log.performance] + log.dropSegments { _ = book.register(done, exerciseID: exerciseID) }
        }
        return book.records(for: performance, exerciseID: exerciseID)
    }

    /// Tiempo activo (sin pausas) hasta `now` o hasta el fin.
    public func activeDuration(at now: Date) -> TimeInterval {
        let end = endedAt ?? pausedAt ?? now
        return max(0, end.timeIntervalSince(startedAt) - pausedSeconds)
    }

    // MARK: Cronómetro

    /// El cronómetro corriendo de la serie que toca; uno de otra serie (ya hecha o saltada) no cuenta.
    public var runningStopwatch: SetStopwatch? {
        guard let stopwatch, stopwatch.ref == current else { return nil }
        return stopwatch
    }

    /// Los segundos que lleva el cronómetro en `date` (en pausa se queda donde se pausó). Nil sin cronómetro.
    public func stopwatchSeconds(at date: Date) -> Int? {
        guard let running = runningStopwatch else { return nil }
        let end = min(date, pausedAt ?? date)
        return max(0, Int(end.timeIntervalSince(running.startedAt).rounded(.down)))
    }

    /// Empieza el cronómetro de la serie que toca, si es por tiempo. Devuelve si empezó.
    @discardableResult
    public mutating func startStopwatch(at date: Date) -> Bool {
        guard let ref = current, spec(ref)?.kind.isTimed == true, pausedAt == nil else { return false }
        stopwatch = SetStopwatch(ref: ref, startedAt: date)
        return true
    }

    /// Para el cronómetro y devuelve los segundos que contó (nil si no corría).
    @discardableResult
    public mutating func stopStopwatch(at date: Date) -> Int? {
        let seconds = stopwatchSeconds(at: date)
        stopwatch = nil
        return seconds
    }

    // MARK: Acciones

    /// Marca "Hecha" la serie actual. En un drop, cada llamada registra un tramo y la serie sigue abierta hasta el último.
    @discardableResult
    public mutating func logCurrent(_ entry: SetEntry, at date: Date) -> LogOutcome? {
        guard let ref = current, let ex = exercise(ref.slot), let spec = spec(ref) else { return nil }
        var log: SetLog
        if var open = inProgress {
            open.dropSegments.append(entry.performance)
            open.completedAt = date
            log = open
        } else {
            log = SetLog(ref: ref, exerciseID: ex.exerciseID, kind: spec.kind, side: entry.side ?? spec.side,
                         performance: entry.performance, seconds: entry.seconds, rpe: entry.rpe, source: entry.source,
                         completedAt: date)
        }
        if spec.kind == .drop, log.dropSegments.count < spec.dropWeights.count {
            inProgress = log
            return LogOutcome(log: nil, records: [], next: .dropNoRest(weight: spec.dropWeights[log.dropSegments.count]))
        }
        return commitLog(log)
    }

    /// Una serie ya completa se incorpora de una vez. Un reenvío nunca sirve de segundo tramo de un drop.
    public mutating func logCompleted(_ log: SetLog) -> LogOutcome? {
        guard current == log.ref, exercise(log.ref.slot)?.exerciseID == log.exerciseID,
              spec(log.ref)?.kind == log.kind, self.log(log.ref) == nil else { return nil }
        var received = log
        received.importedFromWatch = true
        received.phoneEditedAt = nil
        return commitLog(received)
    }

    /// Una serie hecha en el reloj sin conexión que llegó cuando la sesión ya se había guardado: entra a la foto para que se vea
    /// y se pueda corregir en el Historial. Lo que ya estaba no cambia.
    @discardableResult
    public mutating func addLateLog(_ log: SetLog) -> Bool {
        guard !logs.contains(where: { $0.ref == log.ref }), spec(log.ref) != nil,
              exercise(log.ref.slot)?.exerciseID == log.exerciseID else { return false }
        skipped.removeAll { $0 == log.ref }
        logs.append(log)
        logs.sort { $0.completedAt < $1.completedAt }
        return true
    }

    /// La misma serie, corregida en el reloj y recibida cuando la sesión ya se había guardado.
    public mutating func replaceLateLog(_ log: SetLog) {
        guard let i = logs.firstIndex(where: { $0.ref == log.ref }) else { return }
        logs[i] = log
    }

    /// El plan que el reloj cambió sin iPhone («Otra serie», «Saltar», otro ejercicio o uno cambiado), aplicado a esta sesión sin
    /// quitar nada de lo hecho ni de lo que se cambió aquí: un lugar que falta se agrega donde iba, el que el reloj cambió se
    /// cambia, las series de más se agregan y lo que saltó queda saltado. Devuelve si cambió algo.
    @discardableResult
    public mutating func adoptPlan(_ plan: [SessionExercise], skipped theirs: [SetRef] = []) -> Bool {
        guard endedAt == nil || !plan.isEmpty else { return false }
        let before = (exercises, skipped)
        var previous: String?
        for item in plan {
            defer { if exercises.contains(where: { $0.id == item.id }) { previous = item.id } }
            guard let i = exercises.firstIndex(where: { $0.id == item.id }) else {
                let at = previous.flatMap { id in exercises.firstIndex { $0.id == id } }.map { $0 + 1 } ?? exercises.count
                exercises.insert(item, at: at)
                // Lo que faltaba del que se cambió a medias pasó al nuevo.
                if let from = item.replacedExerciseID, let old = plan.first(where: { $0.exerciseID == from }),
                   let mine = exercises.firstIndex(where: { $0.id == old.id && $0.exerciseID == from }) {
                    let last = exercises[mine].sets.indices.last { !isPending(SetRef(slot: old.id, index: $0)) } ?? -1
                    let keep = max(old.sets.count, last + 1)
                    if keep < exercises[mine].sets.count { exercises[mine].sets = Array(exercises[mine].sets.prefix(keep)) }
                }
                continue
            }
            if exercises[i].exerciseID == item.exerciseID {
                if item.sets.count > exercises[i].sets.count {
                    exercises[i].sets.append(contentsOf: item.sets.suffix(item.sets.count - exercises[i].sets.count))
                }
            } else if item.replacedExerciseID == exercises[i].exerciseID, !logs.contains(where: { $0.ref.slot == item.id }),
                      inProgress?.ref.slot != item.id {
                exercises[i] = item
                skipped.removeAll { $0.slot == item.id }
            }
        }
        for ref in theirs where isPending(ref) && inProgress?.ref != ref
            && plan.first(where: { $0.id == ref.slot })?.exerciseID == exercise(ref.slot)?.exerciseID { skipped.append(ref) }
        return before.0 != exercises || before.1 != skipped
    }

    /// Dónde cae una serie que el reloj hizo sin conexión: su lugar, si es el mismo ejercicio. Si aquí ese lugar ya es de otro
    /// ejercicio, se agrega uno para ella (la serie se hizo: no se pierde). Si aquí el tipo de la serie cambió, vale el que se
    /// hizo. Devuelve la serie con su lugar.
    public mutating func makeRoom(for log: SetLog, name: String) -> SetLog {
        var log = log
        if let known = receivedLog(log) { log.ref = known.ref; return log }
        if exercise(log.ref.slot)?.exerciseID != log.exerciseID {
            let at = exercises.firstIndex { $0.id == log.ref.slot }.map { $0 + 1 }
            // Las demás series de ese ejercicio que también llegaron van al mismo lugar.
            let home = exercises.first { $0.exerciseID == log.exerciseID && $0.id != log.ref.slot && $0.lateFromWatch == true }?.id
                ?? addExercise(SessionExercise(exerciseID: log.exerciseID, name: name, sets: [], lateFromWatch: true), at: at)
            let count = exercise(home)?.sets.count ?? 0
            log.ref = SetRef(slot: home, index: count)
        }
        guard let i = exercises.firstIndex(where: { $0.id == log.ref.slot }) else { return log }
        let done = SetSpec(done: log)
        while exercises[i].sets.count <= log.ref.index { exercises[i].sets.append(exercises[i].sets.last ?? done) }
        if exercises[i].sets[log.ref.index].kind != log.kind { exercises[i].sets[log.ref.index] = done }
        return log
    }

    /// La serie que ya llegó del reloj: en su lugar o en el que se le hizo (`makeRoom`).
    public func receivedLog(_ log: SetLog) -> SetLog? {
        if let mine = self.log(log.ref), mine.exerciseID == log.exerciseID { return mine }
        return logs.first { $0.exerciseID == log.exerciseID && $0.completedAt == log.completedAt }
    }

    /// Regresa un ejercicio saltado: sus series de trabajo vuelven a tocar (el calentamiento, no). Devuelve si había algo saltado.
    @discardableResult
    public mutating func unskipExercise(_ slot: String) -> Bool {
        guard endedAt == nil, inProgress == nil else { return false }
        let back = skipped.filter { $0.slot == slot && spec($0)?.kind.isWorking == true }
        guard let first = back.min(by: { $0.index < $1.index }) else { return false }
        skipped.removeAll { back.contains($0) }
        anchor = first
        return true
    }

    /// La procedencia queda en la misma foto que se guarda al tomar el control de una rutina del reloj.
    public mutating func markWatchImport() {
        for index in logs.indices where logs[index].phoneEditedAt == nil { logs[index].importedFromWatch = true }
    }

    private mutating func commitLog(_ log: SetLog) -> LogOutcome {
        let ref = log.ref
        inProgress = nil
        logs.append(log)
        anchor = ref
        if stopwatch?.ref == ref { stopwatch = nil }
        let broken = records.filter { $0.ref == ref }.map(\.record)
        return LogOutcome(log: log, records: broken, next: transition(from: ref, reps: log.kind.isTimed ? nil : log.performance.reps, rpe: log.rpe))
    }

    /// Cierra un drop a medias con los tramos que se alcanzaron.
    public mutating func finishCurrentDrop() {
        guard let open = inProgress else { return }
        inProgress = nil
        logs.append(open)
        anchor = open.ref
    }

    /// Pasa a otro ejercicio sin acabar el de ahora: su primera serie pendiente es la que toca; las que faltan del anterior
    /// se quedan pendientes y vuelven después, en su orden. Un drop a medias se cierra con lo hecho. Sin series pendientes
    /// en ese ejercicio, no cambia nada.
    public mutating func jump(to slot: String) {
        guard let ex = exercise(slot),
              let first = ex.sets.indices.map({ SetRef(slot: slot, index: $0) }).first(where: { isPending($0) }) else { return }
        if inProgress != nil { finishCurrentDrop() }
        // El que dejas a medias queda esperando (si de verdad le falta algo y no es del mismo bloque).
        if let left = current?.slot ?? anchor?.slot, block(of: left) != block(of: slot) {
            var list = (postponed ?? []).filter { $0 != left && $0 != slot }
            list.append(left)
            postponed = list
        } else {
            postponed = postponed?.filter { $0 != slot }
        }
        postponed = postponed?.filter { $0 != slot }
        // El cronómetro es de lo que estabas haciendo: al volver empieza de cero.
        stopwatch = nil
        anchor = first
    }

    /// Salta la serie actual. Un drop a medias se cierra con lo hecho.
    public mutating func skipCurrent() {
        if inProgress != nil { finishCurrentDrop(); return }
        guard let ref = current else { return }
        skipped.append(ref)
        anchor = ref
    }

    /// Salta una serie pendiente (auditoría: mantener presionado su punto o "Saltar esta serie" en el menú del ejercicio).
    /// Si es la actual, es `skipCurrent`; una hecha o ya saltada no cambia.
    public mutating func skip(_ ref: SetRef) {
        if ref == current { skipCurrent(); return }
        guard isPending(ref) else { return }
        skipped.append(ref)
    }

    /// Salta lo que falta de un ejercicio ("Saltado hoy").
    public mutating func skipExercise(_ slot: String) {
        if inProgress?.ref.slot == slot { finishCurrentDrop() }
        for ref in steps where ref.slot == slot && isPending(ref) { skipped.append(ref) }
    }

    /// Recupera únicamente el último salto al continuar. Conserva las pausas,
    /// correcciones y series realizadas, incluido un drop que ya se cerró.
    @discardableResult
    public mutating func resumeFinalSkip(_ refs: [SetRef]) -> Bool {
        guard let first = refs.first, endedAt == nil, current == nil,
              skipped.suffix(refs.count).elementsEqual(refs),
              refs.allSatisfy({ spec($0) != nil && log($0) == nil }) else { return false }
        skipped.removeLast(refs.count)
        anchor = first
        return true
    }

    /// Deshace la última serie (o el último tramo de un drop) y la vuelve la actual.
    @discardableResult
    public mutating func undoLast() -> SetRef? {
        if var open = inProgress {
            if open.dropSegments.isEmpty { inProgress = nil } else { open.dropSegments.removeLast(); inProgress = open }
            anchor = open.ref
            return open.ref
        }
        guard let last = logs.popLast() else { return nil }
        anchor = last.ref
        restoreCarriedWeight(from: last.ref)
        return last.ref
    }

    /// Corrige una serie ya hecha. Los récords se recalculan solos.
    /// En un drop también se corrigen sus tramos (`dropSegments`, T3-B) y en una unilateral, el lado (`side`, T4-B).
    public mutating func editLog(_ ref: SetRef, performance: SetPerformance? = nil, rpe: Double?? = nil, seconds: Int?? = nil,
                                 source: RepSource? = nil, dropSegments: [SetPerformance]? = nil, side: SetSide? = nil,
                                 kind: SetKind? = nil, phoneEditedAt: Date? = nil) {
        guard let i = logs.firstIndex(where: { $0.ref == ref }) else { return }
        if let phoneEditedAt { logs[i].phoneEditedAt = phoneEditedAt }
        // El tipo de una hecha, solo entre los que se miden igual; fuera de "por lado", de los dos lados.
        if let kind, kind != logs[i].kind, Self.doneKinds(from: logs[i].kind).contains(kind) {
            logs[i].kind = kind
            if kind != .unilateral { logs[i].side = .both }
        }
        if let performance { logs[i].performance = performance }
        if let dropSegments, logs[i].kind == .drop { logs[i].dropSegments = dropSegments }
        if let side, logs[i].kind == .unilateral { logs[i].side = side }
        if let rpe { logs[i].rpe = rpe }
        if let seconds { logs[i].seconds = seconds }
        if let source { logs[i].source = source }
    }

    /// Cambia el tipo de una serie que falta (la actual o una pendiente), solo hoy. Al
    /// pasar a "por tiempo" lleva `seconds` (si no traía) y deja de tener reps; al volver a reps, `reps` si no traía; un drop
    /// nace con `dropWeights`; fuera de "por lado" el lado vuelve a ambos. Una hecha, una saltada o un drop a medias no
    /// cambian. Devuelve si cambió.
    @discardableResult
    public mutating func setKind(_ kind: SetKind, for ref: SetRef, seconds: Int = 45, reps: Int = 10, dropWeights: [Double] = []) -> Bool {
        guard inProgress?.ref != ref, isPending(ref), let i = exercises.firstIndex(where: { $0.id == ref.slot }),
              exercises[i].sets.indices.contains(ref.index) else { return false }
        var spec = exercises[i].sets[ref.index]
        guard spec.kind != kind else { return false }
        let wasTimed = spec.kind.isTimed
        spec.kind = kind
        if kind.isTimed {
            spec.seconds = spec.seconds ?? seconds
            spec.reps = nil
        } else if wasTimed || spec.reps == nil {
            spec.reps = reps
        }
        if kind != .unilateral { spec.side = .both }
        spec.dropWeights = kind == .drop ? dropWeights : []
        exercises[i].sets[ref.index] = spec
        return true
    }

    /// Los tipos a los que puede pasar una serie ya hecha: los que se miden igual (peso y reps, un solo tramo). Una por
    /// tiempo o un drop no cambian de tipo: no hay reps o tramos que inventar.
    public static func doneKinds(from kind: SetKind) -> [SetKind] {
        let same: [SetKind] = [.warmup, .normal, .failure, .amrap, .unilateral]
        return same.contains(kind) ? same : []
    }

    /// Lo que anotaste manda en lo que sigue: si una serie de trabajo se hizo con otro peso que el planeado, las pendientes
    /// del mismo ejercicio planeadas con ese mismo peso pasan al peso anotado (la primera vez, "elige un peso", o cuando
    /// ajustas a media sesión). Una pirámide (pesos planeados distintos), los calentamientos, los drops y las series por
    /// tiempo no se tocan. Devuelve si cambió algo.
    /// Si la serie ya había pasado su peso antes (al corregirla), primero lo regresa: así corregir 80 → 70 deja las
    /// pendientes en 70 y no en 80.
    @discardableResult
    public mutating func carryWeight(from ref: SetRef) -> Bool {
        var changed = restoreCarriedWeight(from: ref)
        guard let log = log(ref), let planned = spec(ref), planned.kind.isWorking, !planned.kind.isTimed, planned.kind != .drop,
              let i = exercises.firstIndex(where: { $0.id == ref.slot }) else { return changed }
        let done = log.performance.weight
        guard abs(done - planned.weight) > 1e-9 else { return changed }
        for j in exercises[i].sets.indices where j != ref.index {
            let other = exercises[i].sets[j]
            guard other.kind.isWorking, !other.kind.isTimed, other.kind != .drop, abs(other.weight - planned.weight) < 1e-9,
                  isPending(SetRef(slot: ref.slot, index: j)) else { continue }
            exercises[i].sets[j].weight = done
            carriedWeights = (carriedWeights ?? []) + [CarriedWeight(from: ref, index: j, original: other.weight, carried: done)]
            changed = true
        }
        return changed
    }

    /// Regresa a su peso planeado las pendientes que recibieron el peso de `ref` (deshacer o borrar esa serie). Las que ya
    /// se hicieron o se cambiaron después no se tocan. Devuelve si cambió algo.
    @discardableResult
    public mutating func restoreCarriedWeight(from ref: SetRef) -> Bool {
        guard let all = carriedWeights, all.contains(where: { $0.from == ref }),
              let i = exercises.firstIndex(where: { $0.id == ref.slot }) else { return false }
        var changed = false
        for carry in all where carry.from == ref && exercises[i].sets.indices.contains(carry.index) {
            guard isPending(SetRef(slot: ref.slot, index: carry.index)),
                  abs(exercises[i].sets[carry.index].weight - carry.carried) < 1e-9 else { continue }
            exercises[i].sets[carry.index].weight = carry.original
            changed = true
        }
        let rest = all.filter { $0.from != ref }
        carriedWeights = rest.isEmpty ? nil : rest
        return changed
    }

    /// Agrega una serie igual a la última del ejercicio. Devuelve su referencia.
    @discardableResult
    public mutating func addSet(to slot: String) -> SetRef? {
        guard let i = exercises.firstIndex(where: { $0.id == slot }), let last = exercises[i].sets.last else { return nil }
        exercises[i].sets.append(last)
        return SetRef(slot: slot, index: exercises[i].sets.count - 1)
    }

    /// Reemplaza un ejercicio. Si ya tenía series hechas, esas se quedan con el original y lo que falta pasa al nuevo,
    /// en un lugar justo después y en la misma superserie. `sets` por defecto copia lo que faltaba.
    /// Devuelve el lugar del nuevo.
    @discardableResult
    public mutating func replaceExercise(_ slot: String, with exerciseID: String, name: String, sets: [SetSpec]? = nil,
                                         scope: ReplaceScope, reason: ReplaceReason? = nil) -> String? {
        if inProgress?.ref.slot == slot { finishCurrentDrop() }
        if stopwatch?.ref.slot == slot { stopwatch = nil }
        guard let i = exercises.firstIndex(where: { $0.id == slot }) else { return nil }
        let original = exercises[i]
        let touched = original.sets.indices.filter { !isPending(SetRef(slot: slot, index: $0)) }
        let remaining = original.sets.indices.filter { isPending(SetRef(slot: slot, index: $0)) }.map { original.sets[$0] }
        let newSets = sets ?? remaining
        let replacement = SessionExercise(exerciseID: exerciseID, name: name, sets: newSets,
                                          supersetGroup: original.supersetGroup, replacedExerciseID: original.exerciseID)
        let wasCurrent = current?.slot == slot
        var newSlot = slot
        if logs.contains(where: { $0.ref.slot == slot }) {
            // Se queda lo hecho hasta la última serie tocada; lo pendiente de en medio cuenta como saltado.
            let keep = (touched.max() ?? -1) + 1
            for index in 0..<keep where isPending(SetRef(slot: slot, index: index)) { skipped.append(SetRef(slot: slot, index: index)) }
            exercises[i].sets = Array(original.sets.prefix(keep))
            var added = replacement
            added.id = uniqueSlot(exerciseID)
            newSlot = added.id
            exercises.insert(added, at: i + 1)
        } else {
            var same = replacement
            same.id = slot
            exercises[i] = same
            skipped.removeAll { $0.slot == slot }
            restPreferences.bySet = restPreferences.bySet.filter { $0.key.slot != slot }
        }
        if wasCurrent || anchor?.slot == slot { anchor = SetRef(slot: newSlot, index: 0) }
        replacements.append(ExerciseReplacement(slot: slot, newSlot: newSlot, fromExerciseID: original.exerciseID,
                                                toExerciseID: exerciseID, toName: name, scope: scope, reason: reason))
        return newSlot
    }

    /// Quita un ejercicio de esta sesión (no cambia la rutina). Sus series hechas hoy se descartan.
    public mutating func removeExercise(_ slot: String) {
        let order = steps
        if let ref = current, ref.slot == slot, let i = order.firstIndex(of: ref) {
            anchor = (order[(i + 1)...] + order[..<i]).first { $0.slot != slot && isPending($0) }
        } else if anchor?.slot == slot {
            anchor = current
        }
        if inProgress?.ref.slot == slot { inProgress = nil }
        exercises.removeAll { $0.id == slot }
        logs.removeAll { $0.ref.slot == slot }
        skipped.removeAll { $0.slot == slot }
        restPreferences.bySet = restPreferences.bySet.filter { $0.key.slot != slot }
    }

    /// Cambia el orden de un ejercicio.
    public mutating func moveExercise(_ slot: String, to index: Int) {
        guard let from = exercises.firstIndex(where: { $0.id == slot }) else { return }
        let keep = current
        let item = exercises.remove(at: from)
        exercises.insert(item, at: min(max(0, index), exercises.count))
        anchor = keep
    }

    /// Mueve un bloque entero (un ejercicio suelto o una superserie) a otra posición, solo en esta sesión.
    /// La serie actual no cambia: lo hecho no se mueve de lugar en el registro.
    public mutating func moveBlock(at from: Int, to destination: Int) {
        var order = blocks
        guard order.indices.contains(from) else { return }
        let keep = current
        let moved = order.remove(at: from)
        order.insert(moved, at: min(max(0, destination), order.count))
        let byID = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })
        exercises = order.flatMap { $0 }.compactMap { byID[$0] }
        anchor = keep
    }

    /// Es la última serie de trabajo de su ejercicio (no le queda ninguna pendiente después): ahí se pregunta por el
    /// ejercicio entero.
    public func isLastWorkingSet(_ ref: SetRef) -> Bool {
        guard let exercise = exercise(ref.slot) else { return false }
        return !exercise.sets.indices.contains { index in
            index != ref.index && exercise.sets[index].kind.isWorking && isPending(SetRef(slot: ref.slot, index: index))
        }
    }

    /// El ejercicio que sigue a `slot` y que todavía no está en su superserie (para unirlos, SK), o nil.
    public func nextOutsideSuperset(after slot: String) -> SessionExercise? {
        guard let i = exercises.firstIndex(where: { $0.id == slot }) else { return nil }
        var j = i + 1
        if let group = exercises[i].supersetGroup { while j < exercises.count, exercises[j].supersetGroup == group { j += 1 } }
        return j < exercises.count ? exercises[j] : nil
    }

    /// Une el ejercicio `slot` (o su superserie) con el que sigue, solo hoy (SK). La rutina no cambia.
    public mutating func supersetWithNext(_ slot: String) {
        guard let i = exercises.firstIndex(where: { $0.id == slot }), let next = nextOutsideSuperset(after: slot),
              let j = exercises.firstIndex(where: { $0.id == next.id }) else { return }
        let group = exercises[i].supersetGroup ?? (exercises.compactMap(\.supersetGroup).max() ?? 0) + 1
        var k = i
        while k > 0, exercises[k - 1].supersetGroup != nil, exercises[k - 1].supersetGroup == exercises[i].supersetGroup { k -= 1 }
        for index in k...i where exercises[index].supersetGroup == nil || exercises[index].supersetGroup == exercises[i].supersetGroup {
            exercises[index].supersetGroup = group
        }
        let other = exercises[j].supersetGroup
        for index in j..<exercises.count where index == j || (other != nil && exercises[index].supersetGroup == other) {
            exercises[index].supersetGroup = group
        }
    }

    /// Agrega un ejercicio a la sesión de hoy, al final (o en `index`). No cambia la rutina. Devuelve su lugar.
    @discardableResult
    public mutating func addExercise(_ exercise: SessionExercise, at index: Int? = nil) -> String {
        var item = exercise
        item.id = uniqueSlot(exercise.id)
        item.supersetGroup = nil
        exercises.insert(item, at: min(max(0, index ?? exercises.count), exercises.count))
        return item.id
    }

    /// Borra una serie hecha: vuelve a quedar pendiente y se retoma después de la actual.
    public mutating func removeLog(_ ref: SetRef) {
        let keep = current
        if inProgress?.ref == ref { inProgress = nil }
        logs.removeAll { $0.ref == ref }
        restoreCarriedWeight(from: ref)
        if let keep, keep != ref { anchor = keep }
    }

    /// Historial editable: agrega una serie ya hecha al final de un ejercicio de una sesión, con su plan igual a lo
    /// hecho. Sirve para la sesión pasada (agregar una serie que faltó o llenar una sesión registrada a mano). Un drop
    /// llega como serie normal (sus tramos se corrigen después). Devuelve su referencia; nil si el lugar no existe.
    @discardableResult
    public mutating func addDoneSet(to slot: String, spec: SetSpec, completedAt: Date, rpe: Double? = nil,
                                    source: RepSource = .manual) -> SetRef? {
        guard let i = exercises.firstIndex(where: { $0.id == slot }) else { return nil }
        var planned = spec
        if planned.kind == .drop { planned.kind = .normal; planned.dropWeights = [] }
        if planned.kind.isTimed { planned.reps = nil } else if planned.reps == nil { planned.reps = 0 }
        exercises[i].sets.append(planned)
        let ref = SetRef(slot: slot, index: exercises[i].sets.count - 1)
        logs.append(SetLog(ref: ref, exerciseID: exercises[i].exerciseID, kind: planned.kind, side: planned.side,
                           performance: SetPerformance(weight: planned.weight, reps: planned.reps ?? 0),
                           seconds: planned.kind.isTimed ? planned.seconds : nil, rpe: rpe, source: source,
                           completedAt: completedAt))
        return ref
    }

    /// "Calentamiento sugerido" apagado: los calentamientos pendientes quedan saltados. Encendido: vuelven.
    public mutating func setWarmupsSkipped(_ skip: Bool) {
        let warmups = steps.filter { spec($0)?.kind == .warmup }
        if skip {
            for ref in warmups where isPending(ref) { skipped.append(ref) }
        } else {
            // Donde ya hiciste series de trabajo, el calentamiento no vuelve: te regresaba a un ejercicio ya hecho.
            let worked = Set(logs.filter(\.kind.isWorking).map(\.ref.slot))
            skipped.removeAll { ref in warmups.contains(ref) && !worked.contains(ref.slot) }
        }
    }

    /// Agrega series de calentamiento al principio de un ejercicio que todavía no se toca (sin series hechas ni saltadas,
    /// ni descanso propio por serie): así ningún índice registrado cambia. Si era donde iba la sesión, empieza por el
    /// calentamiento. Devuelve si se agregaron.
    @discardableResult
    public mutating func insertWarmups(_ warmups: [SetSpec], into slot: String) -> Bool {
        guard !warmups.isEmpty, endedAt == nil, let i = exercises.firstIndex(where: { $0.id == slot }),
              !logs.contains(where: { $0.ref.slot == slot }), !skipped.contains(where: { $0.slot == slot }),
              inProgress?.ref.slot != slot, !restPreferences.bySet.keys.contains(where: { $0.slot == slot }) else { return false }
        let wasCurrent = current?.slot == slot
        exercises[i].sets.insert(contentsOf: warmups.map { var s = $0; s.kind = .warmup; return s }, at: 0)
        if wasCurrent || anchor?.slot == slot { anchor = SetRef(slot: slot, index: 0) }
        return true
    }

    /// Apunta a una serie pendiente para marcarla (lo que el reloj marcó sin iPhone cae en su lugar, aunque el iPhone fuera
    /// en otra). Devuelve si esa serie es ahora la actual.
    @discardableResult
    public mutating func aim(at ref: SetRef) -> Bool {
        guard inProgress == nil, isPending(ref) else { return current == ref }
        anchor = ref
        return current == ref
    }

    /// Empieza (o sigue) desde otro ejercicio. Lo de antes queda pendiente y se retoma al final.
    @discardableResult
    public mutating func start(fromExercise slot: String) -> Bool {
        guard let ref = steps.first(where: { $0.slot == slot && isPending($0) }) else { return false }
        if inProgress != nil { finishCurrentDrop() }
        if stopwatch?.ref != ref { stopwatch = nil }
        anchor = ref
        return true
    }

    /// Cambia el modo de descanso desde la hoja, para esta serie, este ejercicio o todos.
    public mutating func setRest(_ setting: RestSetting, scope: RestScope, for ref: SetRef? = nil) {
        guard let ref = ref ?? current, let ex = exercise(ref.slot) else {
            if scope == .always { restPreferences = RestPreferences(always: setting) }
            return
        }
        restPreferences.apply(setting, scope: scope, set: ref, exerciseID: ex.exerciseID)
    }

    public mutating func pause(at date: Date) {
        guard pausedAt == nil, endedAt == nil else { return }
        pausedAt = date
    }

    public mutating func resume(at date: Date) {
        guard let pausedAt else { return }
        pausedSeconds += max(0, date.timeIntervalSince(pausedAt))
        if date > pausedAt { pauseIntervals = (pauseIntervals ?? []) + [DateInterval(start: pausedAt, end: date)] }
        // El cronómetro no cuenta la pausa.
        stopwatch?.startedAt.addTimeInterval(max(0, date.timeIntervalSince(pausedAt)))
        self.pausedAt = nil
    }

    /// Termina y guarda. Si queda algo pendiente, es "terminar antes": lo que falta queda como no hecho.
    public mutating func finish(at date: Date) {
        guard endedAt == nil else { return }
        if pausedAt != nil { resume(at: date) }
        openRest = nil
        finishCurrentDrop()
        endedEarly = steps.contains { isPending($0) }
        endedAt = date
    }

    /// La sesión vuelve a estar abierta, con todo lo hecho; el tiempo entre el Fin y volver cuenta como activo (se estuvo en
    /// el gimnasio). Lo que se deshace lo decide la app.
    public mutating func reopen() {
        guard endedAt != nil else { return }
        endedAt = nil
        endedEarly = false
    }

    // MARK: Sesión pasada (Historial)

    /// La misma sesión revisada contra otro historial. Al corregir o borrar otra sesión, sus récords se recalculan.
    public func rebased(on history: RecordBook) -> WorkoutSession {
        var copy = self
        copy.history = history
        return copy
    }

    /// Corregir la hora de una sesión ya terminada: empieza en `start` y termina en `end` (si `end` es antes, en `start`).
    /// Las series se recorren con el inicio (guardan su orden y su separación) y se quedan dentro del rango nuevo; las
    /// pausas no pasan de lo que dura. La duración (`activeDuration`) sale del rango nuevo.
    public func retimed(start: Date, end: Date) -> WorkoutSession {
        var copy = self
        let finish = max(start, end)
        let shift = start.timeIntervalSince(startedAt)
        copy.logs = logs.map { log in
            var moved = log
            moved.completedAt = min(max(log.completedAt.addingTimeInterval(shift), start), finish)
            return moved
        }
        // Las pausas se mueven con la sesión; lo que quede fuera se recorta.
        copy.pauseIntervals = pauseIntervals?.compactMap { pause in
            let from = max(pause.start.addingTimeInterval(shift), start), to = min(pause.end.addingTimeInterval(shift), finish)
            return from < to ? DateInterval(start: from, end: to) : nil
        }
        copy.startedAt = start
        if endedAt != nil { copy.endedAt = finish }
        copy.pausedAt = nil
        copy.pausedSeconds = min(pausedSeconds, finish.timeIntervalSince(start))
        return copy
    }

    /// Una sesión ya terminada armada desde sus series guardadas: el historial sembrado o importado no guarda la foto
    /// de la sesión. Las series que no caben en `exercises` se ignoran; lo que no tiene serie queda como no hecho.
    public static func completed(routineID: String?, routineName: String, exercises: [SessionExercise], logs: [SetLog],
                                 history: RecordBook, startedAt: Date, endedAt: Date) -> WorkoutSession {
        var session = WorkoutSession(routineID: routineID, routineName: routineName, exercises: exercises, history: history,
                                     startedAt: startedAt)
        var seen: Set<SetRef> = []
        session.logs = logs.sorted { $0.completedAt < $1.completedAt }.filter { log in
            session.spec(log.ref) != nil && seen.insert(log.ref).inserted
        }
        session.anchor = session.logs.last?.ref
        session.endedEarly = session.steps.contains { session.isPending($0) }
        session.endedAt = max(endedAt, startedAt)
        return session
    }

    /// "Repetir esta sesión": los mismos ejercicios, en el mismo orden y con las mismas superseries, con el peso y las reps
    /// que se hicieron en cada serie (lo que no se hizo, como estaba planeado). Empieza de cero en `startedAt`.
    public func repeated(history: RecordBook, restPreferences: RestPreferences, startedAt: Date) -> WorkoutSession {
        let fresh = exercises.map { exercise -> SessionExercise in
            var copy = exercise
            copy.id = exercise.exerciseID
            copy.replacedExerciseID = nil
            copy.sets = exercise.sets.indices.map { index in
                var spec = exercise.sets[index]
                guard let log = log(SetRef(slot: exercise.id, index: index)) else { return spec }
                spec.weight = log.performance.weight
                spec.side = log.side
                if spec.kind.isTimed {
                    spec.seconds = log.seconds ?? spec.seconds
                } else {
                    spec.reps = log.performance.reps
                }
                if spec.kind == .drop, !log.dropSegments.isEmpty { spec.dropWeights = log.dropSegments.map(\.weight) }
                return spec
            }
            return copy
        }
        return WorkoutSession(routineID: routineID, routineName: routineName, exercises: fresh, history: history,
                              restPreferences: restPreferences, restDurations: restDurations, startedAt: startedAt)
    }

    // MARK: Privado

    func isPending(_ ref: SetRef) -> Bool {
        !logs.contains { $0.ref == ref } && !skipped.contains(ref) && inProgress?.ref != ref
    }

    /// La siguiente serie pendiente después de `ref`, dando la vuelta al principio si hace falta.
    func following(_ ref: SetRef) -> SetRef? {
        let order = steps
        guard let i = order.firstIndex(of: ref) else { return order.first { isPending($0) && $0 != ref } }
        // Igual que `current`: primero lo que falta de este bloque, luego lo que dejaste esperando y al final el primer
        // pendiente de la rutina. Si no, el descanso anunciaba un ejercicio y la tarjeta ponía otro.
        let mates = Set(blocks.first { $0.contains(ref.slot) } ?? [ref.slot])
        let rotated = Array(order[(i + 1)...]) + Array(order[..<i])
        if let same = rotated.first(where: { mates.contains($0.slot) && isPending($0) }) { return same }
        let next = order.first { isPending($0) && $0 != ref }
        // Al cambiar de bloque, lo que dejaste esperando va primero (igual que `current`).
        if let next, block(of: next.slot) != block(of: ref.slot),
           let slot = waiting.first(where: { $0 != ref.slot }),
           let waitingNext = order.first(where: { $0.slot == slot && isPending($0) && $0 != ref }) { return waitingNext }
        return next
    }

    /// El descanso después de la última serie, con el plan que ya corre en otro aparato. Nil si después de ella no se descansa.
    public func restAfterLast(plan: RestPlan, startedAt: Date) -> OpenRest? {
        guard let last = logs.last,
              case .rest(_, let then) = transition(from: last.ref, reps: last.performance.reps, rpe: last.rpe) else { return nil }
        return OpenRest(plan: plan, startedAt: startedAt, after: last.ref, then: then)
    }

    func transition(from ref: SetRef, reps: Int?, rpe: Double?) -> NextStep {
        guard let next = following(ref), let from = exercise(ref.slot), let to = exercise(next.slot),
              let fromSpec = spec(ref), let toSpec = spec(next) else { return .finish }
        let numbering = to.number(of: next.index)
        let upcoming: Upcoming = next.slot == ref.slot
            ? .set(next, number: numbering?.number ?? next.index + 1, count: numbering?.count ?? to.sets.count, kind: toSpec.kind)
            : .exercise(next, exerciseID: to.exerciseID, name: to.name)
        if next.slot != ref.slot, fromSpec.kind.isWorking, toSpec.kind.isWorking,
           let block = blocks.first(where: { $0.contains(ref.slot) }), block.count > 1,
           let a = block.firstIndex(of: ref.slot), let b = block.firstIndex(of: next.slot), b > a {
            return .supersetNoRest(next: upcoming)
        }
        let setting = restPreferences.setting(for: ref, exerciseID: from.exerciseID)
        return .rest(RestEngine.plan(after: fromSpec.kind, reps: reps, planned: fromSpec.reps, rpe: rpe, setting: setting, durations: restDurations),
                     then: upcoming)
    }

    private func uniqueSlot(_ base: String) -> String {
        var candidate = base
        var n = 2
        while exercises.contains(where: { $0.id == candidate }) {
            candidate = "\(base)-\(n)"
            n += 1
        }
        return candidate
    }
}
