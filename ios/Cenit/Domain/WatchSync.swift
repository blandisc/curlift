import Foundation
import SwiftData
import UIKit
import CenitCore
import CenitDesign
import CenitMotion

// El iPhone frente a las pantallas del Apple Watch v1: lo que dibuja el reloj, la rutina que baja para funcionar sin
// iPhone y lo que el reloj hizo sin iPhone.

// MARK: - Lo que dibuja el reloj

extension SessionModel {
    /// Las pantallas del reloj (`WatchSessionState.display`): la serie, la carga, los puntos y el descanso. Sale de la misma
    /// regla que usa el reloj sin iPhone (`WatchSetDisplay.make`).
    var watchDisplay: WatchSetDisplay {
        let lastTimes = info.compactMapValues { $0.lastTime.map(WatchLoad.init) }
        let rest = rest.map { WatchSetDisplay.Rest(startedAt: $0.startedAt, endsAt: watchRestEnd($0)) }
        // Por tiempo, la placa lleva los segundos en `draftWeight` y el peso (peso y tiempo) en `draftLoad`.
        let timed = currentSpec?.kind.isTimed == true
        // En el descanso la placa ya tiene la serie que sigue: con peso, su carga viaja también (la corona la prepara).
        let draft = rest == nil ? WatchLoad(weight: timed ? (weighsTimed ? draftLoad : currentSpec?.weight ?? 0) : draftWeight,
                                            reps: timed ? 0 : draftReps)
            : (timed ? nil : WatchLoad(weight: draftWeight, reps: draftReps))
        let draftSeconds = rest == nil && timed ? Int(draftWeight.rounded()) : nil
        var display = WatchSetDisplay.make(session: session, trainingType: type.rawValue, unit: WeightDisplay.unit,
                                           lastTimes: lastTimes, draft: draft, draftSeconds: draftSeconds, rest: rest)
        if summary == nil, let key = display.exerciseID { display.exerciseDetail = watchCard(for: key) }
        // Sin peso elegido el reloj también lo pide en lugar de registrar un 0.
        if summary == nil, self.rest == nil, weightMissing { display.needsWeight = true }
        if summary != nil {
            display.phase = .finished
            var done = WatchSetDisplay.Summary(session)
            done.records = recordCount
            display.summary = done
        }
        // La corona salta como los − / + del iPhone en este ejercicio.
        display.weightStep = currentExercise.flatMap { info(for: $0)?.loadKind.step }
        display.recordPossible = recordPreview != nil ? true : nil
        display.recordSet = celebratingRecord
        display.recordBefore = celebratingRecord == nil ? nil : recordBefore
        display.zones = heartRate.zones
        // «−30» con su piso, la meta del descanso por pulso, el lado que toca, los récords por nombre y lo que se elige en
        // Libre.
        if let run = self.rest {
            display.canShortenRest = canShortenRest
            display.restPlan = run.plan
            display.pulseRest = watchPulseRest(run)
            display.offer = nextWeightSuggestion.map { .init(weight: $0.weight, harder: $0.harder) }
        }
        if currentSpec?.kind == .unilateral, draftSide != .both { display.side = draftSide.rawValue }
        if display.summary != nil { display.summary?.recordLines = watchRecordLines }
        if display.phase == .choosing {
            display.freeChoices = frequentExercises(limit: 8).map { entry in
                WatchSetDisplay.FreeChoice(key: entry.key, name: entry.name,
                                           last: entry.lastSets.max { $0.weight < $1.weight }.map(WatchLoad.init))
            }
        }
        return display
    }

    /// Descanso por pulso: «baja a 110» y «mínimo 2:00»; el aro va del pico a la meta.
    private func watchPulseRest(_ run: RestRun) -> WatchSetDisplay.PulseRest? {
        guard case .heartRate(_, let minimum, let maximum, _, _) = run.plan else { return nil }
        let peak = heartRate.peak(restStartedAt: run.startedAt)
        let status = RestClock.status(run.plan, elapsed: restNow.timeIntervalSince(run.startedAt),
                                       heartRate: heartRate.heartRate(at: restNow, restStartedAt: run.startedAt),
                                       peak: peak, zones: heartRate.zones)
        guard let target = status.targetHeartRate else { return nil }
        return WatchSetDisplay.PulseRest(target: Int(target.rounded()), minimumSeconds: minimum, maximumSeconds: maximum, peak: peak.map { Int($0.rounded()) })
    }

    /// Los récords de hoy por nombre, uno por ejercicio (la mejor serie que rompió uno).
    private var watchRecordLines: [WatchSetDisplay.Summary.RecordLine]? {
        var lines: [WatchSetDisplay.Summary.RecordLine] = []
        var seen: Set<String> = []
        for record in session.records {
            guard let log = session.log(record.ref), seen.insert(log.exerciseID).inserted else { continue }
            let name = session.exercises.first { $0.id == record.ref.slot }?.name ?? log.exerciseID
            lines.append(.init(name: name, load: WatchLoad(log.performance), exerciseID: log.exerciseID))
        }
        return lines.isEmpty ? nil : lines
    }

