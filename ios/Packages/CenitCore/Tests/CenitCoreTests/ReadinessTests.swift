import Foundation
import Testing
@testable import CenitCore

@Suite("Qué tan listo estás para subir")
struct ReadinessTests {
    private let linear = ProgressionRule.linear(increment: 2.5)
    private let start = Date(timeIntervalSince1970: 1_790_000_000)

    private func outcome(_ weight: Double, _ reps: [Int], target: Int = 8, rpe: Double? = nil, day: Int? = nil) -> ExerciseOutcome {
        ExerciseOutcome(targetWeight: weight, targetReps: target, plannedSets: reps.count, sets: reps.map { SetPerformance(weight: weight, reps: $0) },
                        date: day.map { start.addingTimeInterval(Double($0) * 86_400) }, rpes: reps.map { _ in rpe })
    }

    @Test("Completar al límite no sube; con reps de sobra, sí")
    func atLimit() {
        let hard = Progression.next(rule: linear, history: [outcome(80, [8, 8, 8], rpe: 10)], equipment: .standardBarbell)
        #expect(hard.change == .hold)
        #expect(hard.weight == 80)
        let easy = Progression.next(rule: linear, history: [outcome(80, [8, 8, 8], rpe: 7)], equipment: .standardBarbell)
        #expect(easy.weight == 82.5)
        // Sin esfuerzo registrado, como siempre: completar sube.
        #expect(Progression.next(rule: linear, history: [outcome(80, [8, 8, 8])], equipment: .standardBarbell).weight == 82.5)
    }

    @Test("Después de fallar con más peso, se confirma dos veces antes de volver a subir")
    func confirms() {
        let failed = outcome(82.5, [8, 7, 7]), good = outcome(80, [8, 8, 8])
        let once = Progression.next(rule: linear, history: [failed, good], equipment: .standardBarbell)
        #expect(once.change == .hold)
        #expect(once.reason.trigger == .confirmBeforeRetry(weight: 82.5))
        #expect(Progression.next(rule: linear, history: [failed, good, good], equipment: .standardBarbell).weight == 82.5)
    }

    @Test("Faltar por mucho baja un paso; por poco, repite")
    func stepsBack() {
        let far = Progression.next(rule: linear, history: [outcome(82.5, [7, 6, 5])], equipment: .standardBarbell)
        #expect(far.weight == 80)
        #expect(far.reason.trigger == .fellShort(missingReps: 2))
        #expect(Progression.next(rule: linear, history: [outcome(82.5, [8, 8, 7])], equipment: .standardBarbell).change == .hold)
    }

