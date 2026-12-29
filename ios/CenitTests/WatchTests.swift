import Testing
import Foundation
import SwiftData
import CenitCore
import CenitMotion
@testable import Cenit

/// Anota lo que la sesión le manda al reloj.
@MainActor
final class RecordingWatch: WatchSessionSink {
    var states: [WatchSessionState] = []
    var ended: [Bool] = []
    var endedWorkouts: [WatchWorkoutID] = []
    var endedAt: [Date?] = []
    func publish(_ state: WatchSessionState) { states.append(state) }
    func end(saved: Bool, workout: WatchWorkoutID, endedAt: Date?) {
        ended.append(saved)
        endedWorkouts.append(workout)
        self.endedAt.append(endedAt)
    }
}

@MainActor
@Suite("Apple Watch: series del reloj")
struct WatchReceiverTests {
    struct Harness {
        let context: ModelContext
        let clock: TestClock
        let model: SessionModel
        let sink: RecordingSink
        let watch: RecordingWatch
        let receiver: WatchSetReceiver
    }

    func harness() throws -> Harness {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        let sink = RecordingSink()
        model.activity = sink
        let watch = RecordingWatch()
        model.watch = watch
        let receiver = WatchSetReceiver(session: { model })
        return Harness(context: context, clock: clock, model: model, sink: sink, watch: watch, receiver: receiver)
    }

    /// Una serie del reloj que terminó hace `secondsAgo`.
    func report(for ref: SetRef?, reps: Int? = 9, repConfidence: Double? = 0.8, clock: TestClock,
                secondsAgo: TimeInterval = 4) -> WatchSetReport {
        let end = clock.now.addingTimeInterval(-secondsAgo)
        return WatchSetReport(ref: ref, start: end.addingTimeInterval(-30), end: end, estimatedReps: reps, confidence: 0.75,
                              repConfidence: repConfidence, mobility: .moving)
    }

    func storedSource(_ h: Harness, _ ref: SetRef) throws -> RepSource? {
        let sets = try h.context.fetch(FetchDescriptor<WorkoutSet>())
        // La de esta sesión (el historial sembrado tiene series de otras con el mismo lugar).
        return sets.first { $0.slot == ref.slot && $0.setIndex == ref.index && $0.workout?.endedAt == nil }?.repSource
    }

