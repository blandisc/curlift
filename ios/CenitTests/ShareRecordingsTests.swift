import Testing
import Foundation
import CenitMotion
@testable import Cenit

/// Nunca apuntar al archivo del dispositivo cuando se prueba un restablecimiento.
func emptyTestRecordings() -> MotionRecordingArchive {
    MotionRecordingArchive(folder: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory))
}

@MainActor
@Suite("Compartir las grabaciones del reloj")
struct ShareRecordingsTests {
    @Test("Cancelar o fallar deja la grabación como nueva; solo cuenta si la hoja terminó bien")
    func onlyFinishedCounts() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "cg-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "2026-12-22T191800.cenitmotion.json")
        try Data(count: 10).write(to: url)
        let archive = MotionRecordingArchive(folder: folder)
        let row = ShareRecordingsRows(archive: archive)
        row.finished([url], ActivityResult(completed: false, error: nil))
        #expect(archive.items().map(\.sharedAt) == [nil])
        row.finished([url], ActivityResult(completed: false, error: CocoaError(.fileWriteOutOfSpace)))
        #expect(archive.items().map(\.sharedAt) == [nil])
        row.finished([url], ActivityResult(completed: true, error: nil))
        #expect(archive.items().first?.sharedAt != nil)
    }

    @Test("Borrar todos mis datos elimina las grabaciones y su registro")
    func reset() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let archive = MotionRecordingArchive(folder: folder)
        try archive.eraseRecordings()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let shared = folder.appending(path: "a.cenitmotion.json")
        try Data().write(to: shared)
        try archive.markShared([shared])
        try Data().write(to: folder.appending(path: "b.cenitmotion.partes"))
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try isolatedGlobals {
            try AppModel(clock: TestClock(canvasToday)).eraseAllData(context: makeFreshContext(), defaults: defaults, recordings: archive)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test("El peso se dice en megas enteros")
    func size() {
        #expect(ShareRecordingsRows.size(29_400_000).filter(\.isNumber) == "29")
        #expect(ShareRecordingsRows.size(12).filter(\.isNumber) == "1")
    }
}