    /// La copia viva que viaja con cada estado. Si se corta la conexión, el reloj sigue con ella.
    var watchSnapshot: WatchSessionSnapshot? {
        guard summary == nil else { return nil }
        let display = watchDisplay
        return WatchSessionSnapshot(routineKey: session.routineID ?? "", trainingType: type.rawValue, unit: WeightDisplay.unit,
                                    session: session, lastTimes: info.compactMapValues { $0.lastTime.map(WatchLoad.init) },
                                    rest: display.rest, zones: display.zones,
                                    draftWeight: currentSpec.flatMap { $0.kind.isTimed || $0.weight == draftWeight ? nil : draftWeight },
                                    weightless: WatchPlanBuilder.weightless(session.exercises, info: info,
                                                                            // Un 0 elegido a propósito sí es el dato.
                                                                            chosen: weightMissing ? nil : currentExercise?.exerciseID),
                                    restPlan: display.restPlan)
    }

    /// Si lo que llega del reloj es de esta sesión (mismo inicio y rutina).
    func owns(_ item: WatchOfflineItem) -> Bool { watchWorkoutID.owns(item) }

    /// Quién es esta sesión para el reloj (inicio y rutina): va en el estado, en el fin y en la cola (m4).
    var watchWorkoutID: WatchWorkoutID { WatchWorkoutID(startedAt: session.startedAt, routineKey: session.routineID ?? "") }

    func owns(_ workout: WatchWorkoutID) -> Bool { workout == watchWorkoutID }

    /// Lo que el reloj hizo sin conexión, aplicado a la sesión abierta. Sin duplicar: una serie que ya está se corrige si el
    /// reloj la cambió; si los dos la cambiaron, gana el cambio más reciente y queda el aviso (`watchMerge`). Una que falta
    /// se marca en su lugar con la hora en que se hizo. Devuelve si se aplicó.
    @discardableResult
    func applyFromWatch(_ item: WatchOfflineItem) -> Bool {
        guard summary == nil, owns(item) else { return false }
        switch item.kind {
        case .set(let sent, _):
            // Un drop a medias en el iPhone no se interrumpe: la serie espera y el reloj la reenvía.
            guard session.inProgress == nil || session.receivedLog(sent) != nil else { return false }
            // El plan pudo cambiar en los dos lados: primero su lugar. Así nada de lo de abajo (el descanso, la pausa) se toca si
            // la serie no se puede guardar.
            let log = receivePlan(item, for: sent)
            if let mine = session.log(log.ref) {
                let decision = WatchMerge.decide(phone: mine, phoneChangedAt: mine.phoneEditedAt, watch: log,
                                                 watchChangedAt: item.issuedAt, baseline: item.baseline, now: clock.now)
                if let notice = decision.notice { watchMerge = notice }
                guard decision.appliesWatch else { return false }
                guard mine.phoneEditedAt.map({ $0 <= (item.issuedAt ?? log.completedAt) }) ?? true else { return false }
                applyWatchCorrection(log)
                return true
            }
            guard aimFromWatch(log.ref) else { return false }
            if isPaused { resume() }
            if isResting { endRest(ready: false) }
            complete(source: log.source, reps: log.performance.reps, at: log.completedAt, finishOnLast: false, offlineLog: log)
            return session.log(log.ref) != nil
        case .removed(let sent):
            // Lo que se deshizo ya no está aquí (o nunca llegó): no hay nada que quitar, y lo que ocupe su lugar es otra serie.
            let here: SetRef? = if item.removedLog != nil { item.undoneLog(in: session)?.ref } else { sent }
            guard let ref = here else { return true }
            guard session.logs.last?.ref == ref, session.inProgress == nil,
                  session.log(ref)?.phoneEditedAt.map({ $0 <= (item.issuedAt ?? .distantPast) }) ?? true else { return false }
            undoLast()
            return true
        case .finished(let snapshot):
            // No cerrar en vacío ni a medias. El reloj conserva el cierre hasta que lleguen las series pendientes.
            let pairs = snapshot.logs.compactMap { log in session.receivedLog(log).map { mine in (log, mine) } }
            // Lo que falta y ya estaba aquí cuando el reloj tomó su copia se borró en el iPhone: no hay que esperarlo.
            let waiting = snapshot.logs.contains { session.receivedLog($0) == nil && item.onPhone?.contains($0.ref) != true }
            guard !pairs.isEmpty, !waiting else { return false }
            let end = snapshot.endedAt ?? item.issuedAt
            for (log, mine) in pairs where mine.phoneEditedAt == nil && log.completedAt >= mine.completedAt {
                var log = log
                log.ref = mine.ref
                applyWatchCorrection(log)
            }
            let kept = Set(pairs.map(\.1.ref))
            for log in session.logs where !kept.contains(log.ref) && log.importedFromWatch == true
                && log.phoneEditedAt == nil && log.completedAt <= (end ?? clock.now) {
                deleteDoneSet(log.ref)
            }
            finish(watchEnd: end)
            if isFinished, let level = item.effort.flatMap(EffortLevel.init(rawValue:)) { takeWatchEffort(level) }
            return isFinished
        case .discarded:
            // Solo se descarta en el reloj lo que el reloj llevaba solo; una sesión abierta en el iPhone se queda.
            return false
        }
    }