    @Test("El reloj marca la serie como el botón: origen del reloj, sus reps, el descanso desde que soltó la pesa")
    func logsLikeTheButton() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let updatesBefore = h.sink.updates.count
        let r = report(for: ref, clock: h.clock)
        #expect(h.receiver.handle(.setDetected(r)) == .logged(ref))
        let log = try #require(h.model.session.log(ref))
        #expect(log.source == .watchAutomatic)
        #expect(log.performance.reps == 9)
        #expect(log.completedAt == r.end)
        #expect(h.model.isResting)
        #expect(h.model.rest?.startedAt == r.end)
        #expect(h.model.undo != nil, "Sale el aviso con Deshacer, como con el botón")
        #expect(h.sink.updates.count > updatesBefore, "La Live Activity se entera")
        #expect(try storedSource(h, ref) == .watchAutomatic, "El origen queda guardado en WorkoutSet")
        #expect(h.watch.states.last?.isResting == true, "El reloj sabe que empezó el descanso")
    }

    @Test("Sin confianza en las reps, se registran las planeadas (y la persona corrige)")
    func unsureRepsUsePlanned() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let planned = h.model.draftReps
        h.receiver.handle(.setDetected(report(for: ref, reps: planned + 3, repConfidence: 0.3, clock: h.clock)))
        #expect(h.model.session.log(ref)?.performance.reps == planned)
        #expect(h.model.session.log(ref)?.source == .watchAutomatic)
    }

    @Test("El mismo aviso dos veces o de otra serie no marca nada")
    func ignoresDuplicatesAndStaleSets() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let r = report(for: ref, clock: h.clock)
        h.receiver.handle(.setDetected(r))
        let done = h.model.progress.done
        #expect(h.receiver.handle(.setDetected(r)) == .ignored)
        let stale = report(for: SetRef(slot: "no-existe", index: 0), clock: h.clock)
        #expect(h.receiver.handle(.setDetected(stale)) == .ignored)
        #expect(h.model.progress.done == done)
    }

    @Test("Si se descansaba y el reloj detecta otra serie, el descanso se cierra y se marca la que toca")
    func detectionDuringRestLogsTheNextSet() throws {
        let h = try harness()
        let first = try #require(h.model.current)
        h.receiver.handle(.setDetected(report(for: first, clock: h.clock)))
        #expect(h.model.isResting)
        h.clock.advance(90)
        let second = try #require(h.model.current)
        #expect(second != first)
        #expect(h.receiver.handle(.setDetected(report(for: second, clock: h.clock))) == .logged(second))
        #expect(h.model.session.log(second)?.source == .watchAutomatic)
        #expect(h.model.rest?.after == second)
    }

    @Test("Confirmar desde el reloj: queda confirmada y guardada")
    func confirmFromWatch() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let r = report(for: ref, clock: h.clock)
        h.receiver.handle(.setDetected(r))
        #expect(h.receiver.handle(.review(setID: r.id, review: .confirmed)) == .reviewed(ref))
        #expect(h.model.session.log(ref)?.source == .watchConfirmed)
        #expect(try storedSource(h, ref) == .watchConfirmed)
    }

    @Test("Corregir desde el reloj: cambia las reps y queda corregida")
    func correctFromWatch() throws {
        let h = try harness()
        let ref = try #require(h.model.current)
        let r = report(for: ref, clock: h.clock)
        h.receiver.handle(.setDetected(r))
        h.receiver.handle(.review(setID: r.id, review: .corrected(reps: 7)))
        #expect(h.model.session.log(ref)?.performance.reps == 7)
        #expect(h.model.session.log(ref)?.source == .watchCorrected)
        #expect(try storedSource(h, ref) == .watchCorrected)
    }

    @Test("En el iPhone, con la edición de serie hecha: guardar igual confirma, cambiar corrige, lo manual sigue manual")
    func editDoneSetReviews() throws {
        let h = try harness()
        let first = try #require(h.model.current)
        h.receiver.handle(.setDetected(report(for: first, clock: h.clock)))
        let log = try #require(h.model.session.log(first))
        h.model.editDoneSet(first, weight: log.performance.weight, reps: log.performance.reps, effort: nil)
        #expect(h.model.session.log(first)?.source == .watchConfirmed)
        h.model.editDoneSet(first, weight: log.performance.weight, reps: log.performance.reps - 1, effort: nil)
        #expect(h.model.session.log(first)?.source == .watchCorrected)

        h.model.endRest(ready: false)
        let second = try #require(h.model.current)
        h.model.primaryAction()
        let manual = try #require(h.model.session.log(second))
        #expect(manual.source == .manual)
        h.model.editDoneSet(second, weight: manual.performance.weight, reps: manual.performance.reps + 1, effort: nil)
        #expect(h.model.session.log(second)?.source == .manual)
    }

    @Test("El reloj recibe el estado; al guardar o descartar cierra su entrenamiento")
    func watchGetsStateAndEnd() throws {
        let h = try harness()
        let state = h.model.watchState
        #expect(state.current == h.model.current)
        #expect(state.exerciseKey == h.model.currentExercise?.exerciseID)
        #expect(state.mobility == WristMobility.guess(exerciseKey: state.exerciseKey ?? ""))
        #expect(!state.isFinished)
        // Con una serie hecha (sin ninguna, terminar es descartar).
        h.model.primaryAction()
        h.model.finish()
        #expect(h.watch.states.last?.isFinished == true)
        #expect(h.watch.states.last?.detects == false)
        h.model.save()
        #expect(h.watch.ended == [true])

        let other = try harness()
        other.model.discard()
        #expect(other.watch.ended == [false])
    }

    @Test("El reloj pide el estado o empieza solo")
    func stateRequests() throws {
        let h = try harness()
        var replies: [WatchMessage] = []
        h.receiver.reply = { replies.append($0) }
        #expect(h.receiver.handle(.stateRequested()) == .stateSent)
        #expect(h.receiver.handle(.startRequested()) == .stateSent, "Con sesión abierta no se abre otra")
        #expect(replies.count == 2)

        var started = false
        let empty = WatchSetReceiver(session: { nil }, startToday: { _ in started = true; return h.model })
        #expect(empty.handle(.startRequested()) == .started)
        #expect(started)
    }
}

@Suite("Apple Watch: pulso")
struct WatchHeartRateTests {
    struct Fixed: HeartRateSource {
        var value: Double?
        func heartRate(at date: Date, restStartedAt: Date?) -> Double? { value }
        func peak(restStartedAt: Date?) -> Double? { value }
    }

