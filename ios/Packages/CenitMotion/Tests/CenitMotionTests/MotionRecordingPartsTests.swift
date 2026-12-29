import Testing
import Foundation
import CenitCore
@testable import CenitMotion

/// La grabación del movimiento no se pierde si la app se cierra, trae las series de verdad y se manda hasta que el iPhone
/// avisa que la guardó.
struct MotionRecordingPartsTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "partes-\(UUID().uuidString)", directoryHint: .isDirectory)

    private func samples(from: Double, seconds: Double, rate: Double = 50) -> [MotionSample] {
        (0..<Int(seconds * rate)).map { i in
            let t = from + Double(i) / rate
            return MotionSample(time: t, acceleration: Vector3(sin(t), 0.1, -0.2), rotation: Vector3(0, cos(t), 0), gravity: Vector3(0, 0, -1))
        }
    }

    /// Lo que hacen los dos lados: el reloj la cierra y el iPhone la arma.
    private func deliver(_ url: URL) throws -> MotionRecording? {
        let phone = folder.appending(path: "iphone", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: phone, withIntermediateDirectories: true)
        guard let closed = try MotionRecordingParts.close(url, into: phone) else { return nil }
        #expect(MotionRecordingOutbox.isRecording(closed.lastPathComponent), "Si no, no se manda")
        guard let done = try MotionRecordingParts.assemble(closed, into: phone) else { return nil }
        #expect(MotionRecordingParts.leftovers(in: folder).isEmpty && MotionRecordingParts.leftovers(in: phone).isEmpty)
        return try MotionRecording.decode(Data(contentsOf: done))
    }

    private func start(at origin: Double) throws -> (MotionRecordingParts, MotionRecording) {
        var recording = MotionRecording(sampleRate: 50, sensor: .synthetic, device: "Apple Watch")
        recording.timeOrigin = origin
        return (try MotionRecordingParts(folder: folder, recording: recording), recording)
    }

    private func columns(_ samples: [MotionSample], origin: Double) -> MotionRecording.Columns {
        var columns = MotionRecording.Columns()
        columns.append(samples, origin: origin)
        return columns
    }

    @Test("Una hora escrita por partes queda igual que grabada de una vez")
    func oneHour() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let origin = 5_000.0
        let (parts, header) = try start(at: origin)
        var whole = header
        for minute in 0..<60 {
            let batch = samples(from: origin + Double(minute) * 60, seconds: 60, rate: 50)
            try parts.add(columns(batch, origin: origin))
            whole.append(batch)
        }
        let bytes = try #require(try parts.url.resourceValues(forKeys: [.fileSizeKey]).fileSize)
        print("Una hora a 50 por segundo: \(bytes / 1_000_000) MB")
        let back = try #require(try deliver(parts.url))
        #expect(back.sampleCount == 180_000)
        #expect(back.columns == whole.columns)
        #expect(back.timeOrigin == origin)
    }

    @Test("La respuesta de una serie: qué se enseñó, de dónde salió y cómo se cerró")
    func answers() throws {
        typealias Answer = MotionRecording.Answer
        func prompt(_ quality: RepCountQuality, manual: Bool, alternative: Int? = nil) -> RepsPrompt {
            RepsPrompt(setID: UUID(), ref: SetRef(slot: "a", index: 0), logged: 10, weight: 60, setEnd: .now, setNumber: 1, shownAt: .now,
                       quality: quality, alternative: alternative, isManual: manual)
        }
        var p = prompt(.notCounted, manual: true)
        let alone = Answer(p, review: p.review, closing: .timeout)
        #expect(alone.closing == .timeout && alone.shownFrom == .plan && alone.final == 10 && !alone.crownTurned)
        p.turnCrown(to: 8, at: .now)
        #expect(Answer(p, review: p.review, closing: .timeout).closing == .crown)
        let pressed = Answer(p, review: p.review, closing: .button)
        #expect(pressed.closing == .button && pressed.crownTurned && pressed.shown == 10 && pressed.final == 8)
        // Ida y vuelta al mismo número: la miró, aunque quede igual.
        p.turnCrown(to: 10, at: .now)
        #expect(Answer(p, review: p.review, closing: .timeout).closing == .crown)
        let counted = prompt(.sure, manual: false)
        #expect(Answer(counted, review: counted.review, closing: .timeout).shownFrom == .counted)
        var doubt = prompt(.unsure, manual: false, alternative: 9)
        doubt.turnCrown(to: 9, at: .now, byButton: true)
        let chosen = Answer(doubt, review: doubt.review, closing: .button)
        #expect(chosen.shownFrom == .plan && chosen.alternative == 9 && chosen.final == 9 && !chosen.crownTurned)
        #expect(try JSONDecoder().decode(Answer.self, from: JSONEncoder().encode(chosen)) == chosen)
    }

    @Test("La app se cerró a media escritura: se recupera todo menos el renglón cortado, y lo que siga")
    func cutLine() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (parts, _) = try start(at: 0)
        try parts.add(columns(samples(from: 0, seconds: 60), origin: 0))
        let label = MotionRecording.Label(start: 3, end: 30, exerciseKey: "bench-press", mobility: .moving, loggedReps: 8, repSource: .manual)
        try parts.set(labels: [label])
        let handle = try FileHandle(forWritingTo: parts.url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(#"{"samples":{"_0":{"t":[60.0"#.utf8))
        try handle.close()
        try parts.add(columns(samples(from: 120, seconds: 60), origin: 0))
        let url = try #require(MotionRecordingParts.leftovers(in: folder).first)
        let done = try #require(try deliver(url))
        #expect(done.sampleCount == 6_000)
        #expect(done.labels == [label])
    }

    @Test("Sin poder escribir el archivo final, las partes se quedan para la próxima")
    func partsStayIfTheFileFails() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (parts, _) = try start(at: 0)
        try parts.add(columns(samples(from: 0, seconds: 10), origin: 0))
        #expect(throws: (any Error).self) { try MotionRecordingParts.assemble(parts.url, into: folder.appending(path: "no-existe")) }
        #expect(MotionRecordingParts.leftovers(in: folder).count == 1)
    }

    @Test("Las series van con su ejercicio, peso, reps y hora de verdad; por tiempo, sin reps")
    func loggedSets() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let ref = SetRef(slot: "a", index: 1)
        let press = SetLog(ref: ref, exerciseID: "bench-press", kind: .normal, side: .both, performance: .init(weight: 80, reps: 7),
                           source: .manual, completedAt: start.addingTimeInterval(95))
        let plank = SetLog(ref: ref, exerciseID: "plank", kind: .normal, side: .both, performance: .init(weight: 0, reps: 0), seconds: 40,
                           completedAt: start.addingTimeInterval(200))
        let (parts, _) = try self.start(at: 0)
        try parts.add(columns(samples(from: 0, seconds: 10), origin: 0))
        try parts.set(sets: [MotionRecording.LoggedSet(press, start: start)])
        try parts.set(sets: [MotionRecording.LoggedSet(press, start: start, plannedReps: 8), MotionRecording.LoggedSet(plank, start: start)])
        let sets = try #require(try deliver(parts.url)?.sets)
        #expect(sets.map(\.exerciseKey) == ["bench-press", "plank"])
        #expect(sets.map(\.reps) == [7, nil])
        #expect(sets.map(\.plannedReps) == [8, nil])
        #expect(sets.map(\.seconds) == [nil, 40])
        #expect(sets.map(\.weight) == [80, 0])
        #expect(sets.map(\.at) == [95, 200])
        #expect(sets.map(\.number) == [2, 2])
    }

    @Test("Sin ninguna muestra no hay nada que mandar")
    func empty() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (parts, _) = try start(at: 0)
        #expect(try MotionRecordingParts.close(parts.url, into: folder) == nil)
        #expect(MotionRecordingParts.leftovers(in: folder).isEmpty)
    }

    @Test("Una grabación se manda hasta que el iPhone avisa; lo que el sistema ya lleva no se encarga dos veces")
    func outbox() {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let files = ["a.cenitmotion.json", "b.cenitmotion.json", "c.cenitmotion.json", "otra.json"]
        func send(_ outstanding: Set<String> = [], _ delivered: [String: Date] = [:]) -> [String] {
            MotionRecordingOutbox.toSend(files: files, outstanding: outstanding, deliveredAt: delivered, now: now)
        }
        #expect(send() == ["a.cenitmotion.json", "b.cenitmotion.json", "c.cenitmotion.json"])
        #expect(send(["a.cenitmotion.json"], ["b.cenitmotion.json": now.addingTimeInterval(-60)]) == ["c.cenitmotion.json"])
        #expect(send([], ["b.cenitmotion.json": now.addingTimeInterval(-25 * 3600)]).contains("b.cenitmotion.json"), "Un día sin aviso: otra vez")
        #expect(MotionRecordingOutbox.isRecording("2026-12-24T191800.cenitmotion.partes"))
        #expect(!MotionRecordingOutbox.isRecording("../cola.cenitmotion.json"))
        #expect(!MotionRecordingOutbox.isRecording("cola.json"))
    }
}
