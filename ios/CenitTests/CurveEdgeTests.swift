import Testing
import Foundation
import CoreGraphics
import CenitCore
import CenitDesign
@testable import Cenit

/// Regla del repo: toda curva deja medio halo de aire en sus orillas, para que el punto final y su halo nunca se corten.
@MainActor @Suite("Curvas: el punto final no se corta")
struct CurveEdgeTests {
    @Test func sheetCurveKeepsHaloInside() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let readings = (0..<10).map { BodyMassReading(date: now.addingTimeInterval(Double($0) * 86_400), kilograms: 80 - Double($0)) }
        let size = CGSize(width: 300, height: BodyScrubChart.height)
        let points = BodyScrubChart.points(readings, in: size)
        let margin = CenitCurve.halo / 2
        for point in points {
            #expect(point.x >= margin && point.x <= size.width - margin)
            #expect(point.y >= margin && point.y <= size.height - margin)
        }
    }

    @Test func sparklineKeepsHaloInside() {
        let size = CGSize(width: 110, height: BodyStatTile.sparkHeight)
        let margin = CenitCurve.halo / 2
        for point in Sparkline.points([19.8, 19.6, 19.3, 18.9, 18.4], in: size) {
            #expect(point.x >= margin && point.x <= size.width - margin)
            #expect(point.y >= margin && point.y <= size.height - margin)
        }
    }

    @Test func tileCurveEndsHalfAHaloFromTheEdge() {
        #expect(BodyTile.curveX(1, width: 160) == 160 - CenitCurve.halo / 2)
        #expect(BodyTile.curveX(0, width: 160) == 0)
        #expect(BodyTile.curveX(2, width: 160) <= 160 - CenitCurve.halo / 2)
    }

    /// Cuerpo → Fuerza: la curva crece lo que falte para que la hoja mida lo mismo (sin blanco abajo).
    @Test func strengthGrowsToBodyHeight() {
        let air = HoyBodySheet.bottomAir
        #expect(HoyBodySheet.extra(current: 0, slack: 100 + air) == 100)
        // Ya estirada: sin sobrante, se queda igual (no oscila).
        #expect(HoyBodySheet.extra(current: 100, slack: air) == 100)
        // Sin espacio: no crece.
        #expect(HoyBodySheet.extra(current: 0, slack: 0) == 0)
    }
}
