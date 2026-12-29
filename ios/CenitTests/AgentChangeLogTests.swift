import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitActivity
@testable import Cenit

@MainActor
private func routine(_ key: String, _ context: ModelContext) throws -> Routine {
    try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
}

@MainActor
private func hoy(_ context: ModelContext, now: Date = canvasToday) throws -> HoyData {
    HoyData(now: now, routines: try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
            workouts: try context.fetch(FetchDescriptor<Workout>()), program: ProgramStore.active(in: context))
}

/// El lunes 19 de octubre de 2026 a las 8:00 (la semana del diseño).
private let canvasMonday = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 10, day: 19, hour: 8))!

// MARK: - 3. Registro de cambios de agentes

@MainActor
@Suite("Registro de cambios de agentes")
struct AgentChangeLogTests {
    let agent = AgentActor.localModel(name: "apple-on-device")

    @Test("Guardar y listar: el más reciente primero; solo los de agentes en agentChanges")
    func saveAndList() throws {
        let context = try makeContext()
        let log = PersistentAgentChangeLog(context: context)
        let first = AgentChange(date: canvasToday, actor: agent, tool: "routine.rename",
                                edits: [.update(entity: EntityRef(kind: "routine", id: Seed.pushKey), field: "name",
                                                from: .string("Empuje B"), to: .string("Empuje fuerte"))])
        let mine = AgentChange(date: canvasToday.addingTimeInterval(60), actor: .user, tool: "routine.rename", edits: [])
        log.record(first)
        log.record(mine)
        #expect(log.all().map(\.id) == [mine.id, first.id])
        #expect(log.agentChanges() == [first])
        let record = try #require(log.record(id: first.id))
        #expect(record.actorKind == "localModel")
        #expect(record.status == .applied)
        #expect(try context.fetchCount(FetchDescriptor<AgentChangeRecord>()) == 2)
    }

    @Test("Deshacer aplica el inverso: el nombre vuelve y queda deshecho; no se deshace dos veces")
    func undoUpdate() throws {
        let context = try makeContext()
        let log = PersistentAgentChangeLog(context: context)
        let push = try routine(Seed.pushKey, context)
        push.name = "Empuje fuerte"
        push.weekdays = [4, 5]
        let change = AgentChange(date: canvasToday, actor: agent, tool: "routine.update", edits: [
            .update(entity: EntityRef(kind: "routine", id: Seed.pushKey), field: "name", from: .string("Empuje B"),
                    to: .string("Empuje fuerte")),
            .update(entity: EntityRef(kind: "routine", id: Seed.pushKey), field: "weekdays", from: .array([.number(4)]),
                    to: .array([.number(4), .number(5)])),
        ])
        log.record(change)
        try log.undo(change.id, now: canvasToday)
        #expect(push.name == "Empuje B")
        #expect(push.weekdays == [4])
        #expect(log.all().first?.status == .undone)
        #expect(throws: AgentUndoError.notApplied(.undone)) { try log.undo(change.id) }
    }

    @Test("Si la persona lo cambió después, deshacer no pisa nada")
    func conflict() throws {
        let context = try makeContext()
        let log = PersistentAgentChangeLog(context: context)
        let push = try routine(Seed.pushKey, context)
        push.name = "Mi empuje"
        let change = AgentChange(date: canvasToday, actor: agent, tool: "routine.rename", edits: [
            .update(entity: EntityRef(kind: "routine", id: Seed.pushKey), field: "name", from: .string("Empuje B"),
                    to: .string("Empuje fuerte")),
        ])
        log.record(change)
        #expect(throws: AgentUndoError.self) { try log.undo(change.id) }
        #expect(push.name == "Mi empuje")
        #expect(log.all().first?.status == .applied)
    }

    @Test("Deshacer un plan importado por un modelo borra sus rutinas y deja el programa")
    func undoImport() throws {
        let context = try makeContext()
        let log = PersistentAgentChangeLog(context: context)
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        let routine = Routine(key: "importada-1", name: "Pierna IA", nameEN: "Pierna IA", type: .pierna, estimatedMinutes: 40)
        context.insert(routine)
        try context.save()
        var change = AgentChange(date: canvasToday, actor: agent, tool: "plan.import", edits: [
            .create(entity: EntityRef(kind: "routine", id: "importada-1"), snapshot: .object(["name": .string("Pierna IA")])),
            .create(entity: EntityRef(kind: "program", id: enrolled.runID), snapshot: .object([:])),
        ])
        change.status = .applied
        log.record(change)
        try log.undo(change.id, now: canvasToday)
        #expect(try context.fetchCount(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == "importada-1" })) == 0)
        #expect(ProgramStore.active(in: context) == nil)
        #expect(log.all().first?.status == .undone)
    }
}
