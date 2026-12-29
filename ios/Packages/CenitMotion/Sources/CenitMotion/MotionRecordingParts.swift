import Foundation
import CenitCore

/// La grabación en curso, por partes en disco: un renglón de JSON por minuto de muestras, y las series cada vez que cambian.
/// Si la app se cierra a medias se pierde, cuando mucho, el último minuto: al abrirla se cierra (`close`) lo que haya. El
/// reloj manda las partes tal cual; el archivo de siempre (`MotionRecording`) se arma al sacarlo del iPhone (`assemble`).
///
/// No es seguro entre hilos: quien lo usa lo llama siempre desde la misma cola.
public struct MotionRecordingParts: Sendable {
    public static let fileExtension = "cenitmotion.partes"
    /// Cuánto se junta en memoria antes de escribir.
    public static let chunk: TimeInterval = 60

    enum Entry: Codable {
        /// La grabación sin muestras: aparato, frecuencia, fecha.
        case start(MotionRecording)
        case samples(MotionRecording.Columns)
        /// Todas las etiquetas y todas las series hasta ahora: vale el último renglón.
        case labels([MotionRecording.Label])
        case sets([MotionRecording.LoggedSet])
        case undoneTaps([MotionRecording.Tap])
        case resets([MotionRecording.Reset])
        case batteryEnd(Double)
        case notes(String)
    }

    public let url: URL

    /// Abre el archivo con el encabezado. `recording` va sin muestras y ya con su `timeOrigin`.
    public init(folder: URL, recording: MotionRecording) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appending(path: "\(recording.id.uuidString).\(Self.fileExtension)")
        try Self.line(.start(recording)).write(to: url, options: .atomic)
    }

    public func add(_ columns: MotionRecording.Columns) throws { try write(.samples(columns)) }
    public func set(labels: [MotionRecording.Label]) throws { try write(.labels(labels)) }
    public func set(sets: [MotionRecording.LoggedSet]) throws { try write(.sets(sets)) }
    public func set(undoneTaps: [MotionRecording.Tap]) throws { try write(.undoneTaps(undoneTaps)) }
    public func set(resets: [MotionRecording.Reset]) throws { try write(.resets(resets)) }
    public func set(batteryEnd: Double) throws { try write(.batteryEnd(batteryEnd)) }
    public func set(notes: String) throws { try write(.notes(notes)) }

    private static func line(_ entry: Entry) throws -> Data { try WatchJSON.encoder().encode(entry) + Data([0x0A]) }

    private func write(_ entry: Entry) throws {
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        // Empieza en renglón nuevo: si el anterior quedó cortado, solo se pierde ese.
        try handle.write(contentsOf: Data([0x0A]) + Self.line(entry))
    }

    /// Las que quedaron sin cerrar.
    public static func leftovers(in folder: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasSuffix(".\(fileExtension)") }.sorted { $0.path < $1.path }
    }

    /// Lo escrito hasta ahora. Un renglón que quedó cortado se salta. Nil si no se entiende ni el encabezado.
    public static func read(_ url: URL) throws -> MotionRecording? {
        let decoder = WatchJSON.decoder()
        var recording: MotionRecording?
        for line in try Data(contentsOf: url, options: .mappedIfSafe).split(separator: 0x0A) {
            guard let entry = try? decoder.decode(Entry.self, from: Data(line)) else { continue }
            switch entry {
            case .start(let header): recording = header
            case .samples(let columns): recording?.columns.append(columns)
            case .labels(let labels): recording?.labels = labels
            case .sets(let sets): recording?.sets = sets
            case .undoneTaps(let taps): recording?.undoneTaps = taps.isEmpty ? nil : taps
            case .resets(let resets): recording?.resets = resets
            case .batteryEnd(let level): recording?.batteryEnd = level
            case .notes(let notes): recording?.notes = notes
            }
        }
        return recording
    }

    /// Cierra en el reloj: solo cambia el archivo de carpeta y le pone la fecha. Armarlo entero ahí no cabe en memoria (una hora
    /// son 7 millones de números); se arma en el iPhone. Nil sin muestras (se quita) o si no se entiende el encabezado (se queda).
    public static func close(_ url: URL, into folder: URL) throws -> URL? {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        // El encabezado mide menos de 1 KB y las muestras empiezan enseguida.
        let head = try handle.read(upToCount: 64 * 1024) ?? Data()
        guard let first = head.split(separator: 0x0A).first,
              case .start(let recording) = try? WatchJSON.decoder().decode(Entry.self, from: Data(first)) else { return nil }
        guard try Data(contentsOf: url, options: .alwaysMapped).range(of: Data(#"{"samples":"#.utf8)) != nil else {
            try FileManager.default.removeItem(at: url)
            return nil
        }
        let target = folder.appending(path: recording.fileName.replacingOccurrences(of: MotionRecording.fileExtension, with: fileExtension))
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.moveItem(at: url, to: target)
        return target
    }

    /// En el iPhone, al sacarla (o en la Mac): arma `<fecha>.cenitmotion.json` y, solo cuando ya está escrito, quita las partes. Nil si no se entendieron
    /// (se quedan).
    public static func assemble(_ url: URL, into folder: URL) throws -> URL? {
        guard let recording = try read(url), recording.sampleCount > 0 else { return nil }
        let target = folder.appending(path: recording.fileName)
        try recording.encoded().write(to: target, options: .atomic)
        try FileManager.default.removeItem(at: url)
        return target
    }
}

/// Qué grabaciones terminadas hay que mandar al iPhone. El reloj borra cada una solo cuando el iPhone avisa que ya la guardó.
public enum MotionRecordingOutbox {
    /// En `transferFile` y en el aviso del iPhone: el nombre del archivo.
    public static let nameKey = "name"
    public static let receiptKey = "cenit.grabacion.guardada"
    /// Entregada pero sin aviso del iPhone: se vuelve a mandar pasado este tiempo.
    public static let patience: TimeInterval = 24 * 3600

    /// `outstanding`: las que el sistema todavía lleva. `deliveredAt`: cuándo las entregó, sin aviso del iPhone todavía.
    public static func toSend(files: [String], outstanding: Set<String>, deliveredAt: [String: Date], now: Date) -> [String] {
        files.filter { isRecording($0) && !outstanding.contains($0) }
            .filter { name in deliveredAt[name].map { now.timeIntervalSince($0) > patience } ?? true }
            .sorted()
    }

    /// El nombre de una grabación y nada más (ni carpetas ni otro archivo): con él se borra.
    public static func isRecording(_ name: String) -> Bool {
        (name.hasSuffix(".\(MotionRecordingParts.fileExtension)") || name.hasSuffix(".\(MotionRecording.fileExtension)")) && !name.contains("/") && !name.hasPrefix(".")
    }
}
