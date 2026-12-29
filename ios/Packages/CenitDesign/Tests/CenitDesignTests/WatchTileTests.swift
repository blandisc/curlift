import Testing
import CoreGraphics
@testable import CenitDesign

/// Regla «lo de adentro de una forma redonda no entra en su curva» (lote 5: en Controles del de 42 mm «Deshacer» y «Otra
/// serie» se salían hacia la curva con 4 pt de aire; lote 6: «probable» en la tecla de la duda, con 4, y la palabra de las
/// cápsulas de ancho completo, con 5 o 7). Todo texto dentro de una tecla, una cápsula, una fila o una opción de la duda
/// lleva por lo menos 8 de aire (`gapM`) y nunca menos que lo que la curva de su esquina se come.
@Suite struct WatchTileTests {
    static let sizes = [CGSize(width: 187, height: 223), CGSize(width: 184, height: 224), CGSize(width: 208, height: 248),
                        CGSize(width: 205, height: 251), CGSize(width: 211, height: 257)]

    /// Cada forma redonda del reloj: su radio y el aire que le da a su texto a los lados.
    static func shapes(_ size: CGSize) -> [(name: String, radius: CGFloat, air: [CGFloat])] {
        [("tecla de Controles", WatchMetrics.tileRadius, [WatchMetrics.tilePadding(for: size)]),
         ("opción de la duda", WatchMetrics.choiceRadius, [WatchMetrics.choiceAir]),
         ("cápsula", WatchMetrics.buttonHeight / 2, [WatchMetrics.pillAir(for: size)]),
         ("fila de lista", WatchMetrics.rowRadius, [WatchMetrics.rowPadding.leading, WatchMetrics.rowPadding.trailing])]
    }

    @Test(arguments: sizes) func elTextoNoEntraEnLaCurva(size: CGSize) {
        for shape in Self.shapes(size) {
            let need = max(WatchMetrics.gapM, WatchMetrics.cornerClearance(radius: shape.radius))
            for air in shape.air {
                #expect(air >= need, "\(shape.name) (\(Int(size.width)) pt): \(air) pt de aire, pide \(need)")
            }
        }
    }

    /// La excepción: «Empezar» en medio del trío lleva menos de 8, pero nunca entra en la curva de su cápsula.
    @Test(arguments: sizes) func elTrioNoEntraEnLaCurva(size: CGSize) {
        #expect(WatchMetrics.trioAir(for: size) >= WatchMetrics.cornerClearance(radius: WatchMetrics.trioSide(for: size) / 2))
    }

    @Test(arguments: sizes) func laPalabraNoEntraEnLaCurva(size: CGSize) {
        let clearance = WatchMetrics.cornerClearance(radius: WatchMetrics.tileRadius)
        #expect(WatchMetrics.tilePadding(for: size) >= clearance + WatchMetrics.gapXS,
                "Con \(WatchMetrics.tilePadding(for: size)) pt de aire, la palabra toca la curva (se come \(clearance) pt)")
    }

    @Test func elAireEsElMismoEnTodosLosRelojes() {
        #expect(Set(Self.sizes.map { WatchMetrics.tilePadding(for: $0) }).count == 1)
        #expect(Set(Self.sizes.map { WatchMetrics.pillAir(for: $0) }).count == 1)
    }
}
