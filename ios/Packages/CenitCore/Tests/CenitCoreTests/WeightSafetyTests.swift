import Foundation
import Testing
@testable import CenitCore

/// Miles de historiales inventados contra el motor de peso: lo que sugiere siempre es un peso posible y nunca un salto raro.
@Suite("El peso sugerido siempre tiene sentido")
struct WeightSafetyTests {
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    @Test("La tabla de fuerza baja con cada rep y nunca llega a cero, ni con 100")
    func tableStaysPositive() {
        var before = Double.infinity
        for reps in 1...100 {
            let percent = OneRepMax.rtsPercentage(reps: reps, rpe: 10)
            #expect(percent > 0 && percent < before, "\(reps) reps: \(percent) %")
            before = percent
            #expect(OneRepMax.value(.rts, weight: 20, reps: reps, rpe: 6) > 0)
        }
    }

    @Test("Series muy largas con peso: la fuerza estimada no sale negativa ni enorme")
    func longSets() throws {
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        for reps in [25, 30, 35, 40, 50, 60] {
            let history = (0..<4).map { day in
                ExerciseOutcome(targetWeight: 20, targetReps: reps, plannedSets: 3, sets: .init(repeating: SetPerformance(weight: 20, reps: reps), count: 3),
                                date: start.addingTimeInterval(Double(day) * 86_400 * 3), rpes: [8, 8, 9])
            }
            let strength = try #require(Readiness.strength(history, equipment: .free, context: ProgressionContext()))
            #expect(strength > 20 && strength.isFinite, "\(reps) reps: \(strength)")
            let reserve = Readiness.reserve(strength, weight: 20, reps: reps, equipment: .free, context: ProgressionContext())
            #expect(abs(reserve) < 8, "\(reps) reps dejan \(reserve) en reserva")
        }
    }

    @Test("Con cualquier historial: peso posible, reps de verdad y nunca sube de más", arguments: 0..<8)
    func anyHistory(seed: Int) {
        var dice = Dice(state: UInt64(seed) &* 7919 &+ 17)
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        let equipments: [LoadEquipment] = [.standardBarbell, .standardDumbbells, .standardPoundBarbell, .standardPoundDumbbells, .free,
                                           .stack(step: 5, minimum: 5, maximum: 100), .stack(step: 2.5, minimum: -60, maximum: nil)]
        for _ in 0..<1500 {
            let pick = Int.random(in: 0..<equipments.count, using: &dice)
            let equipment = equipments[pick], bodyweight = pick == 6
            let increment = [1.25, 2, 2.5, 5].randomElement(using: &dice)!
            let low = Int.random(in: 1...30, using: &dice), high = low + Int.random(in: 0...10, using: &dice)
            let rule: ProgressionRule = [.linear(increment: increment), .doubleProgression(minReps: low, maxReps: high, increment: increment),
                                         .reserve(reps: low, targetRIR: Double(Int.random(in: 0...4, using: &dice)), increment: increment)].randomElement(using: &dice)!
            var weight = equipment.rounded(Double.random(in: bodyweight ? -40...40 : 0...180, using: &dice))
            var day = 0.0
            var history: [ExerciseOutcome] = []
            for _ in 0..<Int.random(in: 1...12, using: &dice) {
                let target = Int.random(in: low...high, using: &dice), sets = Int.random(in: 1...5, using: &dice)
                let done = (0..<Int.random(in: 1...sets, using: &dice)).map { _ in
                    SetPerformance(weight: weight, reps: max(0, target + Int.random(in: -4...6, using: &dice)))
                }
                history.append(ExerciseOutcome(targetWeight: weight, targetReps: target, plannedSets: sets, sets: done, date: start.addingTimeInterval(day * 86_400),
                                               rpes: done.map { _ in Bool.random(using: &dice) ? Double.random(in: 6...10, using: &dice) : nil }))
                day += Double(Int.random(in: 1...45, using: &dice))
                if Bool.random(using: &dice) { weight = equipment.rounded(weight + increment) }
            }
            let context = ProgressionContext(bodyweight: bodyweight && Bool.random(using: &dice) ? 78 : nil, loadIsExtra: bodyweight,
                                             plannedReps: Bool.random(using: &dice) ? low : nil,
                                             now: Bool.random(using: &dice) ? start.addingTimeInterval(day * 86_400) : nil)
            let next = Progression.next(rule: rule, history: history, equipment: equipment, context: context)
            let last = history.last!, base = last.targetWeight
            let about = Comment(rawValue: "\(rule) · \(equipment) · \(context) · \(history) → \(next.weight) × \(next.reps)")
            #expect(next.weight.isFinite, about)
            #expect(next.reps >= 1 && next.reps <= max(high, last.targetReps) + Readiness.extraReps, about)
            if !bodyweight { #expect(next.weight >= 0, about) }
            // De una vez: un paso, lo que siga en ese equipo, o 10 % de la carga completa.
            let loaded = abs(base) + (equipment.barWeight ?? 0) + (context.bodyweight ?? 0)
            let step = max(increment, (equipment.next(above: base) ?? base) - base)
            #expect(next.weight <= base + max(step * 1.5, loaded * Readiness.largestIncrease) + 1e-6, about)
            let missed = last.sets.contains { $0.reps < last.targetReps }
            if case .linear = rule, missed { #expect(next.weight <= base + 1e-9, about) }
        }
    }
}
