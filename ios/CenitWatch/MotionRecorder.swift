import Foundation
import os
import WatchConnectivity
import WatchKit
import CenitCore
import CenitMotion

let watchLog = Logger(subsystem: "com.cenit.app.watchkitapp", category: "Reloj")

/// Graba la sesión de movimiento para el dataset propio. Solo si «Grabar el movimiento» está encendido (iPhone: Ajustes →
/// Apple Watch; apagado de inicio). Guarda 50 muestras por segundo, con el mismo promedio que recibe el conteo en vivo
/// (lo grabado es lo que él ve; una rep dura de 1 a 6 s), una etiqueta por serie que vio el motor y todas las series del
/// entrenamiento como quedaron.
///
/// Escribe cada minuto en `MotionRecordingParts`: si la app se cierra, se pierde cuando mucho el último minuto. Al terminar (o al
/// abrir la app, si quedó a medias) `MotionOutbox` manda el archivo al iPhone hasta que él avise que lo guardó en
/// Documentos/Movimiento.
@MainActor
final class MotionRecorder {
    static let settingKey = "cenit.debug.grabarMovimiento"

    static let sessionsKey = "cenit.reloj.grabadas.sesiones"
    static let setsKey = "cenit.reloj.grabadas.series"

    static var isEnabled: Bool {
        get { WatchOptions.stored().recordsMotion }
        set { UserDefaults.standard.set(newValue, forKey: settingKey) }
    }

    /// Cuántas sesiones y series lleva grabadas este reloj.
    static var recordedSessions: Int { UserDefaults.standard.integer(forKey: sessionsKey) }
    static var recordedSets: Int { UserDefaults.standard.integer(forKey: setsKey) }

    static let sampleRate: Double = 50

    /// Lo de esta grabación, con las muestras que todavía no se escriben.
    private(set) var recording: MotionRecording? { didSet { if oldValue?.labels != recording?.labels { writer?.set(labels: recording?.labels ?? []) } } }
    private var labelBySet: [UUID: Int] = [:]
    /// Las series cuyo conteo no ha llegado (`counted`).
    private var counting: Set<UUID> = []
    /// Las grabaciones que terminaron con un conteo pendiente: se cierran cuando llega el último.
    private var closing: [(writer: Writer, labels: [MotionRecording.Label], bySet: [UUID: Int], counting: Set<UUID>)] = []
    private var writer: Writer?
    private var decimator = Decimator(factor: 1)
    private var clockOffset: TimeInterval = 0
    private var logs: [SetLog] = []
    private var planned: [SetRef: Int] = [:]
    private var answers: [SetRef: (at: Date, answer: MotionRecording.Answer, label: Int?)] = [:]
    private var taps: [SetRef: [MotionRecording.Tap]] = [:]
    private var running: (usesModel: Bool, profile: MotionProfile)?
    private(set) var sampleCount = 0
    private var lastSampleTime: TimeInterval?
    private let partsFolder: URL
    private let outputFolder: URL

    /// De 0 a 1. Nil si el reloj no la da (simulador). Las pruebas ponen la suya.
    var battery: () -> Double? = {
        let level = WKInterfaceDevice.current().batteryLevel
        return level < 0 ? nil : (Double(level) * 100).rounded() / 100
    }

    init(partsFolder: URL = WatchFiles.recordings, outputFolder: URL = .documentsDirectory) {
        self.partsFolder = partsFolder
        self.outputFolder = outputFolder
    }

