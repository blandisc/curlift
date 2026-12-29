import Foundation
import Testing
@testable import CenitCore

@Suite("Resumen del Fin")
struct SummaryTests {
    @Test("Sesión completa: duración sin pausas, series, toneladas, récords con su antes y mejor serie")
    func complete() {
        var session = Fixture.session()
        Fixture.complete(&session, count: 10)
        session.pause(at: Fixture.at(25))
        session.resume(at: Fixture.at(30))
        Fixture.complete(&session, count: 11, from: 31)
        session.finish(at: Fixture.at(60))
        let summary = session.summary(health: WorkoutHealth(activeKilocalories: 412, averageHeartRate: 124, peakHeartRate: 162,
                                                            estimatedEffortScore: 7))
        #expect(summary.duration == 55 * 60)
        #expect(summary.workingSetsDone == 19)
        #expect(summary.workingSetsPlanned == 19)
        let expectedVolume: Double = 2400 + 1020 + 540 + 900 + 240 + 600 + 300 + 120
        #expect(summary.volume == expectedVolume)
        #expect(summary.tonnes == summary.volume / 1000)
        #expect(!summary.endedEarly)
        #expect(summary.countsAsCompleted)
        #expect(summary.effort == .hard)
        #expect(summary.highlights.map(\.name) == ["Press banca", "Press inclinado"])
        #expect(summary.highlights[0].previous == SetPerformance(weight: 97.5, reps: 6))
        #expect(summary.highlights[0].performance == SetPerformance(weight: 100, reps: 6))
        #expect(summary.highlights[1].previous == SetPerformance(weight: 32, reps: 10))
        let bench = summary.exercises[0]
        #expect(bench.best == SetPerformance(weight: 100, reps: 6))
        #expect(bench.sets.count == 6)
        #expect(bench.sets.filter(\.isRecord).count == 1)
        #expect(bench.workingDone == 4)
    }

    @Test("El esfuerzo elegido gana al estimado del reloj")
    func effortChoice() {
        var session = Fixture.session()
        session.finish(at: Fixture.at(5))
        #expect(session.summary(effort: .maxEffort, health: WorkoutHealth(estimatedEffortScore: 3)).effort == .maxEffort)
        #expect(session.summary().effort == nil)
    }

    @Test("Cinco niveles de esfuerzo y su mapeo a Salud")
    func effortLevels() {
        #expect(EffortLevel.allCases.map(\.rpe) == [6, 7, 8, 9, 10])
        #expect(EffortLevel.allCases.map(\.repsInReserve) == [4, 3, 2, 1, 0])
        #expect(EffortLevel.allCases.map(\.healthEffortScore) == [3, 5, 7, 8, 10])
        for level in EffortLevel.allCases {
            #expect(EffortLevel(healthEffortScore: level.healthEffortScore) == level)
            #expect(EffortLevel(rpe: level.rpe) == level)
        }
        #expect(EffortLevel(healthEffortScore: 1) == .easy)
        #expect(EffortLevel(healthEffortScore: 6) == .good)
        #expect(EffortLevel(healthEffortScore: 9) == .maxEffort)
        #expect(EffortLevel.easy < EffortLevel.maxEffort)
    }

    @Test("Cumplimiento: 70 % de las series de trabajo")
    func compliance() {
        #expect(Compliance.sessionCounts(workingDone: 14, workingPlanned: 19))
        #expect(!Compliance.sessionCounts(workingDone: 13, workingPlanned: 19))
        #expect(Compliance.sessionCounts(workingDone: 7, workingPlanned: 10))
        #expect(!Compliance.sessionCounts(workingDone: 0, workingPlanned: 0))
        #expect(Compliance.ratio(completed: 3, planned: 4) == 0.75)
    }
}

@Suite("Tipos de serie y origen")
struct SetKindTests {
    @Test("Tipos de serie")
    func kinds() {
        #expect(SetKind.allCases.count == 11)
        #expect(!SetKind.warmup.isWorking)
        #expect(SetKind.unilateral.isWorking)
        #expect(SetKind.timed.isTimed)
        #expect(!SetKind.timed.countsForRecords)
        #expect(SetSide.allCases == [.both, .left, .right])
    }

    @Test("Origen de las reps: valores crudos estables y alias de la fase 1")
    func repSource() {
        #expect(RepSource.allCases.map(\.rawValue) == ["manual", "watchAuto", "autoConfirmed", "autoCorrected", "imported", "agent"])
        #expect(RepSource(rawValue: "autoConfirmed") == .watchConfirmed)
        #expect(RepSource.watchAutomatic.needsReview)
        #expect(RepSource.watchCorrected.isFromWatch)
        #expect(!RepSource.agent.isFromWatch)
    }