    /// «Usamos tu cambio del iPhone · 80 en el reloj» (o «… del reloj · 75 en el iPhone»), un rato después del choque.
    var watchMergeLine: String? {
        // `now` (lo que avanza cada segundo) hace que la línea se vaya sola; el reloj de la sesión, que no espere al tic.
        guard let notice = watchMerge, notice.isVisible(at: max(now, clock.now)) else { return nil }
        return Self.watchMergeLine(notice)
    }

    static func watchMergeLine(_ notice: WatchMerge.Notice, unit: MassUnit = WeightDisplay.unit) -> String {
        let weight = MassText.number(notice.other.weight, unit: unit)
        let value = switch (notice.weightDiffers, notice.repsDiffer) {
        case (true, false): weight
        case (false, true): String(localized: "\(notice.other.reps) reps")
        default: String(localized: "\(weight) × \(notice.other.reps)")
        }
        return switch notice.kept {
        case .phone: String(localized: "Usamos tu cambio del iPhone · \(value) en el reloj",
                            comment: "GN2: el reloj y el iPhone cambiaron la misma serie sin conexión; ganó el iPhone")
        case .watch: String(localized: "Usamos tu cambio del reloj · \(value) en el iPhone",
                            comment: "GN2: el reloj y el iPhone cambiaron la misma serie sin conexión; ganó el reloj")
        }
    }

    /// Cuándo termina el descanso en el reloj: el temporizador; con pulso, el máximo (o el tiempo de respaldo sin pulso,
    /// como la Live Activity). Manual: sin fin. El iPhone cierra el descanso por pulso antes y se lo dice al reloj.
    private func watchRestEnd(_ run: RestRun) -> Date? {
        switch run.plan {
        case .timer(let seconds, _):
            return run.startedAt.addingTimeInterval(TimeInterval(seconds))
        case .heartRate(_, _, let maximum, let fallback, _):
            let hasPulse = heartRate.heartRate(at: restNow, restStartedAt: run.startedAt) != nil
            return run.startedAt.addingTimeInterval(TimeInterval(hasPulse ? maximum : fallback))
        case .open, .none:
            return nil
        }
    }
}

/// Una sola lectura por envío, compartida por todas las rutinas. La nota depende de la rutina.
@MainActor
final class WatchExerciseCards {
    let history: TrainingHistory
    private let catalog: [CatalogEntry]
    private let gym: GymSetup
    private var available: Set<LoadKind> { gym.availableLoads }
    private let index: ExerciseHistoryIndex
    private let now: Date
    private var cards: [String: WatchExerciseDetail] = [:]
    private struct SwapKey: Hashable { var exercise: String, today: Set<String> }
    private var swaps: [SwapKey: [WatchSwap]] = [:]
    private var unit = WeightDisplay.unit

    /// Acotar también en bytes los textos editables, sin partir un carácter compuesto.
    static func clipped(_ text: String, bytes: Int) -> String {
        var result = ""
        var remaining = bytes
        for character in text {
            remaining -= String(character).utf8.count
            guard remaining >= 0 else { break }
            result.append(character)
        }
        return result
    }

    init(context: ModelContext, history: TrainingHistory, now: Date) {
        self.now = now
        self.history = history
        index = ExerciseHistoryIndex(workouts: history.workouts)
        catalog = SessionStore.catalog(in: context, history: history)
        gym = GymStore.setup(in: context)
    }

    /// `today`: los ejercicios de esa sesión o rutina. No se proponen para cambiar: ya se hacen hoy.
    func card(_ exercise: Exercise, note: String?, today: Set<String>, withFigure: Bool = false) -> WatchExerciseDetail {
        let key = exercise.key
        if unit != WeightDisplay.unit {
            cards.removeAll()
            swaps.removeAll()
            unit = WeightDisplay.unit
        }
        var result: WatchExerciseDetail
        if let cached = cards[key] {
            result = cached
        } else {
            var data = FichaData(exercise: exercise, index: index, now: now)
            data.showLoadUnit = true
            let last = data.lastValue
            let best = data.recordValue
            let rows = data.historyRows.filter { !$0.summary.isEmpty }.prefix(4).map {
                FichaData.shortDate($0.date) + " · " + ($0.summary.count > 64 ? String($0.summary.prefix(63)) + "…" : $0.summary)
            }
            result = WatchExerciseDetail(
                technique: data.guide?.steps.map { String(localized: $0) } ?? [],
                muscle: exercise.muscle.localizedName,
                equipment: Self.clipped(exercise.localizedEquipment.isEmpty ? exercise.loadKind.libraryName : exercise.localizedEquipment, bytes: 96),
                last: last, best: best, note: nil, hasVideo: !ExerciseVideos.curated(key).isEmpty,
                history: rows, figurePNG: withFigure ? thumbnail(exercise) : nil,
                oneRepMax: exercise.measure.isTimed ? nil : data.oneRepMax.map { MassText.whole($0) },
                change30Days: exercise.measure.isTimed ? nil : data.monthChange.map { HoyStrengthCard.percent($0, zero: true) })
            result.lastIsRecord = data.lastIsRecord
            // DISCOS-A: con barra, el reloj arma los discos por lado (el peso son los discos, sin la barra).
            if exercise.loadKind == .barbell, !exercise.isBodyweight, !exercise.measure.isTimed {
                result.plates = gym.plates
                result.plateUnit = gym.unit
            }
            cards[key] = result
        }
        result.note = (note ?? exercise.note).map { Self.clipped($0, bytes: 240) }
        // CAMBIAR-A: listos para cambiarse desde el reloj; un reloj de antes solo lee sus nombres.
        let options = swaps(for: key, today: today)
        result.swaps = options
        result.alternatives = options.map(\.name)
        return result
    }

