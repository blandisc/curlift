import SwiftUI

// MARK: - Gráficas vacías

/// Una gráfica sin datos: la misma forma que tendrá, punteada y en gris, como todo lo que todavía no pasa (gramática de las
/// gráficas: lo que no ha pasado va punteado). Nunca un número inventado.
public enum CenitEmptyChart {
    /// La raya punteada de lo que todavía no pasa.
    public static let stroke = StrokeStyle(lineWidth: CenitStroke.outline, dash: [3, 3])
    public static var color: Color { CenitColor.tertiaryLabel }
}

/// Una barra por llenar: el contorno punteado de una barra. `thin` para las pistas delgadas (Por músculo), en cápsula.
public struct CenitEmptyBar: View {
    private let thin: Bool

    public init(thin: Bool = false) { self.thin = thin }

    public var body: some View {
        Group {
            if thin {
                Capsule().strokeBorder(CenitEmptyChart.color, style: CenitEmptyChart.stroke)
            } else {
                RoundedRectangle(cornerRadius: CenitRadius.tight, style: .continuous)
                    .strokeBorder(CenitEmptyChart.color, style: CenitEmptyChart.stroke)
            }
        }
        .accessibilityHidden(true)
    }
}

/// La frase de una ficha vacía: qué va a aparecer ahí, en gris.
public struct CenitEmptyNote: View {
    private let text: Text

    public init(_ text: Text) { self.text = text }

    public var body: some View {
        text
            .cenitText(.meta)
            .fixedSize(horizontal: false, vertical: true)
    }
}