    @Test("Manda el pulso del reloj; sin lecturas recientes, Salud")
    func prefersWatch() {
        let pulses = WatchPulseBuffer()
        let source = WatchHeartRateSource(pulses: pulses, fallback: Fixed(value: 100))
        let now = canvasToday
        #expect(source.heartRate(at: now, restStartedAt: nil) == 100)
        pulses.append(bpm: 142, at: now.addingTimeInterval(-3))
        #expect(source.heartRate(at: now, restStartedAt: nil) == 142)
        #expect(source.heartRate(at: now.addingTimeInterval(30), restStartedAt: nil) == 100, "Vieja: vuelve a Salud")
        pulses.append(bpm: 160, at: now.addingTimeInterval(-20))
        #expect(source.peak(restStartedAt: now) == 160)
    }

    @Test("Sin sesión reflejada, el pulso que manda el reloj por WatchConnectivity llega al mismo búfer (14 dic 2026)")
    @MainActor
    func relayedPulseFillsBuffer() {
        let pulses = WatchPulseBuffer()
        let receiver = WatchSetReceiver(session: { nil })
        receiver.pulses = pulses
        let now = canvasToday
        #expect(receiver.handle(.heartRate(bpm: 131, at: now.addingTimeInterval(-2))) == .ignored)
        let source = WatchHeartRateSource(pulses: pulses, fallback: Fixed(value: nil))
        #expect(source.heartRate(at: now, restStartedAt: nil) == 131)
    }

    @Test("Con reloj, la fábrica elige el pulso del reloj; sin reloj, el de Salud")
    @MainActor
    func factoryPrefersWatch() {
        let store = FakeHealthStore()
        #expect(HealthServices.heartRate(store: store, watchAvailable: true, pulses: WatchPulseBuffer()) is WatchHeartRateSource)
        #expect(HealthServices.heartRate(store: store, watchAvailable: false, pulses: WatchPulseBuffer()) is HealthKitHeartRateSource)
    }
}

/// El iPhone decía «Tu reloj sigue solo» y podía despertar a Cénit en el reloj encima de la caminata.
@Suite("El reloj con el entrenamiento de otra app")
struct WatchTakenByAnotherAppTests {
    @Test("Si terminó el entrenamiento del reloj, dejó de medir; si solo se cortó, sigue solo")
    func tellsEndedFromLost() {
        #expect(WatchLink.linkAfterLosing(.ended) == .stopped)
        #expect(WatchLink.linkAfterLosing(.stopped) == .stopped)
        #expect(WatchLink.linkAfterLosing(.running) == .alone)
        #expect(WatchLink.linkAfterLosing(.paused) == .alone)
    }

    @Test("El aviso de que otra app lo tomó llega tarde: si el reloj ya volvió a medir, no cuenta")
    func lateNoticeDoesNotUndo() {
        let taken = Date.now
        #expect(WatchLink.isStillTaken(at: taken, attachedAt: nil))
        #expect(WatchLink.isStillTaken(at: taken, attachedAt: taken.addingTimeInterval(-600)))
        #expect(!WatchLink.isStillTaken(at: taken, attachedAt: taken.addingTimeInterval(60)))
    }

    @Test("Llega pulso de después del corte: el reloj ya mide y el aviso se quita")
    func pulseMeansItMeasures() throws {
        let taken = Date.now
        #expect(WatchLink.measuresAgain(since: taken.addingTimeInterval(5), takenAt: taken))
        #expect(!WatchLink.measuresAgain(since: taken.addingTimeInterval(-5), takenAt: taken), "Pulso de antes, que llegó tarde")
        #expect(!WatchLink.measuresAgain(since: taken, takenAt: nil))
        let id = WatchWorkoutID(startedAt: Date(timeIntervalSince1970: 1_800_000_000), routineKey: "x")
        let back = WatchMessage.healthBack(workout: id, at: Date(timeIntervalSince1970: 1_800_000_060))
        #expect(try WatchMessage.decode(back.encoded()) == back, "El aviso del reloj se entiende en el iPhone")
    }

