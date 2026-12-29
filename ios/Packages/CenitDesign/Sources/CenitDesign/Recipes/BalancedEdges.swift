import SwiftUI

// Orillas parejas. Con el iPhone Duo abierto y acostado la cámara queda de un solo lado y el sistema reserva su área segura
// solo de ese lado (~120 pt): todo se corría hacia el otro y las pantallas se veían cargadas a la izquierda. La orilla corta
// toma la medida de la larga y lo de adentro queda centrado. Va en la raíz de la app y en cada pantalla que se presenta
// encima (sesión, hojas grandes).

extension View {
    /// Iguala el área segura de la izquierda y la derecha a la mayor de las dos, para que lo de adentro quede centrado.
    public func cenitBalancedEdges() -> some View { modifier(BalancedEdges()) }
}

/// Lo que le falta a cada lado para igualar al otro.
public enum BalancedEdgesMath {
    public static func extra(leading: CGFloat, trailing: CGFloat) -> (leading: CGFloat, trailing: CGFloat) {
        (max(0, trailing - leading), max(0, leading - trailing))
    }
}

extension EnvironmentValues {
    @Entry public var cenitPageMargins = BalancedEdgesMath.pageMargins(rail: EdgeInsets(), compactPortrait: false)
}

extension BalancedEdgesMath {
    /// El carril lateral ya da separación. Conservamos completa el área segura de iOS.
    public static func pageMargins(rail: EdgeInsets, compactPortrait: Bool) -> EdgeInsets {
        let margin = CenitSpacing.screenMargin
        let lateral = compactPortrait && max(rail.leading, rail.trailing) > max(rail.top, margin)
        return EdgeInsets(top: 0, leading: lateral && rail.leading > rail.trailing ? 0 : margin,
                          bottom: 0, trailing: lateral && rail.trailing > rail.leading ? 0 : margin)
    }
}

private struct BalancedEdges: ViewModifier {
    /// Solo en ancho regular (Duo abierto): en una pantalla chica (Duo cerrado acostado) la orilla corta no se sacrifica.
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var verticalClass

    func body(content: Content) -> some View {
        // El lector mide el área segura que da el sistema (la de afuera); el relleno solo cambia la de adentro: sin vuelta.
        GeometryReader { proxy in
            let extra = sizeClass == .regular
                ? BalancedEdgesMath.extra(leading: proxy.safeAreaInsets.leading, trailing: proxy.safeAreaInsets.trailing)
                : (leading: 0, trailing: 0)
            // El teclado reduce la altura útil sin cambiar la orientación.
            let portrait = sizeClass == .compact && verticalClass != .compact
            let margins = BalancedEdgesMath.pageMargins(rail: proxy.safeAreaInsets, compactPortrait: portrait)
            content
                .environment(\.cenitPageMargins, margins)
                .safeAreaPadding(.leading, extra.leading)
                .safeAreaPadding(.trailing, extra.trailing)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}
