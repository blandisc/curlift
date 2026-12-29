import SwiftUI

// «Nada se corta con "…"». Los textos del reloj van con `watchUncut`: cuántos renglones pueden usar y cuánto se pueden
// encoger. Si al acomodarse en la pantalla no caben así (el sistema los cortaría con «…»), lo apuntan en
// `WatchTruncationLog`, que la prueba del riel revisa en cada pantalla, reloj y tamaño de letra.

/// Los textos del reloj que no cupieron (solo en las pruebas).
public final class WatchTruncationLog: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [String] = []

    public init() {}

    public var cut: [String] { lock.withLock { entries } }

    func add(_ text: String) { lock.withLock { entries.append(text) } }
}

extension EnvironmentValues {
    /// Dónde se apuntan los textos que no caben (solo en las pruebas).
    @Entry public var watchTruncationLog: WatchTruncationLog?
}

extension View {
    /// Un texto del reloj que nunca se corta: hasta `lines` renglones, encogiéndose hasta `minimumScale`.
    func watchUncut(_ label: String, lines: Int = 1, minimumScale: CGFloat = 1) -> some View {
        modifier(WatchUncut(label: label, lines: lines, minimumScale: minimumScale))
    }
}

private struct WatchUncut: ViewModifier {
    let label: String
    let lines: Int
    let minimumScale: CGFloat
    @Environment(\.watchTruncationLog) private var log

    func body(content: Content) -> some View {
        let shown = content.lineLimit(lines).minimumScaleFactor(minimumScale)
        if let log {
            WatchUncutLayout(label: label, lines: lines, minimumScale: minimumScale, log: log) {
                shown
                // Solo para medir: el mismo texto sin límite de renglones.
                content.lineLimit(nil).fixedSize(horizontal: false, vertical: true).hidden().accessibilityHidden(true)
            }
        } else {
            shown
        }
    }
}

/// Acomoda el texto como siempre y, al ponerlo en su lugar, compara lo que le tocó con lo que necesita.
private struct WatchUncutLayout: Layout {
    let label: String
    let lines: Int
    let minimumScale: CGFloat
    let log: WatchTruncationLog

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(proposal) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let shown = subviews.first else { return }
        shown.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        // Lo que no se ve (las formas que `ViewThatFits` no eligió) se acomoda en cero: no cuenta.
        guard subviews.count > 1, bounds.width > 0, bounds.height > 0 else { return }
        let measure = subviews[1]
        measure.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
        let ideal = measure.sizeThatFits(.unspecified)                       // un renglón, a su tamaño
        let tolerance: CGFloat = 0.5
        if lines == 1 {
            if bounds.width + tolerance < ideal.width * minimumScale { log.add("\(label) [\(bounds.width) < \(ideal.width)]") }
        } else {
            // A este ancho, ¿cuántos renglones pide? (a su tamaño; encogerse ayuda poco a lo alto).
            let wrapped = measure.sizeThatFits(ProposedViewSize(width: bounds.width / max(minimumScale, 0.01), height: nil))
            let needed = (wrapped.height / max(ideal.height, 1)).rounded()
            if needed > CGFloat(lines) { log.add("\(label) [\(lines): \(wrapped.height)/\(ideal.height) @\(bounds.width)]") }
        }
    }
}

extension View {
    /// Un botón en cápsula del reloj nunca es más alto que ancho (las teclas cuadradas de Controles y de la duda no son
    /// cápsulas: ahí no aplica): en las pruebas, el que quede parado se apunta en `WatchTruncationLog` y la prueba de todas
    /// las pantallas falla.
    func watchNeverTall(_ what: String) -> some View {
        modifier(WatchNeverTall(what: what))
    }
}

private struct WatchNeverTall: ViewModifier {
    let what: String
    @Environment(\.watchTruncationLog) private var log

    func body(content: Content) -> some View {
        if let log {
            WatchNeverTallLayout(what: what, log: log) { content }
        } else {
            content
        }
    }
}

private struct WatchNeverTallLayout: Layout {
    let what: String
    let log: WatchTruncationLog

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(proposal) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        // Lo que no se ve (las formas que `ViewThatFits` no eligió) se acomoda en cero: no cuenta.
        guard bounds.width > 0, bounds.height > 0, bounds.width + 0.5 < bounds.height else { return }
        log.add("\(what) más alto que ancho: \(Int(bounds.width))×\(Int(bounds.height))")
    }
}

// Dónde quedó cada pieza (solo en las pruebas): los botones y el enlace de abajo, para medir el aire entre ellos.

/// Los marcos de las piezas medidas (solo en las pruebas).
public final class WatchGeometryLog: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [String: [CGRect]] = [:]

    public init() {}

    /// Los marcos de esa pieza (en la pantalla), sin los que no se ven.
    public func frames(_ name: String) -> [CGRect] { lock.withLock { entries[name] ?? [] } }

    func add(_ name: String, _ frame: CGRect) {
        guard frame.width > 0, frame.height > 0 else { return }
        lock.withLock { entries[name, default: []].append(frame) }
    }

    private var numbers: [String: [CGFloat]] = [:]
    /// Los números que apuntó esa pieza (el alto con el que la franja de abajo sube dentro del cristal y sus enlaces).
    public func values(_ name: String) -> [CGFloat] { lock.withLock { numbers[name] ?? [] } }

    func note(_ name: String, _ value: CGFloat) {
        lock.withLock { numbers[name, default: []].append(value) }
    }
}

extension EnvironmentValues {
    /// Dónde se apuntan los marcos de las piezas medidas (solo en las pruebas).
    @Entry public var watchGeometryLog: WatchGeometryLog?
}

extension View {
    /// Apunta dónde quedó esta pieza (solo en las pruebas).
    func watchMeasured(_ name: String) -> some View { modifier(WatchMeasured(name: name)) }

    /// El relleno de una página del reloj; la prueba del riel apunta lo que queda adentro (`relleno`) para ver que nada se
    /// sale y que sin riel va a 16 de los dos lados (lote 6).
    func watchPagePadding(_ insets: EdgeInsets) -> some View { watchMeasured("relleno").padding(insets) }
}

private struct WatchMeasured: ViewModifier {
    let name: String
    @Environment(\.watchGeometryLog) private var log

    func body(content: Content) -> some View {
        if let log {
            content.background {
                GeometryReader { proxy in
                    let _ = log.add(name, proxy.frame(in: .global))
                    Color.clear
                }
            }
        } else {
            content
        }
    }
}
