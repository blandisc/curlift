import SwiftUI

// Entrenar v12: debajo del escenario, cada sección es una capa que sube sobre la anterior, como hojas apiladas.

extension EnvironmentValues {
    /// Dentro de una repisa: las tarjetas con profundidad suben un tono (`CenitColor.Shelf.raisedTop`).
    @Entry public var cenitOnShelf: Bool = false
}

/// Una repisa: de orilla a orilla, con las esquinas de arriba de 36, relleno de 24 arriba, 16 a los lados y 44 abajo, un
/// filo de luz arriba y una sombra hacia arriba. La primera va 20 pt debajo del escenario (`CenitShelf.firstGap`) y cada
/// siguiente se encima 20 pt sobre la anterior (`CenitShelf.overlap`); el fondo sigue hacia abajo para que al jalar no se
/// vea la página. Las tarjetas de adentro (`cenitRaisedCard`) suben un tono.
public struct CenitShelf<Content: View>: View {
    /// La capa: 1 (la primera, la más lejana) o 2 (la que sigue, un tono más cerca).
    private let level: Int
    private let maxContentWidth: CGFloat
    private let content: Content

    public static var radius: CGFloat { 36 }
    public static var padding: EdgeInsets { EdgeInsets(top: 24, leading: 16, bottom: 44, trailing: 16) } // diseño: libre — medida con nombre de la repisa
    /// Entre el escenario y la primera repisa.
    public static var firstGap: CGFloat { 20 }
    /// Lo que cada repisa se encima sobre la anterior.
    public static var overlap: CGFloat { 20 }

    public init(level: Int = 1, maxContentWidth: CGFloat = .infinity, @ViewBuilder content: () -> Content) {
        self.level = level
        self.maxContentWidth = maxContentWidth
        self.content = content()
    }

    public var body: some View {
        content
            .environment(\.cenitOnShelf, true)
            .environment(\.cenitOnPage, false)
            .padding(Self.padding)
            .frame(maxWidth: maxContentWidth)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) { ShelfBackground(level: level) }
    }
}

private struct ShelfBackground: View {
    let level: Int
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// En claro las repisas son translúcidas (al 65 %, sobre el material del sistema) para que se asome el cielo.
    static let lightOpacity: Double = 0.65

    /// Lo que el fondo sigue por debajo del contenido (el rebote al jalar hacia arriba al final).
    private static let overscan: CGFloat = 600

    var body: some View {
        let radius = CenitShelf<EmptyView>.radius
        let shape = UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius, style: .continuous)
        let glass = scheme == .light && !reduceTransparency
        let alpha = glass ? Self.lightOpacity : 1
        let top = (level <= 1 ? CenitColor.Shelf.firstTop.color : CenitColor.Shelf.secondTop.color).opacity(alpha)
        let bottom = (level <= 1 ? CenitColor.Shelf.firstBottom.color : CenitColor.Shelf.secondBottom.color).opacity(alpha)
        GeometryReader { proxy in
            let height = proxy.size.height
            let total = height + Self.overscan
            ZStack {
                // La sombra hacia arriba, solo por fuera.
                shape.cenitOutsideShadow(color: CenitColor.Shelf.shadow.color, radius: scheme == .dark ? 14 : 12,
                                         y: scheme == .dark ? -12 : -8)
                if glass { shape.fill(.ultraThinMaterial) }
                shape
                .fill(LinearGradient(stops: [
                    .init(color: top, location: 0),
                    .init(color: bottom, location: height / total),
                    .init(color: bottom, location: 1),
                ], startPoint: .top, endPoint: .bottom))
                // El filo de luz de arriba.
                .overlay {
                    shape.strokeBorder(LinearGradient(stops: [
                        .init(color: CenitColor.Shelf.edge.color, location: 0),
                        .init(color: CenitColor.Shelf.edge.color.opacity(0), location: min(1, 40 / total)),
                    ], startPoint: .top, endPoint: .bottom), lineWidth: 0.5)
                }
            }
            .frame(width: proxy.size.width, height: total)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Los altos de relleno de la vista previa (no son medidas de diseño).
private enum PreviewSize {
    static let stage: CGFloat = 200
    static let card: CGFloat = 160
    static let tall: CGFloat = 200
}

#Preview("Repisas") {
    ScrollView {
        VStack(spacing: 0) {
            Color.clear.frame(height: PreviewSize.stage)
            CenitShelf(level: 1) {
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    CenitSectionHeader(Text(verbatim: "Cómo vas"), destination: Text(verbatim: "Progreso"))
                    Color.clear.frame(height: PreviewSize.card).cenitRaisedCard()
                }
            }
            .padding(.top, CenitShelf<EmptyView>.firstGap)
            CenitShelf(level: 2) {
                VStack(alignment: .leading, spacing: CenitSpacing.group) {
                    CenitSectionHeader(Text(verbatim: "Tus rutinas"), destination: Text(verbatim: "Ver todas"))
                    Color.clear.frame(height: PreviewSize.tall).cenitRaisedCard()
                }
            }
            .padding(.top, -CenitShelf<EmptyView>.overlap)
        }
    }
    .cenitStagePage()
}
