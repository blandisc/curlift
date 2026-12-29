import Foundation
import Testing
@testable import CenitCore

@Suite("Equipo y redondeo")
struct EquipmentTests {
    @Test("Barra estándar: pasos de 2.5 y empate hacia abajo")
    func barbell() {
        let bar = LoadEquipment.standardBarbell
        #expect(bar.rounded(101) == 100)
        #expect(bar.rounded(101.25) == 100)
        #expect(bar.rounded(101.3) == 102.5)
        #expect(bar.rounded(101, .up) == 102.5)
        #expect(bar.next(above: 100) == 102.5)
        // El peso son los discos, sin la barra: 0 es la barra sola.
        #expect(bar.next(below: 0) == nil)
        #expect(bar.next(below: 20) == 17.5)
        #expect(bar.rounded(-3) == 0)
    }

    @Test("Barra con pocos discos: solo lo que se puede armar")
    func limitedPlates() {
        let bar = LoadEquipment.barbell(bar: 20, plates: [PlateStock(weight: 20, pairs: 1), PlateStock(weight: 10, pairs: 1),
                                                          PlateStock(weight: 5, pairs: 1)])
        #expect(bar.achievableWeights == [0, 10, 20, 30, 40, 50, 60, 70])
        #expect(bar.rounded(65) == 60)
        #expect(bar.rounded(85) == 70)
        #expect(bar.next(above: 70) == nil)
    }

    @Test("Mancuernas de 2 en 2")
    func dumbbells() {
        let db = LoadEquipment.standardDumbbells
        #expect(db.rounded(34.5) == 34)
        #expect(db.rounded(35) == 34)
        #expect(db.rounded(35, .up) == 36)
        #expect(db.next(above: 50) == nil)
    }

    @Test("Torre de máquina sin máximo")
    func stack() {
        let stack = LoadEquipment.stack(step: 5, minimum: 5, maximum: nil)
        #expect(stack.rounded(37) == 35)
        #expect(stack.rounded(37, .up) == 40)
        #expect(stack.rounded(37.5) == 35)
        #expect(stack.next(above: 35) == 40)
        #expect(stack.next(below: 37) == 35)
        #expect(stack.next(below: 5) == nil)
        #expect(LoadEquipment.free.rounded(33.3) == 33.3)
    }
}

@Suite("Progresión determinista")
struct ProgressionTests {
    func outcome(_ weight: Double, _ reps: [Int], target: Int, planned: Int? = nil) -> ExerciseOutcome {
        ExerciseOutcome(targetWeight: weight, targetReps: target, plannedSets: planned ?? reps.count,
                        sets: reps.map { SetPerformance(weight: weight, reps: $0) })
    }

    @Test("Lineal en barra: sube 2.5 kg con su porqué")
    func linearBarbell() {
        let p = Progression.next(rule: .linear(increment: 2.5), history: [outcome(97.5, [6, 6, 6, 6], target: 6)],
                                 equipment: .standardBarbell)
        #expect(p.change == .increase)
        #expect(p.weight == 100)
        #expect(p.delta == 2.5)
        #expect(p.reason.trigger == .allSetsHitTarget(reps: 6))
        #expect(p.reason.input.count == 4)
    }

    @Test("Lineal en mancuernas: el +2.5 se vuelve 'sube 2 kg'")
    func linearDumbbells() {
        let p = Progression.next(rule: .linear(increment: 2.5), history: [outcome(32, [10, 10, 10], target: 10)],
                                 equipment: .standardDumbbells)
        #expect(p.weight == 34)
        #expect(p.delta == 2)
        #expect(p.reason.unroundedWeight == 34.5)
    }

    @Test("Si el redondeo deja el mismo peso, sube al siguiente que existe")
    func roundingNeverHolds() {
        let p = Progression.next(rule: .linear(increment: 1), history: [outcome(32, [10, 10, 10], target: 10)],
                                 equipment: .standardDumbbells)
        #expect(p.weight == 34)
        #expect(p.change == .increase)
    }

    @Test("En el peso máximo no hay a dónde subir")
    func equipmentLimit() {
        let p = Progression.next(rule: .linear(increment: 2), history: [outcome(50, [10, 10], target: 10)],
                                 equipment: .standardDumbbells)
        #expect(p.change == .hold)
        #expect(p.weight == 50)
        #expect(p.reason.trigger == .equipmentLimit)
    }

