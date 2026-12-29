import Testing
import Foundation
import CenitMotion
@testable import Cenit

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

    @Test("El peso se dice en megas enteros")
    func size() {
        #expect(ShareRecordingsRows.size(29_400_000).filter(\.isNumber) == "29")
        #expect(ShareRecordingsRows.size(12).filter(\.isNumber) == "1")
    }
}
