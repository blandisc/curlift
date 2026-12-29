import SwiftUI

#if DEBUG
/// Cuánto tardó cada cuadro en llegar, por paso del recorrido. Solo para medir.
@MainActor
final class FrameMeter: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval?
    private var step = ""
    private var gaps: [(step: String, seconds: Double)] = []
    /// Cada cuadro tarde: en qué paso, cuánto después de empezarlo y cuánto tardó.
    private var late: [String] = []
    private var count = 0, started = CACurrentMediaTime()

    func begin(_ step: String) {
        self.step = step
        count += 1
        started = CACurrentMediaTime()
        // Lo que se detenga desde aquí cuenta, aunque sea antes del primer cuadro.
        if last == nil { last = started }
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(frame))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func frame(_ link: CADisplayLink) {
        if let last {
            let gap = link.timestamp - last
            gaps.append((step, gap))
            if gap > 0.025 { late.append("tarde\t\(count) \(step)\t+\(Int((link.timestamp - started) * 1_000))\t\(Int(gap * 1_000))") }
        }
        last = link.timestamp
    }

    func note(_ line: String) { late.append(line) }

    // MARK: La salida del recorrido

    /// `-cenitMide salida`: del toque en «Hoy no, déjalo listo» hasta que la tarjeta llega al Inicio.
    private static let exit: FrameMeter? = LaunchFlags.string("cenitMide") == "salida" ? FrameMeter() : nil
    private var origin: CFTimeInterval?

    /// Empieza un paso de la salida; `isTap`: desde ahí se cuenta; `ends`: ahí termina y se escribe la medida.
    static func exit(_ step: String, isTap: Bool = false, ends: Bool = false) {
        guard let exit else { return }
        let now = CACurrentMediaTime()
        if isTap { exit.origin = now }
        exit.note("marca\t\(step)\t+\(Int((now - (exit.origin ?? now)) * 1_000))")
        if exit.origin == nil { exit.origin = now }
        if ends { exit.finish() } else { exit.begin(step) }
    }

    // MARK: Abrir la app

    /// `-cenitMide apertura`: los primeros cuatro segundos de una apertura normal.
    private static var opening: FrameMeter?
    static func open() {
        guard opening == nil, LaunchFlags.string("cenitMide") == "apertura" else { return }
        let meter = FrameMeter()
        opening = meter
        meter.begin("apertura")
        Task {
            try? await Task.sleep(for: .seconds(4))
            meter.finish()
        }
    }

    func finish() {
        link?.invalidate()
        let lines = Dictionary(grouping: gaps, by: \.step).sorted { $0.key < $1.key }.map { name, all in
            let times = all.map { $0.seconds * 1_000 }.sorted()
            let late = times.filter { $0 > 25 }
            return "\(name)\tcuadros \(times.count)\tmediana \(Int(times[times.count / 2].rounded()))\ttarde \(late.count)\tpeor \(Int((times.last ?? 0).rounded()))"
        }
        // `-cenitMideEn /ruta`: donde la prueba lo pueda leer.
        let file = LaunchFlags.string("cenitMideEn").map { URL(filePath: $0) } ?? .documentsDirectory.appending(path: "cuadros.txt")
        try? (lines + late).joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    }
}
#endif
