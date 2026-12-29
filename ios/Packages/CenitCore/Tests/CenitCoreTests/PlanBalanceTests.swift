import Foundation
import Testing
@testable import CenitCore

@Suite("Entrenar: el equilibrio del plan")
struct PlanBalanceTests {
    typealias Balance = PlanBalance<String, String>
    let muscles = ["pecho", "espalda", "pierna", "hombro", "brazo", "core"]

    func routine(_ key: String, _ kind: String, times: Int, _ sets: [(String, Int)]) -> Balance.Routine {
        Balance.Routine(key: key, kind: kind, timesPerWeek: times, sets: sets.map { MuscleSets(muscle: $0.0, kind: kind, sets: $0.1) })
    }

    var plan: [Balance.Routine] {
        [routine("empuje", "empuje", times: 1, [("pecho", 7), ("hombro", 6), ("brazo", 6)]),
         routine("tiron", "tiron", times: 2, [("espalda", 12), ("brazo", 3)]),
         routine("pierna", "pierna", times: 1, [("pierna", 14), ("core", 3)]),
         routine("rapido", "rapido", times: 0, [("pecho", 3), ("core", 3)])]
    }

    @Test("Cuenta las series de cada rutina una vez por cada día que le toca; las que no tienen día no suman")
    func counts() {
        let balance = Balance(muscles: muscles, routines: plan, goal: 10)
        #expect(balance.count("pecho") == 7)
        #expect(balance.count("espalda") == 24)
        #expect(balance.count("brazo") == 12)
        #expect(balance.count("core") == 3)
        #expect(balance.shortMuscles == ["pecho", "hombro", "core"])
        #expect(balance.mostShort == "core")
        #expect(balance.dominantKind(of: "brazo") == "empuje", "Empate 6 a 6: el primero")
        #expect(balance.dominantKind(of: "espalda") == "tiron")
    }

    @Test("Ordena por lo que más le falta: primero la que llena el más corto, luego por series útiles")
    func ranking() {
        let balance = Balance(muscles: muscles, routines: plan, goal: 10)
        let ranked = balance.rank(plan)
        // Rápido y Pierna llenan core (el más corto); Rápido además suma a pecho.
        #expect(ranked.map(\.key) == ["rapido", "pierna", "empuje", "tiron"])
        #expect(ranked[0].muscle == "core" && ranked[0].fillsMostShort && ranked[0].gain == 6)
        // Empuje suma 3 a pecho y 4 a hombro (lo que falta para 10): 7 series útiles, al que más suma.
        let push = ranked.first { $0.key == "empuje" }!
        #expect(push.gain == 7 && push.muscle == "hombro")
        #expect(ranked.last?.gain == 0 && ranked.last?.muscle == nil)
    }
}

@Suite("Entrenar: asignar un día solo esa semana")
struct WeekAssignTests {
    let plan: [Int: String] = [1: "pierna", 2: "tiron", 4: "empuje", 6: "tiron"]

    @Test("Asignar pone la rutina en el descanso; los cambios se aplican en orden con los intercambios")
    func assign() {
        let assigned = WeekSwap.apply(plan, changes: [.assign(weekday: 5, key: "full")])
        #expect(assigned[5] == "full" && assigned[4] == "empuje")
        let mixed = WeekSwap.apply(plan, changes: [.assign(weekday: 5, key: "full"), .swap(from: 5, to: 7)])
        #expect(mixed[5] == nil && mixed[7] == "full")
        let cleared = WeekSwap.apply(plan, changes: [.assign(weekday: 5, key: "full"), .assign(weekday: 5, key: nil)])
        #expect(cleared[5] == nil)
        #expect(WeekSwap.apply(plan, changes: [.assign(weekday: 9, key: "full")]) == plan)
    }

    @Test("Solo un descanso de hoy en adelante y sin hacer")
    func rules() {
        #expect(WeekSwap.canAssign(5, plan: plan, todayWeekday: 4, done: [1, 2]))
        #expect(WeekSwap.canAssign(7, plan: plan, todayWeekday: 7, done: []))
        #expect(!WeekSwap.canAssign(4, plan: plan, todayWeekday: 4, done: []), "Ya tiene rutina")
        #expect(!WeekSwap.canAssign(3, plan: plan, todayWeekday: 4, done: []), "Ya pasó")
        #expect(!WeekSwap.canAssign(5, plan: plan, todayWeekday: 4, done: [5]), "Ya está hecho")
    }
}

@Suite("Programa: cómo sube un levantamiento")
struct LiftPathTests {
    func program(gain: Double?) -> Program {
        Program(id: "p", name: ProgramText("P"), weeksCount: 12, days: [],
                projection: gain.map { ProgramProjection(exerciseKey: "bench-press", referenceStart: 100, expectedGain: $0) })
    }

    @Test("De dónde empezó a dónde termina, redondeado, y dónde vas")
    func path() throws {
        let path = try #require(ProgramProjector.path(start: 92.5, current: 100, program: program(gain: 0.15)))
        #expect(abs(path.end - 106.375) < 0.001)
        #expect(path.fraction > 0.4 && path.fraction < 0.6)
        #expect(ProgramProjector.path(start: 92.5, current: 200, program: program(gain: 0.15))?.fraction == 1)
        #expect(ProgramProjector.path(start: 92.5, current: 100, program: program(gain: nil)) == nil)
        #expect(ProgramProjector.path(start: 0, current: 100, program: program(gain: 0.15)) == nil)
    }
}
