import SwiftUI

extension EnvironmentValues {
    /// El teléfono está acostado. Lo mide la raíz: una hoja no lo sabe por su cuenta, porque a media altura también es más
    /// ancha que alta.
    @Entry var cenitLandscape: Bool = false
    /// Parado y bajito (el Duo cerrado): una hoja larga se compacta para que sus opciones no queden bajo el botón del pie.
    @Entry var cenitShort: Bool = false
}

/// Va en la raíz de la app; lo que se presenta encima (la sesión, sus hojas) lo hereda.
struct ReadsLandscape: ViewModifier {
    @State private var landscape = false
    @State private var short = false
    /// El Duo cerrado mide 678; el iPhone más bajo de los demás, 780.
    static let shortHeight: CGFloat = 720

    func body(content: Content) -> some View {
        content
            .environment(\.cenitLandscape, landscape)
            .onGeometryChange(for: Bool.self) { SessionView.isLandscape($0.size, safeArea: $0.safeAreaInsets) } action: { landscape = $0 }
            .environment(\.cenitShort, short)
            .onGeometryChange(for: Bool.self) {
                let height = $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom
                return height < Self.shortHeight && height > $0.size.width
            } action: { short = $0 }
    }
}
