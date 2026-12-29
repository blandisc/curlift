import Foundation
import os
import HealthKit
import SwiftData
import WatchConnectivity
import CenitCore
import CenitMotion
import CenitTools

// MARK: - Pulso del reloj

/// Las lecturas de pulso que llegan del reloj por la sesión reflejada (`HKLiveWorkoutBuilder` del iPhone).
final class WatchPulseBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var samples: [HeartRateSample] = []

    func append(bpm: Double, at date: Date) {
        lock.withLock {
            samples.append(HeartRateSample(date: date, bpm: bpm))
            if samples.count > 4000 { samples.removeFirst(samples.count - 4000) }
        }
    }

    func latest(at date: Date, maxAge: TimeInterval) -> Double? {
        lock.withLock {
            guard let last = samples.last(where: { $0.date <= date }), date.timeIntervalSince(last.date) <= maxAge else { return nil }
            return last.bpm
        }
    }

    func max(from: Date, to: Date) -> Double? {
        lock.withLock { samples.filter { $0.date >= from && $0.date <= to }.map(\.bpm).max() }
    }

    func reset() { lock.withLock { samples.removeAll() } }
}

/// El pulso del Apple Watch en vivo: llega por la sesión de entrenamiento que abre el reloj y refleja en el
/// iPhone, cada pocos segundos y sin pasar por Salud. Si el reloj no manda nada reciente (no está, o se desconectó),
/// manda la fuente de respaldo (`HealthKitHeartRateSource`, las muestras de Salud), con la misma interfaz.
struct WatchHeartRateSource: HeartRateSource {
    /// Una lectura del reloj vale como "ahora" hasta 15 s (en un entrenamiento llega cada ~5 s).
    static let maxSampleAge: TimeInterval = 15

    let pulses: WatchPulseBuffer
    let fallback: any HeartRateSource

    func heartRate(at date: Date, restStartedAt: Date?) -> Double? {
        pulses.latest(at: date, maxAge: Self.maxSampleAge) ?? fallback.heartRate(at: date, restStartedAt: restStartedAt)
    }

    func peak(restStartedAt: Date?) -> Double? {
        guard let start = restStartedAt else { return nil }
        let watch = pulses.max(from: start.addingTimeInterval(-HealthKitHeartRateSource.peakLookback),
                               to: start.addingTimeInterval(HealthKitHeartRateSource.peakLookahead))
        return watch ?? fallback.peak(restStartedAt: restStartedAt)
    }

    var zones: HeartRateZones? { fallback.zones }
    func start(at date: Date) { fallback.start(at: date) }
    func stop() { fallback.stop() }
}

// MARK: - Receptor

/// Lo que llega del reloj, aplicado a la sesión abierta. Sin HealthKit ni red: se prueba solo.
@MainActor
final class WatchSetReceiver {
    enum Outcome: Hashable {
        /// Se marcó la serie (origen `watchAutomatic`).
        case logged(SetRef)
        /// Se confirmó o corrigió una serie del reloj.
        case reviewed(SetRef)
        /// Se abrió la rutina de hoy (el reloj empezó solo).
        case started
        /// Se le mandó el estado al reloj.
        case stateSent
        /// Un botón del reloj ("Hecha", "+30 s", "Saltar").
        case acted(WatchAction)
        /// El iPhone tomó como suya la sesión que el reloj llevaba solo.
        case adopted
        /// No se pudo abrir nada; el reloj sigue solo.
        case declined
        /// Esa sesión ya terminó en el iPhone; se le dijo al reloj.
        case endSent
        case ignored
    }

