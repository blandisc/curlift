import Foundation
import Testing
@testable import CenitCore

/// Con tu peso, el peso lleva signo; menos ayuda de la máquina es progresar.
@Suite("Progresión con ayuda de la máquina")
struct AssistedProgressionTests {
    /// La torre de la ayuda: de −150 a 0 en pasos de 2.5 (sin cinturón de lastre).
    let assist = LoadEquipment.stack(step: 2.5, minimum: -150, maximum: 0)
    /// Con cinturón: de −150 hacia arriba.
    let belt = LoadEquipment.stack(step: 2.5, minimum: -150, maximum: nil)

    func outcome(_ weight: Double, _ reps: [Int], target: Int, rpe: Double? = nil) -> ExerciseOutcome {
        ExerciseOutcome(targetWeight: weight, targetReps: target, plannedSets: reps.count,
                        sets: reps.map { SetPerformance(weight: weight, reps: $0) }, rpes: reps.map { _ in rpe })
    }

    @Test("Lineal: −25 sube a −22.5 (menos ayuda)")
    func linearUp() {
        let p = Progression.next(rule: .linear(increment: 2.5), history: [outcome(-25, [8, 8, 8], target: 8)], equipment: belt)
        #expect(p.change == .increase)
        #expect(p.weight == -22.5)
        #expect(p.delta == 2.5)
    }

    @Test("Doble progresión: arriba del rango quita ayuda; −2.5 llega a tu peso")
    func doubleUp() {
        let rule = ProgressionRule.doubleProgression(minReps: 6, maxReps: 10, increment: 2.5)
        #expect(Progression.next(rule: rule, history: [outcome(-25, [10, 10], target: 10)], equipment: assist).weight == -22.5)
        #expect(Progression.next(rule: rule, history: [outcome(-2.5, [10, 10], target: 10)], equipment: assist).weight == 0)
    }

    @Test("Tres fallas: la descarga agrega ayuda (−25 → −27.5), no la quita")
    func linearDeload() {
        let miss = outcome(-25, [8, 6, 5], target: 8)
        let p = Progression.next(rule: .linear(increment: 2.5), history: [miss, miss, miss], equipment: belt)
        #expect(p.change == .decrease)
        #expect(p.weight == -27.5)
        #expect(Progression.lighter(100, by: 0.1) == 90)
        #expect(Progression.lighter(-25, by: 0.1) == -27.5)
    }

    @Test("Por esfuerzo sin peso corporal: muy duro con tu peso baja a la ayuda")
    func reserveStepIntoAssist() {
        let rule = ProgressionRule.reserve(reps: 8, targetRIR: 2, increment: 2.5)
        let hard = outcome(0, [8, 8], target: 8, rpe: 10)
        let p = Progression.next(rule: rule, history: [hard], equipment: belt, context: ProgressionContext(loadIsExtra: true))
        #expect(p.change == .decrease)
        #expect(p.weight == -2.5)
        let easy = outcome(-25, [8, 8], target: 8, rpe: 6)
        let up = Progression.next(rule: rule, history: [easy], equipment: belt, context: ProgressionContext(loadIsExtra: true))
        #expect(up.weight == -22.5)
    }

    @Test("El esfuerzo manda: muy duro con ayuda agrega ayuda")
    func adjustNextSetAssisted() {
        let p = Progression.adjustNextSet(plannedWeight: -20, lastWeight: -20, reps: 8, expectedRPE: 8, loggedRPE: 10, equipment: belt)
        #expect(p.change == .decrease)
        #expect(p.weight < -20)
    }
}
