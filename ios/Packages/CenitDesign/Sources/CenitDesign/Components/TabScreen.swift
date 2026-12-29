import SwiftUI

// Sistema v5: un solo andamio para la raíz de cada pestaña, para que Biblioteca, Progreso y Tú (y Entrenar, que arma lo
// mismo dentro de su escenario) tengan el mismo fondo, el encabezado en el mismo lugar y los mismos espacios.

/// La raíz de una pestaña: la página gris (`cenitTabPage()`), el encabezado (`CenitScreenHeader`) arriba, el margen de 16,
/// 24 del encabezado a la primera sección (`CenitSpacing.headerGap`), 40 entre secciones (`CenitSpacing.block`), 32 al
/// final (`CenitSpacing.screenBottom`) y, en tamaño regular, el ancho de lectura (`CenitTabScreen.readableWidth`).
///
/// Cada vista de `content` es una sección; dentro de cada una, su `CenitSectionHeader` y lo de adentro a 12
/// (`CenitSpacing.group`). Las modificaciones del desplazamiento (`defaultScrollAnchor`, `scrollDismissesKeyboard`, el
/// margen de la mini barra) se ponen por fuera y llegan al `ScrollView` de adentro; un `ScrollViewReader` también va por
/// fuera y encuentra los `.id` de las secciones.
///
/// Entrenar no lo usa porque su encabezado va dentro del escenario (`CenitStage`), pero repite sus medidas: misma
/// `topInset`, misma fila de 44 y el mismo `headerGap`.
public struct CenitTabScreen<Header: View, Content: View>: View {
    private let header: Header?
    private let content: Content

    /// El ancho de lectura en tamaño regular (iPad, iPhone Duo abierto).
    public static var readableWidth: CGFloat { CenitWidth.reading }

    /// - Parameters:
    ///   - header: el `CenitScreenHeader` de la pestaña.
    ///   - content: las secciones, en orden.
    public init(@ViewBuilder header: () -> Header, @ViewBuilder content: () -> Content) {
        self.header = header()
        self.content = content()
    }

    public var body: some View {
        CenitPageScroll(header: header, content: content)
            .cenitTabPage()
    }
}

extension CenitTabScreen where Header == EmptyView {
    /// Sin encabezado: un estado de la raíz que lo cambia por otra cosa (Biblioteca al buscar). Las secciones empiezan
    /// arriba, en el área segura.
    public init(@ViewBuilder content: () -> Content) {
        self.header = nil
        self.content = content()
    }
}

#Preview("Raíz de pestaña") {
    CenitTabScreen {
        CenitScreenHeader(Text(verbatim: "Progreso"), subtitle: Text(verbatim: "22 sesiones · desde agosto")) {
            CenitAvatarButton(initial: "F") {}
        }
    } content: {
        CenitSection(Text(verbatim: "Esta semana"), destination: Text(verbatim: "Metas")) {
            CenitCard { CenitStat(label: Text(verbatim: "Minutos"), value: Text(verbatim: "211"), unit: Text(verbatim: "de 250 min")) }
        }
        CenitSection(Text(verbatim: "Récords recientes"), destination: Text(verbatim: "Todos")) {
            CenitRowGroupSample()
        }
    }
}
