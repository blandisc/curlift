import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

@MainActor
@Suite("Decisiones del 8 dic")
struct DecisionesOchoDicTests {
    private func model() throws -> SessionModel {
        let context = try makeFreshContext()
        let routine = try #require(StarterRoutine(goal: .muscle).materialize(weekdays: [5], in: context))
        return SessionModel(routine: routine, context: context, clock: TestClock(canvasToday))
    }

    @Test("PC-A: con tu peso, 0 se lee «Tu peso» y la ayuda lleva signo menos")
    func ownWeightText() {
        #expect(SessionText.weight(0, bodyweight: true) == SessionText.ownWeight)
        #expect(SessionText.mass(0, bodyweight: true) == SessionText.ownWeight)
        #expect(SessionText.weight(10, bodyweight: true).hasPrefix("+"))
        #expect(!SessionText.weight(-25, bodyweight: true).hasPrefix("+"))
        #expect(SessionText.weight(0, bodyweight: false) != SessionText.ownWeight)
    }

    @Test("DM-A: dos mancuernas se leen «2× 20» (TJ-2: igual que en el número grande)")
    func pairWeight() {
        #expect(SessionText.pairWeight(20).hasPrefix("2× "))
    }

    @Test("BT-A: en el descanso el principal empieza la serie y no la marca")
    func restStartsSet() throws {
        let m = try model()
        if m.editor != .keypad { m.toggle(.keypad) }
        m.key(.digit(2), decimalSeparator: "."); m.key(.digit(0), decimalSeparator: ".")
        m.primaryAction()
        #expect(m.session.logs.count == 1)
        #expect(m.isResting)
        let ref = try #require(m.current)
        #expect(SessionText.primary(model: m) == String(localized: "Saltar descanso · serie \(m.setNumber(ref))"))
        m.primaryAction()
        #expect(!m.isResting)
        #expect(m.session.logs.count == 1)
    }

    @Test("CV-A: el curl 21 trae la forma puesta")
    func fixedForm() {
        #expect(FixedForm.of("curl-21s")?.reps == 21)
        #expect(FixedForm.of("bench-press") == nil)
    }
}