    private func swaps(for key: String, today: Set<String>) -> [WatchSwap] {
        let cacheKey = SwapKey(exercise: key, today: today)
        if let cached = swaps[cacheKey] { return cached }
        let options = FichaData.replacements(for: key, catalog: catalog, available: available, excluding: today).prefix(3).map { option in
            WatchSwap(key: option.key, name: Self.clipped(option.name, bytes: 96), weight: option.suggestion.weight,
                      reps: option.suggestion.reps, isBodyweight: option.isBodyweight ? true : nil,
                      last: catalog.first { $0.key == option.key }?.lastTop.map(WatchLoad.init))
        }
        swaps[cacheKey] = options
        return options
    }

    /// La miniatura solo viaja con la serie actual. El plan de todas las rutinas debe caber en WatchConnectivity.
    private func thumbnail(_ exercise: Exercise) -> Data? {
        guard let art = exercise.artwork,
              let image = UIImage(named: art.assetName(.start, .open), in: art.bundle, compatibleWith: nil) else { return nil }
        let edge: CGFloat = 48
        let scale = edge / max(image.size.height, image.size.width)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let png = UIGraphicsImageRenderer(size: size, format: format).pngData { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return png.count <= 4096 ? png : nil
    }
}

// MARK: - La rutina que baja al reloj

/// Arma lo que baja al reloj: la rutina de hoy y la siguiente, planeadas como al tocar "Empezar" (progresión, calentamiento
/// sugerido y descanso), para que el reloj pueda entrenar sin iPhone.
@MainActor
enum WatchPlanBuilder {
    enum PayloadError: Error { case todayTooLarge }

    /// Si el contexto crece demasiado, la ficha es opcional. Conservar siempre las series y los pesos.
    static func payload(plan: WatchPlan, catalog: WatchRoutineCatalog, budget: Int = 60_000) throws -> (plan: Data, catalog: Data?) {
        var plan = plan
        var catalog = catalog
        var main = try plan.encoded()
        var extra = try? catalog.compressed()
        if main.count + (extra?.count ?? 0) > budget {
            for i in catalog.routines.indices { catalog.routines[i].exerciseDetails = nil }
            extra = try? catalog.compressed()
        }
        if main.count + (extra?.count ?? 0) > budget {
            plan.next?.exerciseDetails = nil
            main = try plan.encoded()
        }
        if main.count + (extra?.count ?? 0) > budget {
            plan.today?.exerciseDetails = nil
            main = try plan.encoded()
        }
        if main.count + (extra?.count ?? 0) > budget { extra = nil }
        if main.count > budget {
            plan.next = nil
            main = try plan.encoded()
        }
        guard main.count <= budget else { throw PayloadError.todayTooLarge }
        return (main, extra)
    }

    /// Cuántos días hacia adelante se busca la siguiente rutina.
    static let lookahead = 7

    static func plan(context: ModelContext, now: Date, cards shared: WatchExerciseCards? = nil) -> WatchPlan {
        let calendar = WeekPlan.calendar
        let today = calendar.startOfDay(for: now)
        let cards = shared ?? WatchExerciseCards(context: context, history: TrainingHistory(context: context, before: now), now: now)
        // Lo mismo que dice Hoy: con el programa y los días movidos.
        let week = HoyData.load(in: context, now: now)
        let todayRoutine = week.routine(week.days[week.todayIndex].routineKey)
            .map { planned($0, day: today, context: context, now: now, cards: cards) }
        var next: WatchPlannedRoutine?
        let limit = calendar.date(byAdding: .day, value: lookahead, to: today) ?? today
        search: for offset in 0...1 {
            for day in (offset == 0 ? week : HoyData.load(in: context, now: now, weekOffset: offset)).days
            where day.kind == .planned && day.date > today && day.date <= limit {
                guard let routine = week.routine(day.routineKey) else { continue }
                next = planned(routine, day: calendar.startOfDay(for: day.date), context: context, now: now, cards: cards)
                break search
            }
        }
        return WatchPlan(createdAt: now, unit: WeightDisplay.unit, today: todayRoutine, next: next, options: .stored(),
                         timeZoneID: calendar.timeZone.identifier)
    }