    @Test("Sin las reps de la rutina ni la fecha, no suma reps ni nota la pausa")
    func offUntilWired() {
        let small = outcome(12, [8, 8, 8], rpe: 8, day: 0)
        let off = Progression.next(rule: linear, history: [small], equipment: .standardDumbbells)
        #expect(off.change == .hold)
        #expect(off.reps == 8)
        let now = start.addingTimeInterval(40 * 86_400)
        let reps = Progression.next(rule: linear, history: [small], equipment: .standardDumbbells, context: ProgressionContext(plannedReps: 8))
        #expect(reps.change == .addReps)
        #expect(reps.reps == 9)
        let heavy = outcome(80, [8, 8, 8], rpe: 7, day: 0)
        let back = Progression.next(rule: linear, history: [heavy], equipment: .standardBarbell, context: ProgressionContext(plannedReps: 8, now: now))
        #expect(back.change == .decrease)
        #expect(back.weight < 80)
        #expect(back.weight >= 80 - 100 * Readiness.largestComeback - 2.5)
        // 38 días, el ejemplo del lienzo: 80 regresa con 72.5.
        #expect(Progression.next(rule: linear, history: [heavy], equipment: .standardBarbell,
                                 context: ProgressionContext(plannedReps: 8, now: start.addingTimeInterval(38 * 86_400))).weight == 72.5)
        // Esfuerzo dentro de la sesión, el otro ejemplo.
        #expect(Progression.adjustNextSet(plannedWeight: 80, lastWeight: 80, reps: 8, expectedRPE: 8, loggedRPE: 10, equipment: .standardBarbell).weight == 75)
        let soon = Progression.next(rule: linear, history: [heavy], equipment: .standardBarbell,
                                    context: ProgressionContext(plannedReps: 8, now: start.addingTimeInterval(14 * 86_400)))
        #expect(soon.weight == 82.5)
    }

    @Test("Por reserva nunca contradice lo que registraste, aunque las sesiones de antes digan otra cosa")
    func reserveAgrees() {
        let rule = ProgressionRule.reserve(reps: 8, targetRIR: 2, increment: 2.5)
        for last in stride(from: 6.0, through: 10, by: 0.5) {
            for before in stride(from: 6.0, through: 10, by: 0.5) {
                let p = Progression.next(rule: rule, history: [outcome(80, [8, 8, 8], rpe: before), outcome(80, [8, 8, 8], rpe: last)], equipment: .standardBarbell)
                if last >= 8 { #expect(p.weight <= 80) }
                if last <= 8 { #expect(p.weight >= 80) }
            }
        }
    }

    @Test("Por reserva sin esfuerzo registrado: dos sesiones completas también suben")
    func reserveWithoutEffort() {
        let rule = ProgressionRule.reserve(reps: 8, targetRIR: 2, increment: 2.5)
        let good = outcome(80, [8, 8, 8])
        #expect(Progression.next(rule: rule, history: [good], equipment: .standardBarbell).change == .hold)
        #expect(Progression.next(rule: rule, history: [good, good], equipment: .standardBarbell).weight == 82.5)
    }

    @Test("Cuentan todas tus sesiones: un buen día aislado no sube el peso; dos seguidos, sí")
    func wholeHistory() {
        let hard = outcome(80, [8, 8, 8], rpe: 10), easy = outcome(80, [8, 8, 8], rpe: 7.5)
        let once = Progression.next(rule: linear, history: [hard, hard, hard, easy], equipment: .standardBarbell)
        #expect(once.weight == 80)
        #expect(once.reason.trigger == .notReady(weight: 82.5))
        #expect(Progression.next(rule: linear, history: [hard, hard, hard, easy, easy, easy], equipment: .standardBarbell).weight == 82.5)
    }

    @Test("Faltar una rep no baja el peso, con esfuerzo registrado o sin él")
    func oneRepShort() {
        for rpe in [nil, 10.0] {
            #expect(Progression.next(rule: linear, history: [outcome(80, [8, 8, 7], rpe: rpe)], equipment: .standardBarbell).weight == 80)
        }
    }

    @Test("Dejar series sin hacer no sube ni cuenta como fallo, en las tres reglas")
    func leftEarly() {
        func partial(_ rpe: Double?) -> ExerciseOutcome {
            ExerciseOutcome(targetWeight: 80, targetReps: 8, plannedSets: 4, sets: Array(repeating: SetPerformance(weight: 80, reps: 8), count: 2), rpes: [rpe, rpe])
        }
        for rule in [linear, .doubleProgression(minReps: 8, maxReps: 8, increment: 2.5), .reserve(reps: 8, targetRIR: 2, increment: 2.5)] {
            for rpe in [nil, 6.0] {
                let p = Progression.next(rule: rule, history: [partial(rpe), partial(rpe), partial(rpe)], equipment: .standardBarbell)
                #expect(p.weight == 80)
                #expect(p.reason.trigger == .leftEarly(done: 2, planned: 4))
            }
        }
    }

    @Test("Si la última vez te sobró mucho, no estás estancado")
    func easyIsNotStalled() {
        func logs(last: Double) -> [ExerciseSessionLog] {
            [0, 7, 14, 21, 28].map { day in
                ExerciseSessionLog(date: start.addingTimeInterval(Double(day) * 86_400),
                                   sets: [EffortSet(weight: 80, reps: 8, rpe: day == 28 ? last : 7)])
            }
        }
        #expect(StagnationRule.detect(logs(last: 8)) != nil)
        #expect(StagnationRule.detect(logs(last: 7)) == nil)
    }

    @Test("Estancado pide 3 semanas, no solo 3 sesiones; que cueste menos cuenta como avance")
    func stagnation() {
        func log(_ day: Int, rpe: Double?) -> ExerciseSessionLog {
            ExerciseSessionLog(date: start.addingTimeInterval(Double(day) * 86_400), sets: [EffortSet(weight: 80, reps: 8, rpe: rpe)])
        }
        #expect(StagnationRule.detect([0, 3, 7, 10].map { log($0, rpe: 8) }) == nil)
        #expect(StagnationRule.detect([0, 7, 14, 21].map { log($0, rpe: 8) }) != nil)
        let easier = zip([0, 5, 10, 15, 20, 25], [9.5, 9.5, 9.5, 8, 7.5, 7]).map { log($0, rpe: $1) }
        #expect(StagnationRule.detect(easier) == nil)
    }
}