    /// Los botones de las pantallas del reloj, como los de la Live Activity.
    private func apply(_ action: WatchAction) -> Outcome {
        guard let model = session(), !model.isDiscarded else { return .ignored }
        // El Fin del reloj: «Guardar en Salud» con el esfuerzo de la corona, o «No guardar» una muy corta.
        switch action {
        case .save(let effort):
            guard model.isFinished else { return .ignored }
            if let level = effort.flatMap(EffortLevel.init(rawValue:)) { model.setSessionEffort(level) }
            model.save()
            return .acted(action)
        case .discard(let workout, let sentAt):
            // «Salir sin guardar» en el reloj, sin haber visto esta sesión: solo se tira si aquí tampoco hay nada hecho.
            guard model.isFinished || (sentAt != nil && !model.hasLoggedSets) else { return .ignored }
            if let workout, workout != model.watchState.workout { return .ignored }
            // Sin decir de cuál habla, tampoco una ya terminada que tiene series: pudo llegar mientras ves su Fin.
            if sentAt != nil, workout == nil, model.hasLoggedSets { return .ignored }
            if let sentAt, model.session.startedAt > sentAt { return .ignored }
            model.discard()
            return .acted(action)
        default:
            break
        }
        guard !model.isFinished else { return .ignored }
        // El mismo toque por los dos caminos (el primero dijo que falló, pero sí llegó) no agrega dos.
        if let id = action.tapID {
            guard !handledTaps.contains(id) else {
                reply(.state(model.watchState))
                return .stateSent
            }
            handledTaps = Array((handledTaps + [id]).suffix(32))
        }
        switch action {
        case .save, .discard:
            return .ignored
        case .openExerciseVideo(let key):
            // Un toque tardío no debe abrir otro ejercicio ni cerrar una hoja en edición.
            guard let ref = model.current, model.currentExercise?.exerciseID == key, model.destination == nil,
                  !ExerciseVideos.curated(key).isEmpty else { return .ignored }
            model.destination = .exerciseInfo(slot: ref.slot)
        case .addExercise(let key, _):
            // Libre: el ejercicio que eligió el reloj, tres series con su última carga.
            guard model.addExercise(key: key) != nil else { return .ignored }
            if model.isPaused { model.resume() }
        case .complete(let ref, let seconds, let holdsFinish):
            // Si el iPhone ya avanzó, no se marca otra serie.
            guard ref == nil || ref == model.current else { return .ignored }
            if model.isPaused { model.resume() }
            if model.isResting { model.endRest(ready: false) }
            let marked = model.current
            // La última serie espera a «¿Cuántas reps?» en el reloj: él manda el fin al cerrar la pregunta.
            model.complete(finishOnLast: holdsFinish != true)
            // Por tiempo, los segundos que de verdad duró en el reloj («Parar» antes), no los planeados.
            if let seconds, let marked { model.setSecondsFromWatch(marked, seconds: seconds) }
        case .extendRest(let seconds):
            guard model.isResting else { return .ignored }
            model.extendRest(by: seconds)
        case .skipRest:
            guard model.isResting else { return .ignored }
            model.endRest(ready: false)
        case .restControl(let request):
            guard model.owns(request.workout) else { return .ignored }
            guard model.acknowledgeRestRequest(request.id), let rest = model.rest,
                  request.matches(workout: model.watchWorkoutID, startedAt: rest.startedAt, nextSet: model.current),
                  !model.isPaused else {
                reply(.state(model.watchState))
                return .stateSent
            }
            switch request.change {
            case .adjust(let seconds):
                guard seconds == SessionModel.restStep && model.canExtendRest
                        || seconds == -SessionModel.restStep && model.canShortenRest else {
                    reply(.state(model.watchState))
                    return .stateSent
                }
                model.extendRest(by: seconds)
            case .skip:
                model.endRest(ready: false)
            }
        case .pause:
            model.pause()
        case .resume:
            model.resume()
        case .finish:
            if model.isPaused { model.resume() }
            model.finish()
        case .startExercise(let slot):
            if model.isPaused { model.resume() }
            model.start(from: slot)
        case .setWeight(let kilograms, let ref):
            // El iPhone ya va en otra serie (o cambió el ejercicio): ese peso no era para esta.
            guard ref == nil || ref == model.current else {
                reply(.state(model.watchState))
                return .stateSent
            }
            // En el descanso la serie actual ya es la siguiente: la corona prepara su peso.
            model.setWeightFromWatch(kilograms)
            model.publishActivity()
        case .adjust(let ref, let reps, let weight):
            guard model.adjustFromWatch(ref, reps: reps, weight: weight) else { return .ignored }
        case .replaceExercise(let slot, let key):
            guard model.replaceFromWatch(slot, with: key) else {
                reply(.state(model.watchState))
                return .stateSent
            }
            if model.isPaused { model.resume() }
        case .undo(_, let slot?):
            // Lo que se deshace es el salto: si aquí ya no se puede, no se quita una serie en su lugar.
            guard model.unskipFromWatch(slot) else {
                reply(.state(model.watchState))
                return .stateSent
            }
        case .undo(nil, nil) where model.undoesSkip:
            // Justo después de «Saltar ejercicio» en el reloj, «Deshacer» regresa el salto (como el aviso del iPhone).
            model.performUndo()
        case .undo(let ref, nil):
            // Solo la última: si el iPhone ya marcó otra después, no se deshace la equivocada.
            guard let last = model.session.logs.last?.ref, ref == nil || ref == last, model.session.inProgress == nil
            else { return .ignored }
            model.undoLast()
        case .addSet(let slot, _):
            model.addSet(to: slot)
        case .skipExercise(let slot):
            guard model.canSkipExercise(slot) else { return .ignored }
            if model.isPaused { model.resume() }
            model.skipWholeExercise(slot)
        }
        return .acted(action)
    }