    func begin(sensor: MotionRecording.Sensor, sampleRate: Double, clockOffset: TimeInterval) {
        // Dos comienzos sin final (se reabrió la sesión): la de antes se cierra, no se pierde.
        if recording != nil { finish() }
        guard Self.isEnabled else { return }
        let device = WKInterfaceDevice.current()
        device.isBatteryMonitoringEnabled = true
        let wrist = device.wristLocation == .left ? "izquierda" : "derecha"
        let crown = device.crownOrientation == .left ? "corona a la izquierda" : "corona a la derecha"
        decimator = Decimator(from: sampleRate, to: Self.sampleRate)
        recording = MotionRecording(sampleRate: sampleRate / Double(decimator.factor), sensor: sensor, device: "Apple Watch",
                                    systemVersion: ProcessInfo.processInfo.operatingSystemVersionString, wrist: "\(wrist), \(crown)")
        let info = Bundle.main.infoDictionary
        recording?.appVersion = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        recording?.marksAlone = WorkoutManager.autoDetect
        recording?.counterVersion = WorkoutManager.counter.version
        self.clockOffset = clockOffset
        labelBySet = [:]
        counting = []
        logs = []
        planned = [:]
        answers = [:]
        taps = [:]
        running = nil
        sampleCount = 0
        lastSampleTime = nil
        // Una sola sesión de WatchConnectivity en el reloj: la del conector (rutina y cola).
        WatchConnector.shared.activate()
    }

    var isRecording: Bool { recording != nil }

    /// El sensor se volvió a prender (tras una pausa): el promedio empieza limpio, igual que el del conteo, y quedan parejos.
    func sensorRestarted() {
        decimator = Decimator(factor: decimator.factor)
        running = nil
    }

    /// Qué detector va a recibir la tanda que sigue. Se llama antes de `append`; si empezó limpio, queda anotado.
    func willRun(usesModel: Bool, profile: MotionProfile) {
        guard var recording else { return }
        let before = running
        running = (usesModel, profile)
        let reason: MotionRecording.Reset.Reason
        if before == nil { reason = .sensor }
        else if before?.usesModel != usesModel { reason = .detector }
        else if !usesModel, before?.profile != profile { reason = .profile }
        else { return }
        let at = lastSampleTime.map { $0 - recording.timeOrigin } ?? 0
        recording.resets = (recording.resets ?? []) + [.init(at: at, reason: reason, usesModel: usesModel)]
        self.recording = recording
        writer?.set(resets: recording.resets ?? [])
    }

    func append(_ raw: [MotionSample]) {
        guard var recording else { return }
        let samples = raw.compactMap { decimator.push($0) }
        guard let first = samples.first, let last = samples.last else { return }
        if writer == nil {
            recording.timeOrigin = first.time
            recording.batteryStart = battery()
            writer = Writer(folder: partsFolder, recording: recording)
            if !recording.labels.isEmpty { writer?.set(labels: recording.labels) }
            if let resets = recording.resets { writer?.set(resets: resets) }
        }
        recording.columns.append(samples, origin: recording.timeOrigin)
        sampleCount += samples.count
        lastSampleTime = last.time
        if recording.duration - Double(recording.columns.t.first ?? 0) >= MotionRecordingParts.chunk {
            writer?.add(recording.columns)
            recording.columns = .init()
        }
        let start = recording.sets == nil
        self.recording = recording
        if start { writeSets() }
    }

    /// Las series del entrenamiento como van, marcadas aquí o en el iPhone. Se escriben solo si cambiaron.
    /// `planned`: las reps que tocaban en cada una.
    func sync(_ logs: [SetLog], planned: (SetRef) -> Int? = { _ in nil }) {
        guard recording != nil, logs != self.logs else { return }
        self.planned = Dictionary(logs.compactMap { log in planned(log.ref).map { (log.ref, $0) } }) { $1 }
        self.logs = logs
        writeSets()
    }

    /// «Hecha» en el reloj, antes de que el motor cierre lo que tenía abierto.
    func tapped(_ ref: SetRef, at date: Date) {
        guard let recording, let lastSampleTime else { return }
        let at = date.timeIntervalSinceReferenceDate - clockOffset - recording.timeOrigin
        taps[ref, default: []].append(.init(at: at, lastSample: lastSampleTime - recording.timeOrigin))
    }