    @Test("«Ya mide» quita el aviso solo si es de esta sesión y de después del corte; un corte atrasado no lo regresa")
    @MainActor func onlyAFreshNoticeClears() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.start(try pushRoutine(context), context: context)
        let model = try #require(app.session)
        let mine = model.watchWorkoutID, other = WatchWorkoutID(startedAt: mine.startedAt.addingTimeInterval(-3600), routineKey: mine.routineKey)
        let cut = Date.now
        let taken = WatchMessage.healthTaken(workout: mine, at: cut)
        func link(_ messages: [WatchMessage]) throws -> WatchLinkStatus {
            model.watchLink = .connected
            try WatchLink.shared.hear(messages, app: app)
            return model.watchLink
        }
        #expect(try link([taken]) == .stopped)
        #expect(try link([taken, .healthBack(workout: mine, at: cut.addingTimeInterval(-30))]) == .stopped, "Atrasado")
        #expect(try link([taken, .healthBack(workout: other, at: cut.addingTimeInterval(30))]) == .stopped, "De otra sesión")
        #expect(try link([taken, .healthBack(workout: mine, at: cut.addingTimeInterval(30))]) != .stopped)
        #expect(try link([.healthBack(workout: mine, at: cut.addingTimeInterval(30)), taken]) != .stopped, "El corte llegó después, pero es de antes")
    }

    @Test("El reloj pregunta por algo que descartaste aquí: se le dice que terminó, sin guardar")
    @MainActor func discardedIsAnswered() throws {
        let defaults = try #require(UserDefaults(suiteName: "descartados-\(UUID())"))
        let gone = WatchWorkoutID(startedAt: .now, routineKey: ""), other = WatchWorkoutID(startedAt: .now.addingTimeInterval(-900), routineKey: "")
        WatchDiscards.add(gone, in: defaults)
        var replies: [WatchMessage] = []
        let receiver = WatchSetReceiver(session: { nil }, startToday: { _ in nil }, reply: { replies.append($0) }, defaults: defaults)
        receiver.wasDiscarded = { WatchDiscards.contains($0, in: defaults) }
        #expect(receiver.handle(.stateRequested(other)) == .ignored)
        #expect(receiver.handle(.stateRequested(gone)) == .endSent)
        #expect(replies.count == 1)
        guard case .sessionEnded(saved: false, workout: gone, endedAt: nil)? = replies.first else { Issue.record("No cerró el descartado"); return }
        for n in 0..<12 { WatchDiscards.add(WatchWorkoutID(startedAt: .now.addingTimeInterval(Double(n)), routineKey: "x"), in: defaults) }
        #expect(!WatchDiscards.contains(gone, in: defaults), "Solo los últimos diez")
    }

    /// El sistema contesta en su propia cola. Un aviso escrito dentro de una clase de la pantalla, sin `@Sendable`, cerraba Cénit en el
    /// iPhone y en el reloj cuando un mensaje no llegaba.
    @Test("Un mensaje que no llega no cierra la app, ni en el iPhone ni en el reloj")
    func failedMessageDoesNotCrash() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        var sends = 0
        for folder in ["Cenit", "CenitWatch"] {
            let files = FileManager.default.enumerator(at: root.appending(path: folder), includingPropertiesForKeys: nil)
            while let file = files?.nextObject() as? URL {
                guard file.pathExtension == "swift" else { continue }
                let code = try String(contentsOf: file, encoding: .utf8)
                for call in code.components(separatedBy: ".sendMessageData(").dropFirst() {
                    sends += 1
                    let handlers = call.prefix(260)
                    #expect(handlers.contains("{ @Sendable"), "\(file.lastPathComponent)")
                    if handlers.contains("errorHandler: {") { #expect(handlers.contains("errorHandler: { @Sendable")) }
                }
            }
        }
        #expect(sends == 4)
    }

    /// Abrir Cénit en el reloj termina el entrenamiento de otra app. Solo puede pasar al empezar una sesión, al elegir «Empezar en el
    /// reloj» o al tocar «Volver a medir»; nunca al reconectar.
    @Test("El iPhone solo abre Cénit en el reloj cuando lo pides")
    func opensTheWatchOnlyWhenAsked() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(contentsOf: file.appending(path: "Cenit/Domain/WatchLink.swift"), encoding: .utf8)
        var function = ""
        var openers: [String] = []
        for line in code.split(separator: "\n") {
            if let name = line.firstMatch(of: /func (\w+)\(/) { function = String(name.1) }
            if line.contains(".startWatchApp(") { openers.append(function) }
        }
        #expect(openers == ["callWatch", "openWatchApp", "measureAgain"])
    }
}
