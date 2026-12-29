import Foundation
import Testing
@testable import CenitCore

@Suite("Calentamiento sugerido")
struct WarmupPlannerTests {
    let bar = LoadEquipment.standardBarbell

    @Test("Primer ejercicio con barra: 40 % × 8, 60 % × 5 y 80 % × 3, redondeado a discos")
    func firstLift() {
        let squat = WarmupPlanner.Candidate(id: "squat", sets: [.work(100, reps: 5), .work(100, reps: 5)], equipment: bar)
        let sets = WarmupPlanner.warmups(for: squat, isFirstHeavy: true)
        // Los discos (sin la barra de 20): el porcentaje se saca del total. 100 de discos son 120: 48, 72 y 96 de total.
        #expect(sets.map(\.weight) == [27.5, 52.5, 75])
        #expect(sets.map(\.reps) == [8, 5, 3])
        #expect(sets.allSatisfy { $0.kind == .warmup && !$0.kind.isWorking })
        // 102.5 de discos (122.5 de total): 29 → 30, 53.5 → 52.5 y 78 → 77.5 (a discos de 1.25 por lado).
        let odd = WarmupPlanner.Candidate(id: "s", sets: [.work(102.5, reps: 5)], equipment: bar)
        #expect(WarmupPlanner.warmups(for: odd, isFirstHeavy: true).map(\.weight) == [30, 52.5, 77.5])
    }

    @Test("Nunca baja de la barra sola ni repite peso; lo ligero, lo que ya trae calentamiento y las mancuernas, nada")
    func limits() {
        let light = WarmupPlanner.Candidate(id: "l", sets: [.work(45, reps: 5)], equipment: bar)
        #expect(WarmupPlanner.warmups(for: light, isFirstHeavy: true).map(\.weight) == [5, 20, 32.5])
        let tiny = WarmupPlanner.Candidate(id: "t", sets: [.work(15, reps: 5)], equipment: bar)
        #expect(WarmupPlanner.warmups(for: tiny, isFirstHeavy: true).isEmpty)
        let ready = WarmupPlanner.Candidate(id: "r", sets: [.warmup(60, reps: 5), .work(100, reps: 5)], equipment: bar)
        #expect(WarmupPlanner.warmups(for: ready, isFirstHeavy: true).isEmpty)
        let dumbbells = WarmupPlanner.Candidate(id: "d", sets: [.work(34, reps: 10)], equipment: .standardDumbbells)
        #expect(WarmupPlanner.warmups(for: dumbbells, isFirstHeavy: true).isEmpty)
        let dips = WarmupPlanner.Candidate(id: "f", sets: [.work(60, reps: 8)], equipment: bar, isBodyweight: true)
        #expect(WarmupPlanner.warmups(for: dips, isFirstHeavy: true).isEmpty)
    }

    @Test("En la sesión: el primero pesado lleva la completa; los demás, 60 % y 80 %")
    func session() {
        let plan = WarmupPlanner.suggest([
            .init(id: "bench", sets: [.warmup(60, reps: 5), .work(100, reps: 6)], equipment: bar),
            .init(id: "incline", sets: [.work(34, reps: 10)], equipment: .standardDumbbells),
            .init(id: "row", sets: [.work(80, reps: 8)], equipment: bar),
        ])
        #expect(plan.keys.sorted() == ["row"])
        #expect(plan["row"]?.map(\.weight) == [40, 60])
        #expect(plan["row"]?.map(\.reps) == [5, 3])
    }

    @Test("Insertar en la sesión: solo en un ejercicio sin tocar, al principio, y no cuentan como de trabajo")
    func insert() {
        var session = WorkoutSession(routineName: "Pierna", exercises: [
            SessionExercise(exerciseID: "squat", name: "Sentadilla", sets: [.work(100, reps: 5), .work(100, reps: 5)]),
            SessionExercise(exerciseID: "row", name: "Remo", sets: [.work(80, reps: 8)]),
        ], startedAt: ProgramFixture.today)
        let warmups = WarmupPlanner.warmups(for: .init(id: "squat", sets: session.exercises[0].sets, equipment: bar), isFirstHeavy: true)
        let inserted = session.insertWarmups(warmups, into: "squat")
        #expect(inserted)
        #expect(session.current == SetRef(slot: "squat", index: 0))
        #expect(session.exercises[0].sets.map(\.kind) == [.warmup, .warmup, .warmup, .normal, .normal])
        #expect(session.exercises[0].workingSetCount == 2)
        session.logCurrent(.target(session.spec(SetRef(slot: "squat", index: 0))!), at: ProgramFixture.today)
        // Ya se tocó: no se vuelve a insertar.
        let again = session.insertWarmups(warmups, into: "squat")
        #expect(!again)
        // "Calentamiento sugerido" apagado: los que faltan quedan saltados.
        session.setWarmupsSkipped(true)
        #expect(session.status(of: SetRef(slot: "squat", index: 1)) == .skipped)
        #expect(session.current == SetRef(slot: "squat", index: 3))
    }
}