    private var handledTaps: [UUID] = []

    /// La sesión abierta.
    var session: () -> SessionModel?
    /// Abre la rutina que enseñaba el reloj (o, sin ella, la de hoy) cuando el reloj empieza por su cuenta.
    var startToday: (_ routineKey: String?) -> SessionModel?
    /// Hoy → Empezar ya → Reloj despertó la app del reloj: cuando el reloj pida el estado sin sesión abierta, se abre la
    /// rutina de hoy como si hubiera empezado solo. Se consume una vez.
    var consumePendingStart: () -> Bool = { false }
    /// Toma como sesión abierta la que el reloj lleva solo (con lo que ya marcó).
    var adopt: (OfflineWorkout) -> SessionModel? = { _ in nil }
    /// Cuándo terminó en el iPhone ese entrenamiento (nil si no terminó o no está).
    var endedAt: (WatchWorkoutID) -> Date? = { _ in nil }
    var wasDiscarded: (WatchWorkoutID) -> Bool = { _ in false }
    /// Suelta la sesión que quedó en el Fin sin "Guardar" (lo terminado ya está guardado).
    var settleFinished: () -> Void = {}
    /// Suelta la sesión del iPhone que no tiene ninguna serie, sin avisarle al reloj (el reloj sigue con la suya).
    var dropEmpty: (SessionModel) -> Void = { _ in }
    /// Donde cae el pulso que manda el reloj sin sesión reflejada (`WatchLink.pulses`).
    var pulses: WatchPulseBuffer?
    /// Le contesta al reloj.
    var reply: (WatchMessage) -> Void

    /// Qué serie marcó cada aviso del reloj (para la revisión y para no marcar dos veces). m6: se guarda (si el iPhone se
    /// reinicia entre la serie y su revisión, la revisión igual cae) y no crece sin límite.
    private(set) var logged: [UUID: SetRef] = [:]
    private var loggedOrder: [UUID] = []
    private let defaults: UserDefaults?
    static let loggedKey = "cenit.reloj.seriesDelReloj"
    static let loggedLimit = 200

    init(session: @escaping () -> SessionModel?, startToday: @escaping (_ routineKey: String?) -> SessionModel? = { _ in nil },
         reply: @escaping (WatchMessage) -> Void = { _ in }, defaults: UserDefaults? = nil) {
        self.session = session
        self.startToday = startToday
        self.reply = reply
        self.defaults = defaults
        if let data = defaults?.data(forKey: Self.loggedKey),
           let saved = try? JSONDecoder().decode([Logged].self, from: data) {
            for entry in saved { logged[entry.id] = entry.ref; loggedOrder.append(entry.id) }
        }
    }

    private struct Logged: Codable {
        var id: UUID
        var ref: SetRef
    }