    /// Todas tus rutinas, en el orden de Rutinas y programas, planeadas para hoy (progresión, calentamiento y los pesos de
    /// la vez pasada): en el reloj eliges cualquiera, con o sin iPhone. Las que no tienen ejercicios no van.
    static func catalog(context: ModelContext, now: Date, cards shared: WatchExerciseCards? = nil) -> WatchRoutineCatalog {
        let routines = (try? context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        let today = WeekPlan.calendar.startOfDay(for: now)
        let cards = shared ?? WatchExerciseCards(context: context, history: TrainingHistory(context: context, before: now), now: now)
        let planned = routines.filter { !($0.items ?? []).isEmpty }.map { planned($0, day: today, context: context, now: now, cards: cards) }
        return WatchRoutineCatalog(createdAt: now, routines: planned)
    }

    /// Los ejercicios sin peso planeado que sí lo piden (los de tu peso, no): en el reloj hay que elegirlo antes de marcar.
    static func weightless(_ exercises: [SessionExercise], info: [String: ExerciseInfo], chosen: String? = nil) -> Set<String>? {
        let keys = exercises.filter { exercise in
            exercise.exerciseID != chosen && info[exercise.exerciseID]?.isBodyweight != true
                && exercise.sets.contains { $0.kind.isWorking && !$0.kind.isTimed && $0.weight <= 0 }
        }.map(\.exerciseID)
        return keys.isEmpty ? nil : Set(keys)
    }

    /// Una rutina lista para empezar en el reloj (la misma que arma `SessionModel(routine:)`, sin historial de récords).
    static func planned(_ routine: Routine, day: Date, context: ModelContext, now: Date,
                        cards shared: WatchExerciseCards? = nil) -> WatchPlannedRoutine {
        let cards = shared ?? WatchExerciseCards(context: context, history: TrainingHistory(context: context, before: now), now: now)
        let history = cards.history
        let plan = Planner.plan(for: routine, history: history, now: max(day, now))
        let prefs = Preferences.current(in: context)
        let preferences = RestPreferences.session(prefs.restSetting, info: plan.info)
        var session = WorkoutSession(routineID: routine.key, routineName: routine.localizedName, exercises: plan.exercises,
                                     restPreferences: preferences, startedAt: day)
        if prefs.suggestedWarmup { SessionModel.addSuggestedWarmups(&session, info: plan.info) } else { session.setWarmupsSkipped(true) }
        var result = WatchPlannedRoutine(key: routine.key, name: routine.localizedName, trainingType: routine.trainingType.rawValue,
                                   day: day, session: session,
                                   lastTimes: plan.info.compactMapValues { $0.lastTime.map(WatchLoad.init) })
        var details: [String: WatchExerciseDetail] = [:]
        var names: [String: WatchLocalizedName] = [:]
        let today = Set(routine.sortedItems.compactMap { $0.exercise?.key })
        for item in routine.sortedItems {
            guard let exercise = item.exercise, details[exercise.key] == nil else { continue }
            details[exercise.key] = cards.card(exercise, note: plan.info[exercise.key]?.note, today: today)
            names[exercise.key] = WatchLocalizedName(spanish: exercise.name, english: exercise.nameEN)
        }
        result.exerciseDetails = details
        result.weightless = weightless(session.exercises, info: plan.info)
        result.names = WatchWorkoutNames(routine: WatchLocalizedName(spanish: routine.name, english: routine.nameEN), exercises: names)
        return result
    }
}

// MARK: - Lo que el reloj hizo sin iPhone

/// Aplica la cola del reloj (`WatchOfflineItem`) al historial, **sin duplicar**:
/// - El entrenamiento es el que empezó a la misma hora con la misma rutina; si no está, se crea.
/// - Una serie es la de su lugar (`SetRef`) en ese entrenamiento: si ya llegó, se actualiza (una corrección o un reenvío)
///   y no se agrega otra.
/// - El fin solo cierra un entrenamiento abierto; si llega dos veces, no hace nada.
/// El entrenamiento de Salud lo guarda el reloj (el iPhone no guarda otro).
@MainActor
enum WatchOfflineImporter {
    enum Outcome: Hashable {
        case inserted, updated, unchanged, finished, discarded, failed
    }

