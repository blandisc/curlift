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

// MARK: - 4. Calentamiento sugerido

@MainActor
@Suite("Calentamiento sugerido en la sesión")
struct SuggestedWarmupTests {
    @Test("Pierna: la sentadilla (barra, sin calentamiento) recibe 40 % × 8, 60 % × 5 y 80 % × 3; no son de trabajo")
    func legs() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try routine(Seed.legsKey, context), context: context, clock: FixedClock(now: canvasToday))
        let squat = try #require(model.session.exercises.first { $0.exerciseID == "squat" })
        let warmups = squat.sets.filter { $0.kind == .warmup }
        let work = try #require(squat.sets.first { $0.kind.isWorking })
        #expect(warmups.map(\.reps) == [8, 5, 3])
        // Con barra el peso son los discos (93faf300): el porcentaje es del total con la barra y se regresa a discos.
        let bar = LoadKind.barbell.equipment.barWeight ?? 0
        #expect(warmups.map(\.weight) == [0.4, 0.6, 0.8].map { max(0, LoadKind.barbell.equipment.rounded((work.weight + bar) * $0 - bar)) })
        #expect(squat.workingSetCount == 3)
        #expect(model.currentSpec?.kind == .warmup)
    }

    @Test("Apagado: no se generan; encenderlo a media sesión los agrega a lo que no se ha tocado")
    func toggle() throws {
        let context = try makeContext()
        Preferences.current(in: context).suggestedWarmup = false
        let model = SessionModel(routine: try routine(Seed.legsKey, context), context: context, clock: FixedClock(now: canvasToday))
        let squat = try #require(model.session.exercises.first { $0.exerciseID == "squat" })
        #expect(!squat.sets.contains { $0.kind == .warmup })
        model.setSuggestedWarmup(true)
        #expect(model.session.exercises.first { $0.exerciseID == "squat" }?.sets.filter { $0.kind == .warmup }.count == 3)
        #expect(model.currentSpec?.kind == .warmup)
        model.setSuggestedWarmup(false)
        #expect(model.currentSpec?.kind.isWorking == true)
    }
}

// MARK: - 5. El reloj de la Live Activity descuenta las pausas

@MainActor
@Suite("El reloj de la Live Activity")
struct ActivityClockTests {
    @Test("Después de una pausa de 5 minutos el reloj corre desde el inicio más la pausa; en pausa, quieto")
    func pause() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        let attributes = model.activityAttributes
        clock.advance(600); model.tick()
        model.pause()
        let paused = model.activityState(now: clock.now)
        #expect(paused.clockPausedAt == clock.now)
        clock.advance(300); model.tick()
        #expect(paused.sessionElapsed(attributes, at: clock.now) == 600)
        model.resume()
        let state = model.activityState(now: clock.now)
        #expect(state.clockPausedAt == nil)
        #expect(state.clockStart == canvasToday.addingTimeInterval(300))
        clock.advance(60)
        #expect(state.sessionElapsed(attributes, at: clock.now) == 660)
        #expect(state.sessionElapsed(attributes, at: clock.now) == model.session.activeDuration(at: clock.now))
    }
}
