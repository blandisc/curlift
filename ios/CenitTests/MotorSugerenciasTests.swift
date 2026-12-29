import Foundation
import SwiftData
import Testing
import CenitCore
@testable import Cenit

@MainActor
@Suite("Sugerencias del motor en la app")
struct MotorSugerenciasTests {
    private let bench = "bench-press"

    private func model(_ context: ModelContext, clock: TestClock) throws -> SessionModel {
        SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
    }

    /// Hace series hasta la primera de trabajo con otra detrás en el mismo ejercicio y devuelve la que acaba de salir.
    private func logWorkingSet(_ model: SessionModel) throws -> SetRef {
        for _ in 0..<12 {
            if model.isResting { model.endRest(ready: false) }
            let ref = try #require(model.current)
            model.primaryAction()
            if model.session.log(ref)?.kind == .normal, model.isResting, model.current?.slot == ref.slot { return ref }
        }
        Issue.record("No hubo una serie de trabajo")
        return SetRef(slot: "", index: 0)
    }

    @Test("Tras más de 3 semanas sin hacerlo, la rutina regresa más ligera")
    func pausa() throws {
        let context = try makeContext(), routine = try pushRoutine(context)
        func proposal(after days: Double) throws -> ProgressionProposal {
            let now = canvasToday.addingTimeInterval(days * 86_400)
            return try #require(Planner.plan(for: routine, history: TrainingHistory(context: context, before: now), now: now).info[bench]?.proposal)
        }
        let back = try proposal(after: 45)
        #expect(back.weight < back.previousWeight)
        guard case .comeback = back.reason.trigger else { Issue.record("Falta la razón: \(back.reason.trigger)"); return }
        if case .comeback = try proposal(after: 0).reason.trigger { Issue.record("Sin pausa no baja") }
    }

    @Test("Irse antes de acabar un ejercicio no sube el peso la próxima vez")
    func aMedias() throws {
        let context = try makeContext(), clock = TestClock(canvasToday)
        let session = try model(context, clock: clock)
        let ref = try logWorkingSet(session)
        let key = try #require(session.session.exercise(ref.slot)?.exerciseID)
        clock.advance(600)
        session.finish()
        let now = canvasToday.addingTimeInterval(7 * 86_400)
        let history = TrainingHistory(context: context, before: now)
        let last = try #require(history.outcomes(of: key).last)
        #expect(last.leftEarly)
        let proposal = try #require(Planner.plan(for: try pushRoutine(context), history: history, now: now).info[key]?.proposal)
        #expect(proposal.weight == last.targetWeight)
        #expect(proposal.reason.trigger == .leftEarly(done: last.sets.count, planned: last.plannedSets))
    }

    @Test("Si la serie salió al límite propone menos; si sobró mucho, más; aceptarlo cambia solo lo que sigue")
    func enElDescanso() throws {
        let clock = TestClock(canvasToday)
        let session = try model(try makeContext(), clock: clock)
        let ref = try logWorkingSet(session)
        let used = try #require(session.session.log(ref)?.performance.weight)
        #expect(session.nextWeightSuggestion == nil, "Sin esfuerzo anotado no se propone nada")
        session.setEffort(.hard, for: ref)
        #expect(session.nextWeightSuggestion == nil)
        session.setEffort(.easy, for: ref)
        let lighter = try #require(session.nextWeightSuggestion)
        #expect(!lighter.harder && lighter.weight > used)
        session.setEffort(.maxEffort, for: ref)
        let harder = try #require(session.nextWeightSuggestion)
        #expect(harder.harder && harder.weight < used)
        #expect(session.watchDisplay.offer == .init(weight: harder.weight, harder: true), "RL-A: el reloj recibe la misma propuesta")
        session.acceptNextWeight(harder)
        #expect(session.draftWeight == harder.weight)
        #expect(session.nextWeightSuggestion == nil && session.watchDisplay.offer == nil)
        #expect(session.session.log(ref)?.performance.weight == used)
        session.endRest(ready: false)
        let next = try #require(session.current)
        session.primaryAction()
        #expect(session.session.log(next)?.performance.weight == harder.weight)
    }

    @Test("Si faltaron reps propone bajar aunque no anotes el esfuerzo")
    func faltaronReps() throws {
        let session = try model(try makeContext(), clock: TestClock(canvasToday))
        let ref = try logWorkingSet(session)
        let log = try #require(session.session.log(ref))
        session.editDoneSet(ref, weight: log.performance.weight, reps: log.performance.reps - 2, effort: nil)
        #expect(session.nextWeightSuggestion?.harder == true)
    }
}