    @discardableResult
    static func apply(_ item: WatchOfflineItem, context: ModelContext) -> Outcome {
        do {
            let outcome = try stage(item, context: context)
            return context.saveOrReport() ? outcome : .failed
        } catch {
            SaveProblems.current.report(error, target: nil, origin: #function)
            return .failed
        }
    }

    /// Una repetición puede completar una referencia si el catálogo terminó de sincronizar después.
    /// Nunca cambia una relación existente por otra (incluidos los ejercicios propios).
    private static func update(_ set: WorkoutSet, from log: SetLog, exercise: Exercise?) throws -> Outcome {
        let linksExercise = set.exercise == nil && exercise != nil
        if linksExercise { set.exercise = exercise }
        guard set.weight != log.performance.weight || set.reps != log.performance.reps || set.repSource != log.source
                || set.seconds != log.seconds || set.side != log.side || set.dropSegments != log.dropSegments
                || set.rpe != log.rpe || set.kind != log.kind || set.completedAt != log.completedAt else { return linksExercise ? .updated : .unchanged }
        set.dropSegmentsData = log.dropSegments.isEmpty ? nil : try JSONEncoder().encode(log.dropSegments)
        set.weight = log.performance.weight
        set.reps = log.performance.reps
        set.seconds = log.seconds
        set.sideRaw = log.side.rawValue
        set.kindRaw = log.kind.rawValue
        set.rpe = log.rpe
        set.repSourceRaw = log.source.rawValue
        set.completedAt = log.completedAt
        return .updated
    }

    private static func stage(_ item: WatchOfflineItem, context: ModelContext) throws -> Outcome {
        if case .discarded = item.kind { return try discard(item, context: context) }
        // Un cierre puede llegar antes que las series. Lee todo lo necesario antes de crear el entrenamiento.
        let encoded: Data?
        let exercises: [String: Exercise]
        switch item.kind {
        case .finished(let session):
            // Sin ninguna serie no hay entrenamiento que guardar: no se crea uno vacío.
            if session.logs.isEmpty, try existing(item, context: context) == nil { return .unchanged }
            encoded = try JSONEncoder().encode(session)
            let rows = try context.fetch(FetchDescriptor<Exercise>())
            exercises = Dictionary(rows.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        case .set(let log, _):
            encoded = nil
            let key = log.exerciseID
            if let row = try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first {
                exercises = [key: row]
            } else { exercises = [:] }
        default:
            encoded = nil
            exercises = [:]
        }
        let workout = try workout(for: item, context: context)
        let outcome: Outcome
        switch item.kind {
        case .set(let sent, let target):
            // Ya se terminó y guardó en el iPhone: lo que falte entra también a la sesión guardada; una corrección del reloj se
            // aplica con la misma regla que en vivo, y no pisa lo que corregiste después en el iPhone.
            var log = sent
            var saved = workout.endedAt == nil ? nil : workout.session
            if var session = saved {
                // Con el mismo lugar que tendría en la sesión abierta: si el iPhone cambió ese ejercicio, no cae encima de otro.
                if let plan = item.plan { session.adoptPlan(plan) }
                let name = item.plan?.first { $0.exerciseID == sent.exerciseID }?.name ?? exercises[sent.exerciseID]?.localizedName
                log = session.makeRoom(for: sent, name: name ?? sent.exerciseID)
                saved = session
            }
            if let existing = (workout.sets ?? []).first(where: { $0.slot == log.ref.slot && $0.setIndex == log.ref.index }) {
                if var session = saved {
                    if let mine = session.log(log.ref), mine.exerciseID == log.exerciseID,
                       WatchMerge.decide(phone: mine, phoneChangedAt: mine.phoneEditedAt, watch: log, watchChangedAt: item.issuedAt,
                                         baseline: item.baseline, now: .now).appliesWatch,
                       mine.phoneEditedAt.map({ $0 <= (item.issuedAt ?? log.completedAt) }) ?? true {
                        outcome = try update(existing, from: log, exercise: exercises[log.exerciseID])
                        if outcome == .updated {
                            session.replaceLateLog(log)
                            workout.sessionData = try JSONEncoder().encode(session)
                        }
                        break
                    }
                    let links = existing.exercise == nil && exercises[log.exerciseID] != nil
                    if links { existing.exercise = exercises[log.exerciseID] }
                    outcome = links ? .updated : .unchanged
                    break
                }
                outcome = try update(existing, from: log, exercise: exercises[log.exerciseID])
            } else {
                let order = (workout.sets ?? []).map(\.order).max().map { $0 + 1 } ?? 0
                let set = WorkoutSet(order: order, exercise: exercises[log.exerciseID], log: log, target: target)
                context.insert(set)
                set.workout = workout
                if var session = saved, session.addLateLog(log) { workout.sessionData = try JSONEncoder().encode(session) }
                outcome = .inserted
            }
        case .removed(let sent):
            // "Deshacer" en el reloj: la serie ya mandada se quita. Esa: en su lugar puede haber otro ejercicio.
            var ref = sent
            if item.removedLog != nil, workout.endedAt != nil, let session = workout.session {
                guard let mine = item.undoneLog(in: session) else {
                    outcome = .unchanged
                    break
                }
                ref = mine.ref
            }
            let gone = (workout.sets ?? []).filter { set in
                set.slot == ref.slot && set.setIndex == ref.index
                    && (item.removedLog == nil || set.exercise == nil || set.exercise?.key == item.removedLog?.exerciseID)
                    && (item.removedLog == nil || set.completedAt <= (item.issuedAt ?? .distantFuture))
            }
            if workout.endedAt != nil, var session = workout.session, let mine = session.log(ref) {
                // Corregida después en el iPhone: se queda.
                if let edited = mine.phoneEditedAt, edited > (item.issuedAt ?? .distantPast) {
                    outcome = .unchanged
                    break
                }
                session.removeLog(ref)
                workout.sessionData = try JSONEncoder().encode(session)
            }
            gone.forEach(context.delete)
            outcome = gone.isEmpty ? .unchanged : .updated
        case .discarded:
            outcome = .unchanged
        case .finished(let session):
            // Si al abrir la app se cerró «antes» (sin su sesión), el fin del reloj igual se aplica con su hora.
            if workout.endedAt != nil, workout.sessionData != nil {
                outcome = .unchanged
            } else {
                // Lo que se deshizo y no alcanzó a llegar como `removed` tampoco se queda.
                let kept = Set(session.logs.map(\.ref))
                for set in workout.sets ?? [] where !kept.contains(SetRef(slot: set.slot, index: set.setIndex)) {
                    context.delete(set)
                }
                // El cierre trae la última corrección, aun si su mensaje individual no llegó.
                let received = workout.sets ?? []
                for (index, log) in session.logs.enumerated() {
                    if let found = received.first(where: { $0.slot == log.ref.slot && $0.setIndex == log.ref.index }) {
                        found.order = index
                        if found.completedAt <= (item.issuedAt ?? session.endedAt ?? log.completedAt) {
                            _ = try update(found, from: log, exercise: exercises[log.exerciseID])
                        }
                    } else {
                        let set = WorkoutSet(order: index, exercise: exercises[log.exerciseID], log: log, target: session.spec(log.ref))
                        context.insert(set)
                        set.workout = workout
                    }
                }
                workout.sessionData = encoded
                workout.endedAt = session.endedAt ?? .now
                workout.endedEarly = session.endedEarly
                if workout.programTag != nil, let endedAt = workout.endedAt { _ = ProgramStore.closeCycles(context: context, now: endedAt) }
                outcome = .finished
            }
            // El esfuerzo se elige en el final del reloj, después de mandar el cierre: llega en un segundo aviso.
            if workout.effort == nil, let level = item.effort.flatMap(EffortLevel.init(rawValue:)) { workout.effort = level }
        }
        return outcome
    }

    /// «Descartar» en el reloj sin iPhone: lo que ya había llegado de ese entrenamiento se quita del historial.
    private static func discard(_ item: WatchOfflineItem, context: ModelContext) throws -> Outcome {
        let start = item.workoutStart, key = item.routineKey
        let found = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start && $0.routineKey == key }))
        found.forEach(context.delete)
        return found.isEmpty ? .unchanged : .discarded
    }