    /// Cómo se cerró «¿Cuántas reps?» en esa serie, hecha a esa hora. Nil: la serie se quitó.
    func answered(_ ref: SetRef, setID: UUID, at date: Date, _ answer: MotionRecording.Answer?) {
        guard let recording else { return }
        let label = labelBySet[setID].flatMap { recording.labels[$0].detected ? $0 : nil }
        answers[ref] = answer.map { (date, $0, label) }
        writeSets()
    }

    /// La respuesta es de esa serie y no de otra en su mismo lugar: si se quitó y se repitió después, no la hereda.
    private func answer(for log: SetLog) -> (answer: MotionRecording.Answer, label: Int?)? {
        guard let found = answers[log.ref], abs(found.at.timeIntervalSince(log.completedAt)) < 60 else { return nil }
        return (found.answer, found.label)
    }

    private func writeSets() {
        guard var recording, let writer else { return }
        let start = Date(timeIntervalSinceReferenceDate: recording.timeOrigin + clockOffset)
        let sets = logs.map { log in
            let asked = answer(for: log)
            return MotionRecording.LoggedSet(log, start: start, plannedReps: planned[log.ref], answer: asked?.answer, label: asked?.label,
                                             taps: taps[log.ref])
        }
        recording.sets = sets
        self.recording = recording
        writer.set(sets: sets)
    }

    /// Una serie detectada (en el reloj de las muestras).
    /// `counting`: sus reps llegan después, con `counted`.
    func label(_ set: DetectedSet, exerciseKey: String?, weight: Double?, counting: Bool = false) {
        guard var recording else { return }
        if counting { self.counting.insert(set.id) }
        let origin = recording.timeOrigin
        labelBySet[set.id] = recording.labels.count
        recording.labels.append(MotionRecording.Label(start: set.start - origin, end: set.end - origin, exerciseKey: exerciseKey,
                                                      mobility: set.mobility, detectedReps: set.estimatedReps,
                                                      loggedReps: set.estimatedReps, repSource: .watchAutomatic, weight: weight))
        recording.labels[recording.labels.count - 1].legacyReps = set.legacyReps
        recording.labels[recording.labels.count - 1].tapCount = set.tapCount
        self.recording = recording
    }

    /// Llegó el conteo de una serie, aunque su grabación ya haya terminado. Lo que la persona dejó no cambia.
    func counted(_ set: DetectedSet, milliseconds: Double) {
        func fill(_ label: inout MotionRecording.Label) {
            label.detectedReps = set.estimatedReps
            label.legacyReps = set.legacyReps
            label.tapCount = set.tapCount
            label.countMilliseconds = (milliseconds * 10).rounded() / 10
            if label.notASet == true { return }
            if label.repSource == .watchAutomatic { label.loggedReps = set.estimatedReps }
            if label.repSource == .watchCorrected, label.loggedReps == set.estimatedReps { label.repSource = .watchConfirmed }
        }
        if counting.remove(set.id) != nil, var recording, let index = labelBySet[set.id] {
            fill(&recording.labels[index])
            self.recording = recording
        } else if let at = closing.firstIndex(where: { $0.counting.contains(set.id) }), let index = closing[at].bySet[set.id] {
            fill(&closing[at].labels[index])
            closing[at].counting.remove(set.id)
            guard closing[at].counting.isEmpty else { return }
            let done = closing.remove(at: at)
            done.writer.set(labels: done.labels)
            done.writer.finish(into: outputFolder)
        }
    }

    /// "No fue una serie": un falso positivo del motor, también útil para enseñarle.
    func notASet(_ setID: UUID) {
        guard var recording, let index = labelBySet[setID] else { return }
        recording.labels[index].notASet = true
        recording.labels[index].loggedReps = nil
        self.recording = recording
    }

