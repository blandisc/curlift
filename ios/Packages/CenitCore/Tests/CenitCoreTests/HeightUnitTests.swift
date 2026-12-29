import Testing
import Foundation
@testable import CenitCore

/// La estatura en pies y pulgadas (con libras) se guarda en centímetros sin perderse al ir y volver.
@Suite struct HeightUnitTests {
    @Test func inchesSurviveTheRoundTrip() {
        for inches in HeightUnit.range(imperial: true) {
            let saved = HeightUnit.centimeters(inches, imperial: true)
            #expect(HeightUnit.shown(saved, imperial: true) == inches)
            // Verla en centímetros y regresar a libras no la mueve: mostrar no reescribe lo guardado.
            #expect(HeightUnit.shown(HeightUnit.centimeters(HeightUnit.shown(saved, imperial: false), imperial: false), imperial: true) == inches)
        }
    }

    @Test func centimetersStayAsTheyAre() {
        for centimeters in HeightUnit.range(imperial: false) {
            #expect(HeightUnit.shown(HeightUnit.centimeters(centimeters, imperial: false), imperial: false) == centimeters)
            #expect(HeightUnit.range(imperial: true).contains(HeightUnit.shown(Double(centimeters), imperial: true)))
        }
    }

    @Test func feetAndInches() {
        #expect(HeightUnit.shown(170, imperial: true) == 67)
        #expect(HeightUnit.feetAndInches(67) == (5, 7))
        #expect(HeightUnit.feetAndInches(72) == (6, 0))
        let english = Locale(identifier: "en_US")
        #expect(HeightUnit.label(67, imperial: true, locale: english) == "5 ft 7 in")
        #expect(HeightUnit.label(170, imperial: false, locale: english) == "170 cm")
    }
}