    /// La sesión que el reloj llevaba solo, en el historial (sus series y su sesión, sin terminar) para retomarla como
    /// sesión abierta del iPhone. Lo que ya había llegado de la cola no se duplica.
    static func adopt(_ offline: OfflineWorkout, context: ModelContext) throws -> Workout {
        var imported = offline.session
        imported.markWatchImport()
        imported.openRest = offline.openRest
        let encoded = try JSONEncoder().encode(imported)
        for log in offline.session.logs {
            guard var item = offline.item(for: log.ref) else { continue }
            // Con la hora del iPhone no se marca el orden (se usa la del reloj).
            item.issuedAt = nil
            _ = try stage(item, context: context)
        }
        let record = try workout(start: offline.startedAt, key: offline.routineKey, name: offline.routineName,
                             type: offline.trainingType, unit: offline.unit, context: context)
        record.sessionData = encoded
        record.endedAt = nil
        try context.save()
        return record
    }

    /// Cuándo terminó en el iPhone ese entrenamiento. Nil si sigue abierto, si se descartó o si nunca llegó.
    static func endedAt(_ id: WatchWorkoutID, context: ModelContext) -> Date? {
        let start = id.startedAt
        let key = id.routineKey
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start && $0.routineKey == key })
        guard let found = try? context.fetch(descriptor).first, found.sessionData != nil else { return nil }
        return found.endedAt
    }

    /// El iPhone ya cerró ese entrenamiento y sigue en el historial. Un cierre del reloj ya no lo cambia: sus series llegan cada una.
    static func alreadyClosed(_ item: WatchOfflineItem, context: ModelContext) -> Bool {
        endedAt(WatchWorkoutID(startedAt: item.workoutStart, routineKey: item.routineKey), context: context) != nil
    }

    private static func existing(_ item: WatchOfflineItem, context: ModelContext) throws -> Workout? {
        let start = item.workoutStart, key = item.routineKey
        return try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start && $0.routineKey == key })).first
    }

    private static func workout(for item: WatchOfflineItem, context: ModelContext) throws -> Workout {
        try workout(start: item.workoutStart, key: item.routineKey, name: item.routineName, type: item.trainingType, unit: item.unit,
                context: context)
    }

    private static func workout(start: Date, key: String, name: String, type: String, unit: WeightUnit,
                                context: ModelContext) throws -> Workout {
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start && $0.routineKey == key })
        if let found = try context.fetch(descriptor).first { return found }
        let routine = try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first
        let workout = Workout(startedAt: start, routineName: name, routineKey: key,
                              type: TrainingType(rawValue: type) ?? .empuje)
        workout.weightUnitRaw = unit.rawValue
        context.insert(workout)
        if let routine {
            ProgramStore.tag(workout, routine: routine, context: context, now: start)
        }
        return workout
    }
}

// MARK: - El orden de la cola

