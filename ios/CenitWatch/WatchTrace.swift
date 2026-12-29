#if DEBUG
import Foundation

/// Bitácora del enlace en un archivo del reloj (solo Debug), para leerla desde la Mac con `devicectl device copy from` (la
/// consola del reloj no se deja abrir con el reloj en la carátula). Se queda con lo último.
enum WatchTrace {
    static let url = URL.documentsDirectory.appending(path: "traza-reloj.txt")
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    static func log(_ line: String) {
        let text = "\(formatter.string(from: .now)) \(line)\n"
        guard let data = text.data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            if let size = try? handle.seekToEnd(), size > 400_000 { try? handle.truncate(atOffset: 0) }
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url)
        }
    }
}
#endif
