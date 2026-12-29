import SwiftUI

/// Toda tira que se desliza de lado (tras «Yours» cortado en seco en la Biblioteca del Duo): llega a la orilla de la
/// pantalla o de la columna y, mientras queda algo por ver, ese lado se desvanece suave en vez de cortarse. Es la única
/// forma de deslizar de lado en la app: la guardia (`carrusel-propio`) marca cualquier otro `ScrollView` horizontal.
public struct CenitCarousel<Content: View>: View {
    private let spacing: CGFloat
    private let alignment: VerticalAlignment
    private let isLazy: Bool
    private let content: Content
    @State private var more = Edges()
    @Environment(\.cenitPageMargins) private var margins

    struct Edges: Equatable {
        var leading = false
        var trailing = false
    }

    /// - Parameter isLazy: arma solo lo que se ve. Para tiras largas de tarjetas con foto, todas del mismo alto.
    public init(spacing: CGFloat = CenitSpacing.item, alignment: VerticalAlignment = .center, isLazy: Bool = false,
                @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.alignment = alignment
        self.isLazy = isLazy
        self.content = content()
    }

    public var body: some View {
        ScrollView(.horizontal) { // diseño: libre — la tira de la app vive aquí
            if isLazy {
                LazyHStack(alignment: alignment, spacing: spacing) { content }.scrollTargetLayout()
            } else {
                HStack(alignment: alignment, spacing: spacing) { content }.scrollTargetLayout()
            }
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .contentMargins(.leading, margins.leading, for: .scrollContent)
        .contentMargins(.trailing, margins.trailing, for: .scrollContent)
        .onScrollGeometryChange(for: Edges.self) { Self.edges($0) } action: { _, edges in more = edges }
        .mask {
            HStack(spacing: 0) {
                LinearGradient(colors: [more.leading ? .clear : .black, .black], startPoint: .leading, endPoint: .trailing)
                    .frame(width: CenitSpacing.screenMargin)
                Rectangle()
                LinearGradient(colors: [.black, more.trailing ? .clear : .black], startPoint: .leading, endPoint: .trailing)
                    .frame(width: CenitSpacing.screenMargin)
            }
        }
        .padding(.leading, -margins.leading) // diseño: libre — deshace solo el margen de página
        .padding(.trailing, -margins.trailing) // diseño: libre — respeta el carril del sistema
    }

    /// Qué lados tienen algo escondido. Con el margen del contenido, el inicio está en `-inset.leading`.
    static func edges(_ g: ScrollGeometry) -> Edges {
        let start = -g.contentInsets.leading
        let end = g.contentSize.width + g.contentInsets.trailing - g.containerSize.width
        return Edges(leading: g.contentOffset.x > start + 1, trailing: g.contentOffset.x < end - 1) // diseño: libre — un punto de holgura
    }
}

/// Dónde va el buscador de una lista según dónde ponga iOS la barra de pestañas.
public enum CenitColumn {
    /// Si el dock de iOS (la barra de pestañas) queda abajo, encima de la lista: pantalla más alta que ancha. En horizontal
    /// iOS lo pone de lado y abajo queda libre (el buscador de abajo quedaba debajo del dock).
    public static func searchAboveTabs(screen: CGSize, insets: EdgeInsets) -> Bool {
        // En el Duo cerrado la franja de estado y las pestañas ya ocupan un lateral.
        let lateral = max(insets.leading, insets.trailing) > insets.top
        return screen.height > screen.width && !lateral
    }
}
