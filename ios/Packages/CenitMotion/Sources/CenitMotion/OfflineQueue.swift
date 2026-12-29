import Foundation

/// Cómo sale la cola: en el reloj, `WCSession.transferUserInfo`; en las pruebas, uno falso.
@MainActor
public protocol WatchOfflineTransport: AnyObject {
    /// Entrega el elemento al sistema para mandarlo. El sistema lo guarda y lo manda cuando el iPhone esté cerca, aunque la
    /// app se cierre; avisa al terminar (`WatchOfflineQueue.acknowledge`).
    func transfer(_ item: WatchOfflineItem)
    /// Los ids que el sistema todavía tiene pendientes de mandar.
    var outstandingIDs: Set<UUID> { get }
}

/// La cola de lo que el reloj hizo sin iPhone ("3 series por mandar").
///
/// **Un archivo JSON en el reloj** (Application Support), no SwiftData: son pocos elementos, se leen y escriben enteros,
/// la escritura es atómica (o queda el archivo de antes o el nuevo) y no hace falta un esquema ni migraciones. Cada
/// elemento se queda en el archivo hasta que WatchConnectivity avisa que llegó al iPhone (`acknowledge`). Al volver a
/// activar la sesión (la app se abrió, el iPhone volvió) se reenvía lo que el sistema ya no tenga pendiente
/// (`resend`): si algo llega dos veces, el iPhone no lo duplica.
@MainActor
public final class WatchOfflineQueue {
    public let url: URL
    public private(set) var items: [WatchOfflineItem] = []
    private var unreadable: Set<URL> = []
    private var originalIDs: Set<UUID> = []
    private var pendingURL: URL { url.appendingPathExtension("pending") }

    /// Solo la ausencia del archivo representa una cola vacía. Si falla la lectura, los nuevos
    /// elementos se guardan aparte hasta que se pueda recuperar el archivo original.
    public init(url: URL) {
        self.url = url
        unreadable = [url, pendingURL]
        recover()
    }

    private func recover() {
        // El original va primero, seguido de los pendientes y de lo añadido en memoria.
        // Un cierre entre la escritura y la limpieza puede dejar el mismo id en ambos archivos.
        for file in [pendingURL, url] where unreadable.contains(file) {
            do {
                let saved = try WatchJSON.decoder().decode([WatchOfflineItem].self, from: Data(contentsOf: file))
                var seen = Set<UUID>()
                // Si solo falló el archivo auxiliar, se intercala después de los originales ya leídos.
                let index = file == url ? 0 : items.prefix { originalIDs.contains($0.id) }.count
                items.insert(contentsOf: saved, at: index)
                items = items.filter { seen.insert($0.id).inserted }
                if file == url, unreadable.contains(pendingURL) { originalIDs = Set(saved.map(\.id)) }
            } catch CocoaError.fileReadNoSuchFile {
                // Primera apertura.
            } catch {
                continue
            }
            unreadable.remove(file)
        }
    }

    /// Las series que faltan por llegar al iPhone (una serie corregida cuenta una vez).
    public var pendingSetCount: Int {
        Set(items.compactMap { item in item.setLog.map { "\(item.workoutID)/\($0.ref)" } }).count
    }

    public var isEmpty: Bool { unreadable.isEmpty && items.isEmpty }

    /// Cuántas sesiones llevan más de `WatchOfflineQueue.waitingNotice` sin llegar al iPhone.
    public func sessionsWaiting(now: Date) -> Int { Self.sessionsWaiting(items, now: now) }

    /// Un día: antes de eso, que no haya llegado es normal (el iPhone se quedó en casa).
    public static let waitingNotice: TimeInterval = 86_400

    public static func sessionsWaiting(_ items: [WatchOfflineItem], now: Date) -> Int {
        let oldest = Dictionary(grouping: items, by: \.workoutID).compactMapValues { items in
            items.map { $0.issuedAt ?? $0.workoutStart }.min()
        }
        return oldest.values.filter { now.timeIntervalSince($0) > waitingNotice }.count
    }

    /// Guarda y manda.
    public func enqueue(_ item: WatchOfflineItem, via transport: WatchOfflineTransport?) {
        items.append(item)
        save()
        transport?.transfer(item)
    }

    /// Ya llegó al iPhone: sale de la cola.
    public func acknowledge(_ id: UUID) {
        guard items.contains(where: { $0.id == id }) else { return }
        items.removeAll { $0.id == id }
        save()
    }

    /// Vuelve a mandar lo que el sistema ya no tiene pendiente (se perdió o la app se reinstaló). Devuelve cuántos.
    @discardableResult
    public func resend(via transport: WatchOfflineTransport) -> Int {
        if !unreadable.isEmpty {
            let before = unreadable
            recover()
            if unreadable != before { save() }
        }
        let outstanding = transport.outstandingIDs
        let missing = items.filter { !outstanding.contains($0.id) }
        for item in missing { transport.transfer(item) }
        return missing.count
    }

    private func save() {
        let destination = unreadable.contains(url) ? pendingURL : url
        guard !unreadable.contains(destination) else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try WatchJSON.encoder().encode(items).write(to: destination, options: .atomic)
            if unreadable.isEmpty, FileManager.default.fileExists(atPath: pendingURL.path) {
                try FileManager.default.removeItem(at: pendingURL)
            }
        } catch {
            // Sin espacio o sin permiso: la cola sigue en memoria y WatchConnectivity ya tiene lo que se mandó.
        }
    }
}

/// Dónde guarda el reloj su plan y su cola.
public enum WatchFiles {
    public static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "Cenit", directoryHint: .isDirectory)
    }
    public static var plan: URL { folder.appending(path: "plan.json") }
    public static var queue: URL { folder.appending(path: "cola.json") }
    /// Todas tus rutinas (comprimidas, como llegaron).
    public static var catalog: URL { folder.appending(path: "rutinas.lzfse") }
    /// El entrenamiento en curso: si watchOS cierra la app a media rutina, al volver se retoma de aquí.
    public static var workout: URL { folder.appending(path: "entrenamiento.json") }
    /// La grabación de movimiento en curso, por partes (`MotionRecordingParts`).
    public static var recordings: URL { folder.appending(path: "Grabando", directoryHint: .isDirectory) }
}