    @Test("Una serie corta: se mantiene; tres sesiones seguidas al mismo peso: baja 10 %")
    func linearMisses() {
        let miss = outcome(100, [6, 6, 5, 4], target: 6)
        let one = Progression.next(rule: .linear(increment: 2.5), history: [miss], equipment: .standardBarbell)
        #expect(one.change == .hold)
        #expect(one.reason.trigger == .missedTarget(consecutiveMisses: 1))
        let three = Progression.next(rule: .linear(increment: 2.5), history: [miss, miss, miss], equipment: .standardBarbell)
        #expect(three.change == .decrease)
        #expect(three.weight == 90)
        #expect(three.reason.trigger == .deloadAfterMisses(consecutiveMisses: 3, fraction: 0.1))
        let mixed = Progression.next(rule: .linear(increment: 2.5), history: [outcome(97.5, [5], target: 6), miss, miss],
                                     equipment: .standardBarbell)
        #expect(mixed.change == .hold)
    }

    @Test("Faltó una serie completa: no cuenta como completado")
    func missingSet() {
        let p = Progression.next(rule: .linear(increment: 2.5), history: [outcome(100, [6, 6, 6], target: 6, planned: 4)])
        #expect(p.change == .hold)
    }

    @Test("Doble progresión: tope del rango sube y vuelve al mínimo; si no, una rep más")
    func doubleProgression() {
        let rule = ProgressionRule.doubleProgression(minReps: 8, maxReps: 10, increment: 2)
        let top = Progression.next(rule: rule, history: [outcome(20, [10, 10, 10], target: 8)], equipment: .standardDumbbells)
        #expect(top.change == .increase)
        #expect(top.weight == 22)
        #expect(top.reps == 8)
        let mid = Progression.next(rule: rule, history: [outcome(20, [10, 9, 8], target: 8)])
        #expect(mid.change == .addReps)
        #expect(mid.weight == 20)
        #expect(mid.reps == 9)
        #expect(mid.reason.trigger == .belowTopOfRange(lowestReps: 8, maxReps: 10))
        let low = Progression.next(rule: rule, history: [outcome(20, [7, 7, 6], target: 8)])
        #expect(low.reps == 8)
    }

    @Test("Sin historial se mantiene y lo dice")
    func noHistory() {
        let p = Progression.next(rule: .linear(increment: 2.5), history: [])
        #expect(p.reason.trigger == .noHistory)
        #expect(p.change == .hold)
    }

    @Test("El esfuerzo manda: 2 puntos arriba baja, 1 punto mantiene")
    func effort() {
        let down = Progression.adjustNextSet(plannedWeight: 100, lastWeight: 100, reps: 5, expectedRPE: 8, loggedRPE: 10,
                                             equipment: .standardBarbell)
        #expect(down.change == .decrease)
        #expect(down.weight == 95)
        let hold = Progression.adjustNextSet(plannedWeight: 102.5, lastWeight: 100, reps: 5, expectedRPE: 8, loggedRPE: 9)
        #expect(hold.weight == 100)
        let same = Progression.adjustNextSet(plannedWeight: 102.5, lastWeight: 100, reps: 5, expectedRPE: 8, loggedRPE: 8)
        #expect(same.weight == 102.5)
        #expect(same.change == .hold)
    }

    @Test("Sustituto: historial propio, luego linaje, luego tabla curada, y si no, nada")
    func substitute() {
        let own = Substitute.suggest(SubstituteInput(targetReps: 10, originalWeight: 34,
                                                     substituteHistory: [SetPerformance(weight: 60, reps: 10)]))
        #expect(own.weight == 60)
        #expect(!own.isEstimate)
        let lineage = Substitute.suggest(SubstituteInput(targetReps: 12, originalWeight: 100, originalOneRepMax: 120,
                                                         substituteOneRepMax: 210), equipment: .stack(step: 5, minimum: 10, maximum: nil))
        #expect(lineage.weight == 175)
        #expect(lineage.isEstimate)
        let curated = Substitute.suggest(SubstituteInput(targetReps: 10, originalWeight: 100, curatedRatio: 0.35),
                                         equipment: .standardDumbbells)
        #expect(curated.weight == 34)
        #expect(curated.source == .curatedRatio(ratio: 0.35))
        let none = Substitute.suggest(SubstituteInput(targetReps: 12, originalWeight: 100))
        #expect(none.weight == nil)
        #expect(none.source == .noData)
    }
}
