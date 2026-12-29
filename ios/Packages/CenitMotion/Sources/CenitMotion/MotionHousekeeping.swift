import Foundation

/// Cuándo debe estar encendido el sensor de movimiento del reloj durante una sesión.
///
/// El sensor (200 Hz) solo sirve si alguien usa lo que mide: que el reloj marque las series solo («Marcar las series
/// solo») o que se esté grabando el movimiento para el dataset. En pausa nunca: no hay series que detectar y la sesión
/// de Salud tampoco suma. En el descanso entre series se queda igual, a la misma frecuencia: el inicio de la serie
/// siguiente llega sin aviso y el detector necesita las muestras de antes para verlo.
public enum MotionSensorPolicy {
    public static func isOn(paused: Bool, marksAlone: Bool, recording: Bool, countsReps: Bool = false, simulated: Bool = false) -> Bool {
        guard !paused else { return false }
        return marksAlone || recording || countsReps || simulated
    }
}

/// Las grabaciones del reloj que ya están en el iPhone (`Documents/Movimiento`): cuáles son nuevas, cuáles ya se
/// compartieron y cuáles se borran.
///
/// - Una grabación es nueva hasta que se comparte de verdad (`markShared`); cancelar la hoja no cuenta.
/// - Solas se borran nada más las compartidas: a los `maxAge` de compartirlas o, si la carpeta pasa de `maxBytes`, las que se
///   compartieron primero. Una nueva solo se borra si la persona lo pide.
public struct MotionRecordingArchive: Sendable {
    public static let maxAge: TimeInterval = 30 * 24 * 3600
    public static let maxBytes: Int = 200 * 1024 * 1024
    /// Con más que esto sin compartir, el iPhone ofrece borrarlas.
    public static let crowdedBytes: Int = 500_000_000
    /// Cuándo se compartió cada una, junto a ellas.
    static let ledgerName = ".compartidas.json"

    public struct Item: Hashable, Sendable {
        public var url: URL
        public var bytes: Int
        /// Nil: es nueva.
        public var sharedAt: Date?
    }

    public let folder: URL

    public init(folder: URL) { self.folder = folder }

    /// Un entrenamiento es la misma grabación por partes o ya armada.
    static func key(_ name: String) -> String {
        for tail in [MotionRecordingParts.fileExtension, MotionRecording.fileExtension] where name.hasSuffix(".\(tail)") {
            return String(name.dropLast(tail.count + 1))
        }
        return name
    }

    private var ledgerURL: URL { folder.appending(path: Self.ledgerName) }

    private func ledger() -> [String: Date] {
        guard let data = try? Data(contentsOf: ledgerURL) else { return [:] }
        return (try? WatchJSON.decoder().decode([String: Date].self, from: data)) ?? [:]
    }

    /// Por nombre, que empieza con la fecha: la más vieja primero.
    public func items() -> [Item] {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey]
        let shared = ledger()
        return ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? [])
            .filter { MotionRecordingOutbox.isRecording($0.lastPathComponent) }
            .compactMap { url in
                guard let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true else { return nil }
                return Item(url: url, bytes: values.fileSize ?? 0, sharedAt: shared[Self.key(url.lastPathComponent)])
            }
            .sorted { $0.url.lastPathComponent < $1.url.lastPathComponent }
    }

    /// Guarda una que llegó del reloj. Si ya estaba (el reloj la repite cuando no le llega el aviso), se queda la de aquí.
    public func store(_ file: URL, name: String, now: Date = .now) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        if items().contains(where: { Self.key($0.url.lastPathComponent) == Self.key(name) }) {
            try? fm.removeItem(at: file)
        } else {
            try fm.moveItem(at: file, to: folder.appending(path: name))
        }
        prune(now: now)
    }

    /// Las deja listas para salir: las que llegaron por partes se arman. La que no se entiende o no cabe armada sale como está,
    /// para que no se quede atorada ni detenga a las demás. Tarda: fuera del hilo principal.
    public func prepare(_ urls: [URL]) -> [URL] {
        urls.map { url in
            guard url.lastPathComponent.hasSuffix(".\(MotionRecordingParts.fileExtension)") else { return url }
            return autoreleasepool { (try? MotionRecordingParts.assemble(url, into: folder)) ?? url }
        }
    }

    public func markShared(_ urls: [URL], now: Date = .now) throws {
        let present = Set(items().map { Self.key($0.url.lastPathComponent) })
        var shared = ledger().filter { present.contains($0.key) }
        for url in urls { shared[Self.key(url.lastPathComponent)] = now }
        try WatchJSON.encoder().encode(shared).write(to: ledgerURL, options: .atomic)
    }

    /// Solo cuando la persona lo pide.
    public func delete(_ urls: [URL]) {
        for url in urls { try? FileManager.default.removeItem(at: url) }
    }

    /// Devuelve lo que borró.
    @discardableResult
    public func prune(now: Date = .now, maxAge: TimeInterval = maxAge, maxBytes: Int = maxBytes) -> [URL] {
        let all = items()
        var total = all.reduce(0) { $0 + $1.bytes }
        var removed: [URL] = []
        for item in all.filter({ $0.sharedAt != nil }).sorted(by: { ($0.sharedAt ?? now) < ($1.sharedAt ?? now) }) {
            guard let sharedAt = item.sharedAt, now.timeIntervalSince(sharedAt) > maxAge || total > maxBytes else { continue }
            if (try? FileManager.default.removeItem(at: item.url)) != nil {
                removed.append(item.url)
                total -= item.bytes
            }
        }
        return removed
    }
}

/// Lo que dice el renglón «Compartir grabaciones».
public struct MotionRecordingShelf: Hashable, Sendable {
    /// Las nuevas o, si ya no hay, las compartidas que quedan: lo que sale al tocar.
    public var toShare: [URL]
    /// Cuántas nuevas hay y cuánto pesan. Cero: ya las compartió todas.
    public var newCount: Int
    public var newBytes: Int
    /// Hay demasiado sin compartir: se ofrece borrarlas.
    public var isCrowded: Bool

    public init(_ items: [MotionRecordingArchive.Item], crowdedBytes: Int = MotionRecordingArchive.crowdedBytes) {
        let new = items.filter { $0.sharedAt == nil }
        toShare = (new.isEmpty ? items : new).map(\.url)
        newCount = new.count
        newBytes = new.reduce(0) { $0 + $1.bytes }
        isCrowded = newBytes > crowdedBytes
    }
}
