import Testing
@testable import CenitMotion

/// La corona salta como el iPhone en ese ejercicio y siempre en pasos enteros desde el peso de ahora.
struct CrownWeightTests {
    @Test("Mancuernas de 2 en 2 saltan 2 kg; sin dato, 2.5 kg o 5 lb")
    func stepFromPhone() {
        #expect(CrownWeight.step(kilograms: 2, pounds: false) == 2)
        #expect(CrownWeight.step(kilograms: 1, pounds: false) == 1)
        #expect(CrownWeight.step(kilograms: nil, pounds: false) == 2.5)
        #expect(CrownWeight.step(kilograms: nil, pounds: true) == 5)
        #expect(CrownWeight.step(kilograms: 2.26796185, pounds: true) == 5)
    }

    @Test("Un peso fuera de la cuadrícula salta un paso entero, nunca décimas")
    func wholeSteps() {
        #expect(CrownWeight.value(start: 22.7, notches: 1, step: 2) == 24.7)
        #expect(CrownWeight.value(start: 22.7, notches: 0.4, step: 2) == 22.7)
        #expect(CrownWeight.value(start: 3, notches: -5, step: 2) == 0)
    }
}
