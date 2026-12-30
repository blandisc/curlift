import Testing
import Foundation
@testable import CenitMotion

/// Grabar el movimiento solo si alguien lo prende, tope a las grabaciones en el iPhone, y el sensor apagado en pausa.
struct MotionHousekeepingTests {
    @Test func failedCommitRestoresFilesAndLedger() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let archive = MotionRecordingArchive(folder: folder)
        let url = folder.appending(path: "a.cenitmotion.json")
        try Data([42]).write(to: url)
        try archive.markShared([url])
        do {
            try archive.eraseRecordings {
                #expect(archive.items().isEmpty)
                throw CocoaError(.fileWriteOutOfSpace)
            }
            Issue.record("Se esperaba un error")
        } catch {
            #expect(try Data(contentsOf: url) == Data([42]))
            #expect(archive.items().first?.sharedAt != nil)
        }
    }

    @Test(arguments: [false, true])
    func reopenAfterInterruptedSave(saved: Bool) throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: folder) }
        let archive = MotionRecordingArchive(folder: folder)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "a.cenitmotion.json")
        try Data([42]).write(to: file)
        try archive.markShared([file])
        let date = Date.now
        // Tras apartar todo, impedir la devolución o el cambio de nombre final.
        do {
            try archive.eraseRecordings(catalogDate: date) {
                if saved {
                    try Data().write(to: archive.discarded)
                } else {
                    try Data([1]).write(to: file)
                    throw CocoaError(.fileWriteOutOfSpace)
                }
            }
            Issue.record("Se esperaba una interrupción")
        } catch {}
        #expect(fm.fileExists(atPath: archive.pending.path))
        if !saved {
            #expect(try Data(contentsOf: file) == Data([1]))
            try fm.removeItem(at: file)
        }
        let reopened = MotionRecordingArchive(folder: folder)
        try reopened.recoverErase { saved && $0 == date }
        #expect(!fm.fileExists(atPath: archive.pending.path))
        #expect(!fm.fileExists(atPath: archive.discarded.path))
        #expect(reopened.items().isEmpty == saved)
        if !saved {
            #expect(try Data(contentsOf: file) == Data([42]))
            #expect(reopened.items().first?.sharedAt != nil)
        }
    }

    @Test func interruptedMoveAndPartialCleanup() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: folder) }
        let archive = MotionRecordingArchive(folder: folder)
        try fm.createDirectory(at: archive.pending, withIntermediateDirectories: true)
        let name = "a.cenitmotion.json"
        try Data([42]).write(to: archive.pending.appending(path: name))
        try Data([7]).write(to: folder.appending(path: "b.cenitmotion.json"))
        try archive.recoverErase { _ in true }
        #expect(archive.items().count == 2)
        try fm.createDirectory(at: archive.discarded, withIntermediateDirectories: false)
        try fm.moveItem(at: folder.appending(path: name), to: archive.discarded.appending(path: name))
        // Sin permiso de escritura no se pueden quitar los archivos ya confirmados.
        try fm.setAttributes([.posixPermissions: 0o500], ofItemAtPath: archive.discarded.path)
        #expect(throws: (any Error).self) { try archive.recoverErase { _ in false } }
        try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: archive.discarded.path)
        try archive.recoverErase { _ in false }
        try archive.recoverErase { _ in false }
        #expect(!fm.fileExists(atPath: archive.discarded.path))
        #expect(archive.items().count == 1)
    }

    private static var watchSources: URL {
        URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../CenitWatch").standardized
    }

    private static func source(_ name: String) throws -> String {
        try String(contentsOf: watchSources.appending(path: name), encoding: .utf8)
    }

    @Test("OP5: sin ajuste guardado, el reloj no graba el movimiento ni marca solo")
    func recordingIsOffByDefault() throws {
        let defaults = try #require(UserDefaults(suiteName: "op5-\(UUID().uuidString)"))
        let options = WatchOptions.stored(defaults)
        #expect(options.recordsMotion == false)
        #expect(options.marksAlone == false)
        WatchOptions(marksAlone: false, recordsMotion: true).store(defaults)
        #expect(WatchOptions.stored(defaults).recordsMotion, "Prendido a mano, sí graba")
    }

    @Test("OP5: la grabadora del reloj lee el mismo ajuste (apagado por omisión), no uno propio encendido")
    func recorderUsesTheStoredOption() throws {
        let recorder = try Self.source("MotionRecorder.swift")
        #expect(recorder.contains("get { WatchOptions.stored().recordsMotion }"))
        #expect(!recorder.contains("?? true"))
        #expect(recorder.contains("DispatchQueue(label:"), "La codificación y escritura van fuera del hilo principal")
    }

    @Test("OP6: en pausa el sensor se apaga, pase lo que pase")
    func pauseTurnsTheSensorOff() {
        for marks in [false, true] {
            for recording in [false, true] {
                for simulated in [false, true] {
                    #expect(!MotionSensorPolicy.isOn(paused: true, marksAlone: marks, recording: recording, simulated: simulated))
                }
            }
        }
        #expect(MotionSensorPolicy.isOn(paused: false, marksAlone: true, recording: false))
        #expect(MotionSensorPolicy.isOn(paused: false, marksAlone: false, recording: true))
        #expect(!MotionSensorPolicy.isOn(paused: false, marksAlone: false, recording: false), "Nadie usa lo que mide")
    }

    @Test("OP6: el reloj aplica la regla al pausar, al seguir y en cada tic; el descanso no la toca")
    func workoutManagerSyncsTheSensor() throws {
        let manager = try Self.source("WorkoutManager.swift")
        #expect(manager.contains("MotionSensorPolicy.isOn(paused: isPaused"))
        let toggle = try #require(manager.range(of: "func togglePause()"))
        let body = manager[toggle.upperBound...].prefix(1400)
        #expect(body.components(separatedBy: "syncSensor()").count - 1 >= 2, "Con y sin iPhone")
        let tick = try #require(manager.range(of: "func tick(at date: Date)"))
        let after = manager[tick.upperBound...]
        let end = try #require(after.range(of: "\n    }\n"))
        #expect(after[..<end.lowerBound].contains("syncSensor()"))
        #expect(manager.contains("guard phase == .running, sensorOn, let feed"))
    }

    // MARK: Las grabaciones en el iPhone

    private static let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func withArchive(_ body: (MotionRecordingArchive) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "op5-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(MotionRecordingArchive(folder: folder))
    }

    @discardableResult
    private func file(_ name: String, bytes: Int, in archive: MotionRecordingArchive) throws -> URL {
        let url = archive.folder.appending(path: "\(name).cenitmotion.json")
        try Data(count: bytes).write(to: url)
        return url
    }

    private func names(_ archive: MotionRecordingArchive) -> [String] {
        archive.items().map { MotionRecordingArchive.key($0.url.lastPathComponent) }
    }

    @Test("Solo se borran solas las compartidas: a los 30 días de compartirlas o, pasado el tope, la que salió primero")
    func archiveOnlyDropsShared() throws {
        try withArchive { archive in
            let urls = try ["a", "b", "c", "d"].map { try file($0, bytes: 400, in: archive) }
            #expect(archive.prune(now: Self.now.addingTimeInterval(400 * 86_400), maxBytes: 1_000).isEmpty, "Las nuevas se quedan")
            try archive.markShared([urls[0]], now: Self.now.addingTimeInterval(-31 * 86_400))
            try archive.markShared([urls[1]], now: Self.now.addingTimeInterval(-2 * 86_400))
            try archive.markShared([urls[2]], now: Self.now.addingTimeInterval(-86_400))
            archive.prune(now: Self.now)
            #expect(names(archive) == ["b", "c", "d"])
            archive.prune(now: Self.now, maxBytes: 1_000)
            #expect(names(archive) == ["c", "d"])
            archive.prune(now: Self.now, maxBytes: 100)
            #expect(names(archive) == ["d"], "Ni con la carpeta llena se borra una nueva")
        }
    }

    @Test("El renglón: salen las nuevas; si ya no hay, las que compartiste; y con demasiado sin compartir ofrece borrar")
    func shelf() throws {
        try withArchive { archive in
            #expect(MotionRecordingShelf(archive.items()).toShare.isEmpty)
            let a = try file("a", bytes: 300, in: archive)
            try file("b", bytes: 400, in: archive)
            try archive.markShared([a], now: Self.now)
            let mixed = MotionRecordingShelf(archive.items(), crowdedBytes: 400)
            #expect(mixed.newCount == 1 && mixed.newBytes == 400 && !mixed.isCrowded, "Lo compartido no cuenta")
            #expect(mixed.toShare.map(\.lastPathComponent) == ["b.cenitmotion.json"])
            #expect(MotionRecordingShelf(archive.items(), crowdedBytes: 399).isCrowded)
            try archive.markShared(mixed.toShare, now: Self.now)
            let done = MotionRecordingShelf(archive.items())
            #expect(done.newCount == 0 && done.toShare.count == 2)
        }
    }

    @Test("Borrar incluye pequeñas, compartidas y partes, sin tocar una llegada nueva ni archivos ajenos")
    func manualErase() throws {
        // La carpeta temporal sale como /var o /private/var: se compara por nombre.
        func names(_ urls: [URL]) -> Set<String> { Set(urls.map(\.lastPathComponent)) }
        try withArchive { archive in
            #expect(MotionRecordingShelf(archive.items()).toDelete.isEmpty)
            let first = try file("a", bytes: 1, in: archive)
            #expect(names(MotionRecordingShelf(archive.items()).toDelete) == names([first]))
            try archive.markShared([first])
            let shared = MotionRecordingShelf(archive.items())
            #expect(names(shared.toDelete) == names([first]))
            let part = archive.folder.appending(path: "b.cenitmotion.partes")
            try Data().write(to: part)
            #expect(throws: CocoaError.self) { try archive.eraseRecordings(confirmed: shared.toDelete) }
            #expect(throws: CocoaError.self) { try archive.eraseRecordings(confirmed: []) }
            let mixed = MotionRecordingShelf(archive.items())
            #expect(names(mixed.toShare) == names([part]))
            #expect(names(mixed.toDelete) == names([first, part]))
            let other = archive.folder.appending(path: "otro.json")
            try Data().write(to: other)
            try archive.eraseRecordings(confirmed: mixed.toDelete)
            #expect(try FileManager.default.contentsOfDirectory(atPath: archive.folder.path) == ["otro.json"])
            try archive.eraseRecordings(confirmed: [])
            #expect(try FileManager.default.contentsOfDirectory(atPath: archive.folder.path) == ["otro.json"])
        }
    }

    @Test("Una que el reloj repite no se duplica ni vuelve a salir como nueva, y armarla no le cambia lo compartido")
    func repeated() throws {
        try withArchive { archive in
            let start = Date(timeIntervalSinceReferenceDate: 700_000_000)
            var recording = MotionRecording(sampleRate: 50, sensor: .synthetic, device: "Prueba", systemVersion: "1", wrist: "izquierda")
            recording.recordedAt = start
            let inbox = archive.folder.appending(path: "llegada", directoryHint: .isDirectory)
            let parts = try MotionRecordingParts(folder: inbox, recording: recording)
            let name = recording.fileName.replacingOccurrences(of: MotionRecording.fileExtension, with: MotionRecordingParts.fileExtension)
            try archive.store(parts.url, name: name, now: Self.now)
            let kept = try #require(archive.items().first?.url)
            // Sin muestras no se puede armar: sale como está, no se atora.
            #expect(archive.prepare([kept]) == [kept])
            let ready = try file(MotionRecordingArchive.key(name), bytes: 10, in: archive)
            try FileManager.default.removeItem(at: kept)
            try archive.markShared([ready], now: Self.now)
            let again = try MotionRecordingParts(folder: inbox, recording: recording)
            try archive.store(again.url, name: name, now: Self.now)
            #expect(archive.items().map(\.sharedAt) == [Self.now])
            #expect(!FileManager.default.fileExists(atPath: again.url.path))
        }
    }
}