    /// "Hecha" a mano: el motor no la vio. Se marca en el último momento grabado. Con `setID`, la revisión de «¿Cuántas
    /// reps?» deja en ella las reps de verdad.
    func missed(setID: UUID, reps: Int?, exerciseKey: String?, weight: Double?) {
        guard var recording, let last = lastSampleTime else { return }
        let at = last - recording.timeOrigin
        labelBySet[setID] = recording.labels.count
        recording.labels.append(MotionRecording.Label(start: at, end: at, exerciseKey: exerciseKey,
                                                      mobility: exerciseKey.map { WristMobility.guess(exerciseKey: $0) } ?? .moving,
                                                      loggedReps: reps, repSource: .manual, weight: weight, detected: false))
        self.recording = recording
    }

    /// La persona confirmó o corrigió la serie. `shown`: el número con que se marcó, que es el que confirma (puede ser el del
    /// plan y no lo que contó el motor).
    func review(_ setID: UUID, review: SetReview, shown: Int? = nil) {
        guard var recording, let index = labelBySet[setID] else { return }
        switch review {
        case .notASet:
            recording.labels[index].notASet = true
            recording.labels[index].loggedReps = nil
        case .confirmed:
            if let shown { recording.labels[index].loggedReps = shown }
            if recording.labels[index].repSource != .manual { recording.labels[index].repSource = .watchConfirmed }
        case .corrected(let reps), .correctedLoad(_, let reps):
            recording.labels[index].loggedReps = reps
            if recording.labels[index].repSource != .manual {
                recording.labels[index].repSource = reps == recording.labels[index].detectedReps ? .watchConfirmed : .watchCorrected
            }
        }
        self.recording = recording
    }

    /// Cierra la grabación: escribe lo que falta (fuera del hilo principal) y la manda al iPhone.
    func finish(notes: String? = nil) {
        guard let recording else { return }
        let writer = writer
        self.writer = nil
        self.recording = nil
        let batteryEnd = battery()
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = false
        guard let writer else { return }
        let defaults = UserDefaults.standard
        defaults.set(defaults.integer(forKey: Self.sessionsKey) + 1, forKey: Self.sessionsKey)
        defaults.set(defaults.integer(forKey: Self.setsKey) + recording.labels.filter { $0.notASet != true }.count, forKey: Self.setsKey)
        if recording.sampleCount > 0 { writer.add(recording.columns) }
        // Los toques cuya serie ya no está. Se sabe hasta el final: mientras tanto puede ser una que el iPhone no ha confirmado.
        let kept = Set(logs.map(\.ref))
        let undone = taps.filter { !kept.contains($0.key) }.values.joined().sorted { $0.at < $1.at }
        if !undone.isEmpty { writer.set(undoneTaps: undone) }
        if let batteryEnd { writer.set(batteryEnd: batteryEnd) }
        if let notes { writer.set(notes: notes) }
        if counting.isEmpty { writer.finish(into: outputFolder) } else { closing.append((writer, recording.labels, labelBySet, counting)) }
        counting = []
    }

    /// Al abrir la app: cierra las que quedaron a medias (la app se cerró) y manda las que faltan. La que se está grabando no se toca.
    static func recover(partsFolder: URL = WatchFiles.recordings, outputFolder: URL = .documentsDirectory) {
        Writer.recover(partsFolder: partsFolder, outputFolder: outputFolder)
    }

    /// Espera a que termine lo de disco que ya se pidió (las pruebas).
    static func waitForDisk() async {
        await withCheckedContinuation { done in Writer.queue.async { done.resume() } }
    }

    /// Todo lo de disco, en orden y fuera del hilo principal (la pantalla no se traba).
    private final class Writer: @unchecked Sendable {
        static let queue = DispatchQueue(label: "com.cenit.app.grabacion", qos: .utility)
        /// Las que se están grabando. Solo se lee y se cambia en `queue`.
        nonisolated(unsafe) private static var open: Set<URL> = []
        private var parts: MotionRecordingParts?