    private func remember(_ id: UUID, _ ref: SetRef) {
        logged[id] = ref
        loggedOrder.append(id)
        while loggedOrder.count > Self.loggedLimit { logged[loggedOrder.removeFirst()] = nil }
        guard let defaults else { return }
        let entries = loggedOrder.compactMap { id in logged[id].map { Logged(id: id, ref: $0) } }
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: Self.loggedKey) }
    }

    @discardableResult
    func handle(_ message: WatchMessage) -> Outcome {
        switch message {
        case .setDetected(let report):
            guard logged[report.id] == nil, let model = session(), let ref = model.completeFromWatch(report) else {
                watchLog.debug("Serie del reloj ignorada")
                return .ignored
            }
            remember(report.id, ref)
            return .logged(ref)
        case .review(let id, let review):
            guard let ref = logged[id], let model = session() else { return .ignored }
            model.reviewWatchSet(ref, review: review)
            return .reviewed(ref)
        case .startRequested(let request):
            return start(request)
        case .stateRequested(let workout):
            // Descartado aquí y el reloj no se había enterado: se cierra allá también.
            if let workout, session()?.owns(workout) != true, wasDiscarded(workout) {
                reply(.sessionEnded(saved: false, workout: workout, endedAt: nil))
                if session() == nil { return .endSent }
            }
            if let model = session() {
                // El reloj sigue una sesión que aquí ya terminó (y hay otra abierta): primero se le dice que terminó.
                if let workout, !model.owns(workout), let end = endedAt(workout) {
                    reply(.sessionEnded(saved: true, workout: workout, endedAt: end))
                }
                reply(.state(model.watchState))
                return .stateSent
            }
            if consumePendingStart(), let model = startToday(nil) {
                reply(.state(model.watchState))
                return .started
            }
            // «Guardar» no le llegó al reloj (estaba lejos): al reconectar se le dice, con la hora del Fin.
            if let workout, let end = endedAt(workout) {
                reply(.sessionEnded(saved: true, workout: workout, endedAt: end))
                return .endSent
            }
            return .ignored
        case .action(let action):
            return apply(action)
        case .healthResult(let result):
            // El reloj contestó lo que se le pidió en Salud.
            WatchHealthRequests.shared.receive(result, context: CenitAgents.container?.mainContext)
            return .ignored
        case .heartRate(let bpm, let date):
            // El pulso que manda el reloj sin sesión reflejada: el mismo búfer que llena la reflejada.
            pulses?.append(bpm: bpm, at: date)
            session()?.refreshPulseRest()
            return .ignored
        case .state, .sessionEnded, .startDeclined, .healthRequest, .healthTaken, .healthBack, .mirrorRequested:
            return .ignored
        }
    }

    /// El reloj empezó por su cuenta.
    private func start(_ request: WatchStartRequest?) -> Outcome {
        let watchWorkout = request?.workout
        if let id = watchWorkout?.workoutID {
            if let model = session(), model.owns(id) {
                reply(.state(model.watchState))
                return .stateSent
            }
            if wasDiscarded(id) {
                reply(.sessionEnded(saved: false, workout: id, endedAt: nil))
                return .endSent
            }
            if let end = endedAt(id) {
                reply(.sessionEnded(saved: true, workout: id, endedAt: end))
                return .endSent
            }
        }
        // La sesión de antes quedó en el Fin sin "Guardar": se guarda y se suelta antes de abrir otra.
        if let model = session(), model.isFinished || model.isDiscarded { settleFinished() }
        if let model = session() {
            guard watchWorkout != nil, !model.hasLoggedSets else {
                // El reloj mide otra sesión: el iPhone guarda la suya en Salud (no espera la del reloj).
                if watchWorkout != nil { model.watchRecords = false }
                reply(.state(model.watchState))
                return .stateSent
            }
            // El iPhone abrió una sesión vacía mientras el reloj ya entrenaba: se queda la del reloj.
            dropEmpty(model)
        }
        if let watchWorkout {
            guard let model = adopt(watchWorkout) else { return .ignored }
            reply(.state(model.watchState))
            return .adopted
        }
        guard let model = startToday(request?.routineKey) else {
            // Nada que abrir (un día de descanso): el reloj sigue solo con la rutina que enseñaba.
            reply(.startDeclined)
            return .declined
        }
        reply(.state(model.watchState))
        return .started
    }
}
