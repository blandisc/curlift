import CoreGraphics
import Foundation
import Testing
@testable import CenitDesign

/// Regla: una hoja mide lo que mide su contenido, también al encoger.
@Suite struct AltoDeHojaTests {
    @Test func alCerrarMasOpcionesLaHojaRegresaASuAlto() {
        var sheet = SheetHeight()
        let start = Date(timeIntervalSince1970: 0)
        sheet.fit(to: 500, now: start)
        for step in 1...3 {
            sheet.fit(to: 900, now: start.addingTimeInterval(Double(step) * 10))
            #expect(sheet.height == 900)
            sheet.fit(to: 500, now: start.addingTimeInterval(Double(step) * 10 + 5))
            #expect(sheet.height == 500)
        }
    }

    @Test func siElAltoVaYVieneSoloSeQuedaConElMayor() {
        var sheet = SheetHeight()
        let start = Date(timeIntervalSince1970: 0)
        for step in 0..<20 { sheet.fit(to: step.isMultiple(of: 2) ? 500 : 520, now: start.addingTimeInterval(Double(step) * 0.02)) }
        #expect(sheet.height == 520)
    }

    @Test func laQueNoSeAchicaSoloCrece() {
        var sheet = SheetHeight()
        let now = Date(timeIntervalSince1970: 0)
        sheet.fit(to: 300, keeping: true, now: now)
        #expect(sheet.height == 300)
        sheet.fit(to: 400, keeping: true, now: now)
        sheet.fit(to: 350, keeping: true, now: now.addingTimeInterval(5))
        #expect(sheet.height == 400)
    }
}
