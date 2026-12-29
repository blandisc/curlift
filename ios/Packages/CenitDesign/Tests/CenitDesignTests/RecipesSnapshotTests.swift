#if canImport(UIKit)
import Testing
import SwiftUI
@testable import CenitDesign

/// Las recetas de armado (`Recipes/`), en claro y oscuro, y las de texto también con letra de accesibilidad (AX3).
@MainActor
@Suite(.serialized)
struct RecipesSnapshotTests {
    /// Encabezado de pantalla empujada con botón a la derecha y una sección con filas.
    private var detail: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.headerGap) {
            CenitPushedHeader(Text(verbatim: "Historial"), subtitle: Text(verbatim: "214 sesiones · 186 horas"),
                              backLabel: Text(verbatim: "Atrás"), onBack: {}) {
                RoundIconButton(Text(verbatim: "Buscar"), systemImage: "magnifyingglass") {}
            }
            CenitSection(Text(verbatim: "Octubre"), destination: Text(verbatim: "Todos")) {
                CenitRowGroupSample()
            }
        }
        .cenitTabPage()
    }

    private var confirm: some View {
        CenitConfirmSheet(title: Text(verbatim: "¿Descartar la sesión?"),
                          message: Text(verbatim: "Se borran las 12 series de hoy. No se puede deshacer."),
                          confirm: Text(verbatim: "Descartar"), cancel: Text(verbatim: "Seguir entrenando")) {}
            .frame(height: CenitConfirmSheet.galleryHeight)
            .background(CenitColor.sheet)
    }

    @Test(arguments: Appearance.allCases)
    func detailHeaderAndSection(_ a: Appearance) { snapshot(detail, a) }

    @Test func detailHeaderAndSectionAX3() { snapshot(detail, .claro, size: .accessibility3, name: "claro-AX3") }

    @Test(arguments: Appearance.allCases)
    func blocks(_ a: Appearance) { snapshot(CenitBlocksSample().cenitTabPage(), a) }

    @Test func blocksAX3() { snapshot(CenitBlocksSample().cenitTabPage(), .claro, size: .accessibility3, name: "claro-AX3") }

    @Test(arguments: Appearance.allCases)
    func listRowForms(_ a: Appearance) { snapshot(CenitListRowFormsSample().cenitTabPage(), a) }

    @Test func listRowFormsAX3() {
        snapshot(CenitListRowFormsSample().cenitTabPage(), .claro, size: .accessibility3, name: "claro-AX3")
    }

    @Test(arguments: Appearance.allCases)
    func confirmSheet(_ a: Appearance) { snapshot(confirm, a, padded: false) }

    @Test func confirmSheetAX3() { snapshot(confirm, .claro, size: .accessibility3, padded: false, name: "claro-AX3") }
}
#endif
