import SwiftUI

// MARK: - Leyenda

/// La leyenda de una gráfica (al pasar Hoy por el sistema): un renglón de marcas con su palabra, todas del mismo tamaño y a
/// la misma distancia. La usan el Historial y Por músculo; antes cada una medía su punto.
///
/// ```swift
/// CenitLegend([.init(.square(CenitColor.label), Text("entrenaste")), .init(.line(ámbar), Text("racha"))])
/// ```
public struct CenitLegend: View {
    /// La forma de la marca: la misma que dibuja la gráfica.
    public enum Mark {
        case dot(Color)
        case square(Color)
        /// Una zona (la franja buena de Por músculo): un cuadro más grande y tenue.
        case zone(Color)
        /// Una línea (la racha bajo el mapa).
        case line(Color)
        /// Una rayita de pie (el mínimo de Por músculo).
        case tick(Color)
    }

    public struct Item {
        public var mark: Mark
        public var label: Text

        public init(_ mark: Mark, _ label: Text) {
            self.mark = mark
            self.label = label
        }
    }

    private let items: [Item]

    /// El lado de una marca.
    static let mark: CGFloat = 8
    /// Una zona mide una marca y media; una línea, dos marcas de largo y la mitad de alto.
    static let zoneScale: CGFloat = 1.5
    static let lineScale: CGFloat = 2

    public init(_ items: [Item]) { self.items = items }

    public var body: some View {
        HStack(spacing: CenitSpacing.group) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: CenitSpacing.inline) {
                    swatch(item.mark)
                    item.label.cenitText(.meta)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(CenitShrink.standard)
        .accessibilityElement(children: .combine)
    }


    @ViewBuilder
    private func swatch(_ mark: Mark) -> some View {
        let corner = RoundedRectangle(cornerRadius: CenitRadius.tick, style: .continuous)
        switch mark {
        case .dot(let color):
            Circle().fill(color).frame(width: Self.mark, height: Self.mark)
        case .square(let color):
            corner.fill(color).frame(width: Self.mark, height: Self.mark)
        case .zone(let color):
            corner.fill(color).frame(width: Self.mark * Self.zoneScale, height: Self.mark * Self.zoneScale)
        case .line(let color):
            Capsule().fill(color).frame(width: Self.mark * Self.lineScale, height: Self.mark / 2)
        case .tick(let color):
            Capsule().fill(color).frame(width: BalanceBars.tick, height: Self.mark * Self.zoneScale)
        }
    }
}