/// Lo que llega de la cola del reloj puede llegar en desorden: al volver, el reloj reenvía lo que el sistema ya no tenía
/// pendiente y eso llega **después** de lo más nuevo. Cada elemento trae cuándo lo hizo el reloj (`issuedAt`): por cada
/// serie se recuerda lo último aplicado y lo más viejo se ignora. Se guarda (sobrevive a reiniciar el iPhone) y se olvida
/// lo de entrenamientos de hace más de una semana.
@MainActor
final class WatchItemOrder {
    static let key = "cenit.reloj.ordenDeLaCola"
    static let memory: TimeInterval = 7 * 86_400

    /// El cierre del reloj llegó cuando el iPhone ya había cerrado. Termina en «|cierre» para no olvidarse antes que él.
    private static let phoneClosed = "|ya cerrado|cierre"

    private let defaults: UserDefaults?
    private var latest: [String: Date]

    init(defaults: UserDefaults?) {
        self.defaults = defaults
        if let data = defaults?.data(forKey: Self.key), let saved = try? JSONDecoder().decode([String: Date].self, from: data) {
            latest = saved
        } else {
            latest = [:]
        }
    }

    /// El acuse solo sale tras guardar. Si ya se guardó, un acuse perdido se puede repetir
    /// sin volver a editar el historial ni reactivar una sesión descartada.
    func persistedFinish(_ item: WatchOfflineItem, context: ModelContext) -> Bool {
        guard case .finished(let snapshot) = item.kind,
              latest[key(item) + "|descartado"] == nil else { return false }
        // Tras purgar los recibos, el cierre conserva su fecha de emisión.
        let issued = item.issuedAt ?? snapshot.endedAt
        guard latest["recibido|" + item.id.uuidString] != nil ||
              (issued != nil && latest[key(item) + "|cierre"] == issued) else { return false }
        let id = WatchWorkoutID(startedAt: item.workoutStart, routineKey: item.routineKey)
        return WatchOfflineImporter.endedAt(id, context: context) != nil
    }

    /// `closedHere`: el iPhone ya había cerrado ese entrenamiento y ahí sigue (`alreadyClosed`). Entonces las series de antes del
    /// cierre del reloj que vienen en camino todavía entran. Si se borró, no: una serie suelta no lo revive.
    func receive(_ item: WatchOfflineItem, now: Date = .now, closedHere: Bool = false, persist: () -> Bool) -> Bool {
        let receipt = "recibido|" + item.id.uuidString
        guard latest[receipt] == nil, shouldApply(item, closedHere: closedHere) else { return true }
        guard persist() else { return false }
        latest[receipt] = now
        if case .finished = item.kind, closedHere, latest[key(item) + "|cierre"] == nil { latest[key(item) + Self.phoneClosed] = now }
        remember(item, now: now)
        return true
    }

    func accept(_ item: WatchOfflineItem, now: Date = .now) -> Bool {
        guard shouldApply(item) else { return false }
        remember(item, now: now)
        return true
    }

    private func key(_ item: WatchOfflineItem) -> String {
        "\(item.workoutStart.timeIntervalSinceReferenceDate)|\(item.routineKey)"
    }

    private func shouldApply(_ item: WatchOfflineItem, closedHere: Bool = false) -> Bool {
        let workout = key(item)
        if latest[workout + "|descartado"] != nil { return false }
        if case .discarded = item.kind { return true }
        if let closed = latest[workout + "|cierre"] {
            // Un cierre reenviado tras purgar su recibo tampoco debe recrear un entrenamiento borrado.
            if case .finished(let snapshot) = item.kind {
                return (item.issuedAt ?? snapshot.endedAt ?? .distantPast) > closed
            }
            if (item.issuedAt ?? .distantPast) <= closed, !closedHere || latest[workout + Self.phoneClosed] == nil { return false }
        }
        guard let ref = item.ref else { return true }
        guard let issued = item.issuedAt else { return true }
        guard let seen = latest[workout + "|\(ref.slot)|\(ref.index)"] else { return true }
        return issued >= seen
    }

    private func remember(_ item: WatchOfflineItem, now: Date) {
        let workout = key(item)
        if case .discarded = item.kind {
            latest[workout + "|descartado"] = now
        } else if case .finished(let snapshot) = item.kind {
            let issued = item.issuedAt ?? snapshot.endedAt ?? now
            let field = workout + "|cierre"
            latest[field] = max(latest[field] ?? issued, issued)
            latest["visto|" + field] = now
        } else if let issued = item.issuedAt, let ref = item.ref {
            let field = workout + "|\(ref.slot)|\(ref.index)"
            latest[field] = issued
            latest["visto|" + field] = now
        }
        save(now: now)
    }

    private func save(now: Date) {
        let horizon = now.addingTimeInterval(-Self.memory)
        // La fecha de emisión decide el orden, la de recepción decide cuánto conservarlo.
        // Si el reloj estuvo dos semanas sin conexión, la protección empieza al recibir la corrección.
        latest = latest.filter { key, date in
            key.hasSuffix("|descartado") || key.hasSuffix("|cierre") || (latest["visto|" + key] ?? date) >= horizon
        }
        if let defaults, let data = try? JSONEncoder().encode(latest) { defaults.set(data, forKey: Self.key) }
    }
}
