import Foundation
import Testing
@testable import CenitCore

@Suite("Estancamiento")
struct StagnationTests {
    private let start = Date(timeIntervalSince1970: 1_790_000_000)

    private func log(_ week: Int, _ weight: Double, _ reps: [Int], rpe: Double? = nil) -> ExerciseSessionLog {
        ExerciseSessionLog(date: start.addingTimeInterval(Double(week) * 7 * 86_400),
                           sets: reps.map { EffortSet(weight: weight, reps: $0, rpe: rpe) })
    }

    @Test("Tres sesiones sin subir el e1RM ni las reps al mismo peso: estancado")
    func threeFlatSessions() throws {
        let logs = [log(0, 100, [6, 6, 6]), log(1, 100, [6, 6, 5]), log(2, 100, [6, 5, 5]), log(3, 100, [6, 6, 6])]
        let found = try #require(StagnationRule.detect(logs))
        #expect(found.sessions == 3)
        #expect(found.lastImprovement == logs[0].date)
        #expect(found.best == SetPerformance(weight: 100, reps: 6))
        #expect(found.lastTop == SetPerformance(weight: 100, reps: 6))
    }

    @Test("Dos sesiones sin mejora todavía no cuentan")
    func twoAreNotEnough() {
        let logs = [log(0, 100, [6, 6, 6]), log(1, 100, [6, 6, 5]), log(2, 100, [6, 5, 5])]
        #expect(StagnationRule.detect(logs) == nil)
    }

    @Test("Una rep más al mismo peso es mejora y reinicia la cuenta")
    func moreRepsAtSameWeightResets() {
        let logs = [log(0, 100, [6, 6, 6]), log(1, 100, [6, 6, 6]), log(2, 100, [7, 6, 6]), log(3, 100, [6, 6, 6]),
                    log(4, 100, [6, 6, 6])]
        #expect(StagnationRule.detect(logs) == nil)
        let more = logs + [log(5, 100, [6, 6, 6])]
        let found = StagnationRule.detect(more)
        #expect(found?.sessions == 3)
        #expect(found?.lastImprovement == logs[2].date)
    }

    @Test("Subir de peso con el e1RM más alto es mejora")
    func heavierIsProgress() {
        let logs = [log(0, 100, [6, 6, 6]), log(1, 100, [6, 6, 6]), log(2, 100, [6, 6, 6]), log(3, 102.5, [6, 6, 6])]
        #expect(StagnationRule.detect(logs) == nil)
    }

    @Test("Menos reps al mismo peso no es mejora")
    func fewerRepsAreNotProgress() {
        let logs = [log(0, 100, [6]), log(1, 100, [6]), log(2, 100, [5]), log(3, 100, [6])]
        #expect(StagnationRule.detect(logs)?.sessions == 3)
    }

    @Test("Que cueste lo mismo o más no es avance; que cueste menos, sí")
    func effort() {
        let same = [log(0, 100, [6, 6], rpe: 8), log(1, 100, [6, 6], rpe: 8), log(2, 100, [6, 6], rpe: 9), log(3, 100, [6, 6], rpe: 9)]
        #expect(StagnationRule.detect(same)?.sessions == 3)
        let easier = [log(0, 100, [6, 6], rpe: 9), log(1, 100, [6, 6], rpe: 9), log(2, 100, [6, 6], rpe: 8), log(3, 100, [6, 6], rpe: 7)]
        #expect(StagnationRule.detect(easier) == nil)
    }

    @Test("Sin series con peso no hay estancamiento; el orden de entrada no importa")
    func emptyAndOrder() {
        #expect(StagnationRule.detect([]) == nil)
        #expect(StagnationRule.detect([log(0, 0, [10]), log(1, 0, [10]), log(2, 0, [10]), log(3, 0, [10])]) == nil)
        let logs = [log(3, 100, [6]), log(1, 100, [6]), log(0, 100, [6]), log(2, 100, [6])]
        #expect(StagnationRule.detect(logs)?.lastImprovement == start)
    }

    @Test("Se puede pedir otra ventana (4 sesiones)")
    func customWindow() {
        let logs = [log(0, 100, [6]), log(1, 100, [6]), log(2, 100, [6]), log(3, 100, [6])]
        #expect(StagnationRule.detect(logs, sessions: 4) == nil)
        #expect(StagnationRule.detect(logs + [log(4, 100, [6])], sessions: 4)?.sessions == 4)
    }
}
