import SwiftUI
import Testing
@testable import CenitDesign

/// En Controles, «Terminar» se ve sin desplazar en todo reloj. La página va dentro de un `ScrollView` en el reloj: se mide
/// su alto natural (sin tope de alto, como lo mide el `ScrollView`) y no pasa del de la pantalla. Antes, con «Otro
/// ejercicio» a lo ancho bajo las teclas, en el Ultra quedaba debajo del cristal.
@MainActor
@Suite struct WatchControlsFitTests {
    // La lista de `WatchRailTests` solo existe en macOS: aquí va la misma, para que compile también en el simulador.
    @Test(arguments: [WatchMetrics.screen42, WatchMetrics.screen42Series10, WatchMetrics.screen46, WatchMetrics.screenUltra,
                      WatchMetrics.screenUltra4])
    func terminarSeVeSinDesplazar(size: CGSize) throws {
        let page = WatchSamples.controls
            .environment(\.watchScreenSize, size)
            .environment(\.watchStaticList, true)
            .transaction { $0.animation = nil }
        let renderer = ImageRenderer(content: page)
        renderer.proposedSize = ProposedViewSize(width: size.width, height: nil)
        let image = try #require(renderer.cgImage)
        let height = CGFloat(image.height) / renderer.scale
        #expect(height <= size.height + 0.5, "Controles mide \(height) pt en una pantalla de \(size.height): «Terminar» queda abajo")
    }
}
