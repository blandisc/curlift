import CryptoKit
import Darwin
import Foundation
import Synchronization

/// Solo se configura desde la carpeta que la persona eligió en Archivos.
/// Las operaciones son síncronas dentro del actor para serializar escritura, cambio y desconexión.
actor PlanArchiveFolder {
    static let shared = PlanArchiveFolder()

    struct Status: Sendable {
        let configured: Bool
        let folderName: String?
        let lastSaved: Date?
    }

    enum Failure: Error, Equatable {
        case notConfigured, staleBookmark, writeFailed
    }

    private struct Selection: Codable {
        let bookmark: Data
        let folderName: String
        let lastSaved: Date
        let digest: Data
        let fileName: String?
    }

    private let defaults: UserDefaults
    private static let key = "cenit.planArchiveFolder.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private var selection: Selection? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        return try? PropertyListDecoder().decode(Selection.self, from: data)
    }

    func status() -> Status {
        let saved = selection
        return Status(configured: saved != nil, folderName: saved?.folderName, lastSaved: saved?.lastSaved)
    }

    // El borrado total puede llegar desde fuera del actor mientras Archivos está escribiendo.
    private static let resetGeneration = Mutex([ObjectIdentifier: Int]())

    nonisolated static func clear(in defaults: UserDefaults) {
        resetGeneration.withLock { generation in
            generation[ObjectIdentifier(defaults), default: 0] += 1
            defaults.removeObject(forKey: key)
        }
    }

    func disconnect() {
        Self.clear(in: defaults)
    }

    func configure(_ folder: URL, archive: PlanArchive) throws {
        try write(archive, to: folder, bookmark: nil)
    }

    func save(_ archive: PlanArchive) throws {
        guard let saved = selection else { throw Failure.notConfigured }
        try write(archive, to: resolve(saved), bookmark: saved.bookmark)
    }

    private func resolve(_ saved: Selection) throws -> URL {
        var stale = false
        guard let folder = try? URL(resolvingBookmarkData: saved.bookmark,
                                    options: [.withoutUI, .withoutImplicitStartAccessing],
                                    relativeTo: nil, bookmarkDataIsStale: &stale),
              !stale else { throw Failure.staleBookmark }
        return folder
    }

    func saveIfNeeded(_ archive: PlanArchive) throws {
        guard let saved = selection, !archive.routines.isEmpty else { return }
        let folder = try resolve(saved)
        if let file = saved.fileName, try digest(archive) == saved.digest {
            let scoped = folder.startAccessingSecurityScopedResource()
            defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
            let url = folder.appendingPathComponent(file)
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true { return }
        }
        try write(archive, to: folder, bookmark: saved.bookmark)
    }

    private func digest(_ archive: PlanArchive) throws -> Data {
        let content = PlanArchive(createdAt: .distantPast, routines: archive.routines, exercises: archive.exercises)
        guard let bytes = try? content.encoded() else { throw Failure.writeFailed }
        return Data(SHA256.hash(data: bytes))
    }

    private func write(_ archive: PlanArchive, to folder: URL, bookmark: Data?) throws {
        let id = ObjectIdentifier(defaults)
        let generation = Self.resetGeneration.withLock { $0[id] }
        let original = defaults.data(forKey: Self.key)
        if let bookmark, selection?.bookmark != bookmark { throw Failure.notConfigured }
        guard folder.isFileURL else { throw Failure.writeFailed }
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        // Las carpetas dentro del contenedor de la app no necesitan acceso adicional.
        guard (try? folder.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            throw bookmark == nil ? Failure.writeFailed : Failure.staleBookmark
        }
        do {
            // En iOS el permiso va implícito en el marcador del selector de Archivos.
            let token = try bookmark ?? folder.bookmarkData(options: .minimalBookmark)
            let data = try archive.encoded()
            let date = archive.createdAt.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
            let name = "curlift-rutinas-\(date)-\(UUID().uuidString).json"
            let record = Selection(bookmark: token, folderName: folder.lastPathComponent,
                                   lastSaved: Date(), digest: try digest(archive), fileName: name)
            let metadata = try PropertyListEncoder().encode(record)
            var error: NSError?
            var failure: Failure? = .writeFailed
            NSFileCoordinator().coordinate(writingItemAt: folder.appendingPathComponent(name),
                                            options: [], error: &error) { target in
                guard Self.resetGeneration.withLock({ $0[id] == generation }),
                      defaults.data(forKey: Self.key) == original else {
                    failure = .notConfigured
                    return
                }
                let temp = target.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).tmp")
                do {
                    try data.write(to: temp, options: .withoutOverwriting)
                } catch { return }
                // La publicación y el registro forman una sola operación frente a clear(in:).
                failure = Self.resetGeneration.withLock { current -> Failure? in
                    guard current[id] == generation,
                          defaults.data(forKey: Self.key) == original else { return .notConfigured }
                    guard Self.publish(temp, at: target) else { return .writeFailed }
                    defaults.set(metadata, forKey: Self.key)
                    return nil
                }
                if failure != nil { try? FileManager.default.removeItem(at: temp) }
            }
            if let failure { throw failure }
            guard error == nil else { throw Failure.writeFailed }
        } catch let failure as Failure {
            throw failure
        } catch {
            throw Failure.writeFailed
        }
    }

    /// Publica en el mismo volumen con una sola operación que falla si ya existe el destino.
    private static func publish(_ temp: URL, at target: URL) -> Bool {
        temp.withUnsafeFileSystemRepresentation { source in
            target.withUnsafeFileSystemRepresentation { destination in
                guard let source, let destination else { return false }
                return renamex_np(source, destination, UInt32(RENAME_EXCL)) == 0
            }
        }
    }
}