    @Test("Drop solo guarda tramos si es drop")
    func dropWeights() {
        #expect(SetSpec(kind: .normal, weight: 25, reps: 12, dropWeights: [15]).dropWeights.isEmpty)
        #expect(SetSpec.drop(25, reps: 12, then: [15, 10]).segmentCount == 3)
    }
}

@Suite("Registro de cambios por agentes")
struct AgentChangeTests {
    let routine = EntityRef(kind: "routineExercise", id: "push-b/incline-db")

    @Test("El inverso deshace en orden contrario")
    func undo() {
        let edits: [AgentEdit] = [
            .update(entity: routine, field: "targetWeight", from: .number(32), to: .number(34)),
            .create(entity: EntityRef(kind: "set", id: "x"), snapshot: .object(["reps": .number(10)])),
        ]
        let change = AgentChange(date: Fixture.start, actor: .localModel(name: "Foundation Models"), tool: "routine.updateSet", edits: edits)
        #expect(change.magnitude == .small)
        #expect(change.status == .applied)
        #expect(!change.requiresConfirmation)
        #expect(change.undo == [
            .delete(entity: EntityRef(kind: "set", id: "x"), snapshot: .object(["reps": .number(10)])),
            .update(entity: routine, field: "targetWeight", from: .number(34), to: .number(32)),
        ])
        #expect(edits[0].inverse.inverse == edits[0])
    }

    @Test("Grande: borrar, crear una rutina o más de 3 ediciones; pide confirmación si es de un agente")
    func magnitude() {
        let delete = AgentChange(date: Fixture.start, actor: .externalModel(provider: "deepseek", model: "chat"), tool: "routine.delete",
                                 edits: [.delete(entity: routine, snapshot: .null)])
        #expect(delete.magnitude == .large)
        #expect(delete.requiresConfirmation)
        #expect(delete.status == .proposed)
        let many = Array(repeating: AgentEdit.update(entity: routine, field: "reps", from: .number(8), to: .number(10)), count: 4)
        #expect(AgentChange.classify(many) == .large)
        #expect(AgentChange.classify([.create(entity: EntityRef(kind: "routine", id: "r"), snapshot: .null)]) == .large)
        let byUser = AgentChange(date: Fixture.start, actor: .user, tool: "routine.delete", edits: [.delete(entity: routine, snapshot: .null)])
        #expect(!byUser.requiresConfirmation)
        #expect(byUser.status == .applied)
    }
}

@Suite("Esquema estable (Codable)")
struct SchemaTests {
    func roundTrip<T: Codable & Equatable>(_ value: T) throws -> T {
        try JSONDecoder().decode(T.self, from: JSONEncoder().encode(value))
    }

    @Test("Una sesión a medias (con drop abierto y descanso por serie) sobrevive a guardar y leer")
    func sessionRoundTrip() throws {
        var session = Fixture.session()
        session.setRest(.heartRateBelow(bpm: 110), scope: .thisSet)
        Fixture.complete(&session, count: 20)
        session.logCurrent(SetEntry(weight: 25, reps: 12, rpe: 9, source: .watchConfirmed), at: Fixture.at(70))
        let decoded = try roundTrip(session)
        #expect(decoded == session)
        #expect(decoded.currentWeight == 15)
        #expect(decoded.inProgress?.rpe == 9)
    }

    @Test("Las series como llave se escriben como texto legible")
    func setRefKey() throws {
        let prefs = RestPreferences(bySet: [SetRef(slot: "bench", index: 2): .manual])
        let json = String(decoding: try JSONEncoder().encode(prefs), as: UTF8.self)
        #expect(json.contains("\"bench#2\""))
        #expect(try roundTrip(prefs) == prefs)
        #expect(SetRef(codingKey: SetRef(slot: "a#b", index: 3).codingKey) == SetRef(slot: "a#b", index: 3))
    }

    @Test("Resumen, propuesta y cambio de agente son serializables")
    func others() throws {
        var session = Fixture.session()
        Fixture.complete(&session, count: 21)
        session.finish(at: Fixture.at(50))
        let summary = session.summary(effort: .veryHard)
        #expect(try roundTrip(summary) == summary)
        let proposal = Progression.next(rule: .linear(increment: 2.5),
                                        history: [ExerciseOutcome(targetWeight: 100, targetReps: 5, plannedSets: 1,
                                                                  sets: [SetPerformance(weight: 100, reps: 5)])],
                                        equipment: .standardBarbell)
        #expect(try roundTrip(proposal) == proposal)
        let change = AgentChange(date: Fixture.start, actor: .externalModel(provider: "deepseek", model: "chat"), tool: "plan.move",
                                 edits: [.update(entity: EntityRef(kind: "programDay", id: "d1"), field: "date",
                                                 from: .string("2026-10-26"), to: .array([.bool(true), .null]))])
        #expect(try roundTrip(change) == change)
    }
}