        nonisolated init(folder: URL, recording: MotionRecording) {
            Self.queue.async { [self] in
                attempt { parts = try MotionRecordingParts(folder: folder, recording: recording) }
                if let parts { Self.open.insert(parts.url) }
            }
        }

        nonisolated func add(_ columns: MotionRecording.Columns) { write { try $0.add(columns) } }
        nonisolated func set(labels: [MotionRecording.Label]) { write { try $0.set(labels: labels) } }
        nonisolated func set(sets: [MotionRecording.LoggedSet]) { write { try $0.set(sets: sets) } }
        nonisolated func set(undoneTaps: [MotionRecording.Tap]) { write { try $0.set(undoneTaps: undoneTaps) } }
        nonisolated func set(resets: [MotionRecording.Reset]) { write { try $0.set(resets: resets) } }
        nonisolated func set(batteryEnd: Double) { write { try $0.set(batteryEnd: batteryEnd) } }
        nonisolated func set(notes: String) { write { try $0.set(notes: notes) } }

        nonisolated func finish(into folder: URL) {
            Self.queue.async { [self] in
                guard let url = parts?.url else { return }
                Self.open.remove(url)
                Self.close(url, into: folder)
            }
        }

        nonisolated static func recover(partsFolder: URL, outputFolder: URL) {
            queue.async {
                for url in MotionRecordingParts.leftovers(in: partsFolder) where !open.contains(url) { close(url, into: outputFolder) }
                Task { @MainActor in MotionOutbox.send() }
            }
        }

        private nonisolated static func close(_ url: URL, into folder: URL) {
            do {
                guard let done = try MotionRecordingParts.close(url, into: folder) else { return }
                watchLog.info("Grabación lista: \(done.lastPathComponent, privacy: .public)")
                Task { @MainActor in MotionOutbox.send() }
            } catch {
                // Las partes se quedan: se intenta otra vez al abrir la app.
                watchLog.error("No se cerró la grabación: \(error.localizedDescription, privacy: .public)")
            }
        }

        private nonisolated func write(_ body: @escaping @Sendable (MotionRecordingParts) throws -> Void) {
            Self.queue.async { [self] in
                guard let parts else { return }
                attempt { try body(parts) }
            }
        }

        private nonisolated func attempt(_ body: () throws -> Void) {
            do { try body() } catch { watchLog.error("No se guardó una parte de la grabación: \(error.localizedDescription, privacy: .public)") }
        }
    }
}

/// Manda al iPhone las grabaciones terminadas y las borra del reloj solo cuando él avisa que las guardó. Se llama al terminar, al
/// abrir la app y cuando el iPhone vuelve a estar cerca; lo que el sistema ya lleva no se encarga dos veces.
@MainActor
enum MotionOutbox {
    private static let deliveredKey = "cenit.reloj.grabaciones.entregadas"
    static var folder: URL { .documentsDirectory }

    private static var deliveredAt: [String: Date] {
        get { UserDefaults.standard.dictionary(forKey: deliveredKey) as? [String: Date] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: deliveredKey) }
    }

    static func send(now: Date = .now) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let outstanding = Set(WCSession.default.outstandingFileTransfers.map(\.file.fileURL.lastPathComponent))
        for name in MotionRecordingOutbox.toSend(files: files, outstanding: outstanding, deliveredAt: deliveredAt, now: now) {
            WCSession.default.transferFile(folder.appending(path: name), metadata: [MotionRecordingOutbox.nameKey: name])
        }
    }

    /// El sistema la entregó. Falta que el iPhone diga que la guardó.
    static func delivered(_ name: String, now: Date = .now) { deliveredAt[name] = now }

    /// El iPhone la guardó: ya se puede borrar.
    static func saved(_ name: String, in folder: URL = folder) {
        guard MotionRecordingOutbox.isRecording(name) else { return }
        try? FileManager.default.removeItem(at: folder.appending(path: name))
        deliveredAt[name] = nil
    }
}
