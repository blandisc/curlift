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

// MARK: - 7. Borrar una rutina

@MainActor
@Suite("Borrar una rutina")
struct RoutineDeletionTests {
    @Test("Sin programa: se borra, sus días quedan libres y el historial se queda")
    func plain() throws {
        let context = try makeContext()
        let workouts = try context.fetchCount(FetchDescriptor<Workout>())
        let full = try routine(Seed.fullKey, context)
        let impact = RoutineDeletion.impact(of: full, context: context)
        #expect(impact.programName == nil)
        #expect(RoutineDeletion.message(impact).contains(String(localized: "Tu historial no se borra.")))
        if !impact.weekdays.isEmpty {
            #expect(RoutineDeletion.message(impact).contains(RoutineDays.value(impact.weekdays)))
        }
        RoutineDeletion.delete(full, context: context)
        #expect(try context.fetchCount(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == "full-body" })) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == workouts)
        let data = try hoy(context)
        #expect(data.days[2].kind == .done) // el miércoles ya se hizo: el historial sigue
    }

    @Test("Enlazada al programa: la confirmación avisa y el día del programa se queda sin rutina")
    func linked() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        let push = try routine(Seed.pushKey, context)
        let impact = RoutineDeletion.impact(of: push, context: context)
        #expect(impact.programName == RetiredPrograms.pushPullLegs.name.es)
        #expect(RoutineDeletion.message(impact).contains(RetiredPrograms.pushPullLegs.name.es))
        RoutineDeletion.delete(push, context: context)
        #expect(enrolled.sortedDays.first { $0.dayID == "empuje" }?.routineKey == "")
        #expect(enrolled.program?.day("empuje")?.routineKey == nil)
    }
}
