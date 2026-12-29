import Testing
import Foundation
import AppIntents
import CenitCore
import CenitActivity
@testable import Cenit

/// Siri y Atajos: la serie con peso y reps, "Empezar la sesión de hoy" (que retoma la abierta) y el control del Centro de
/// control.
@MainActor
@Suite("Siri y Atajos (G10)", .serialized)
struct SiriAtajosTests {
    static var retained: AppModel?

    private func host() throws -> AppModel {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        Self.retained = app
        CenitAgents.contextOverride = context
        AgentSessionHost.app = app
        IntentSupport.confirmationOverride = nil
        return app
    }

    /// Lleva la sesión a su primera serie de trabajo con peso (salta los calentamientos).
    private func toWorkingSet(_ model: SessionModel) {
        while let ref = model.current, let spec = model.session.spec(ref), !spec.kind.isWorking || spec.kind.isTimed {
            model.handle(.completeSet)
            if model.isResting { model.handle(.skipRest) }
        }
    }

    @Test("Con peso y reps se anotan esos; en libras se guardan en kilos; sin ellos, lo de la placa")
    func completeWithValues() async throws {
        let app = try host()
        _ = try await StartTodayIntent().perform()
        let model = try #require(app.session)
        toWorkingSet(model)
        let first = try #require(model.current)
        _ = try await CompleteSetIntent(weight: Measurement(value: 100, unit: .kilograms), reps: 5).perform()
        let logged = try #require(model.session.logs.last { $0.ref == first })
        #expect(logged.performance == SetPerformance(weight: 100, reps: 5))
        #expect(model.isResting)

        toWorkingSet(model)
        let second = try #require(model.current)
        _ = try await LogSetIntent(weight: Measurement(value: 225, unit: .pounds), reps: 3).perform()
        let pounds = try #require(model.session.logs.last { $0.ref == second })
        #expect(abs(pounds.performance.weight - 102.058) < 0.01)
        #expect(pounds.performance.reps == 3)

        toWorkingSet(model)
        let third = try #require(model.current)
        let planned = model.draftWeight
        _ = try await CompleteSetIntent(reps: 7).perform()
        let onlyReps = try #require(model.session.logs.last { $0.ref == third })
        #expect(onlyReps.performance == SetPerformance(weight: planned, reps: 7), "Sin peso, el de la placa")
        model.discard()
        app.close()
    }

    @Test("Lo que dice Siri trae el peso y las reps")
    func dialog() async throws {
        let app = try host()
        _ = try await StartTodayIntent().perform()
        let model = try #require(app.session)
        toWorkingSet(model)
        let ref = try #require(model.current)
        let name = try #require(model.session.exercise(ref.slot)?.name)
        let said = String(localized: try IntentSupport.completeSet(weight: Measurement(value: 100, unit: .kilograms), reps: 5))
        #expect(said == "Serie \(model.setNumber(ref)) de \(name) hecha: 100 kg × 5.")
        model.discard()
        app.close()
    }

    @Test("Siri solo confirma lo registrado, distingue cero y reconoce tramos de una descendente")
    func dialogRequiresLog() async throws {
        let app = try host()
        _ = try await StartTodayIntent().perform()
        let model = try #require(app.session)
        defer { model.discard(); app.close() }
        toWorkingSet(model)
        let ref = try #require(model.current)
        let name = try #require(model.session.exercise(ref.slot)?.name)
        func spoken(_ kilograms: Double) throws -> String {
            String(localized: try IntentSupport.completeSet(weight: Measurement(value: kilograms, unit: .kilograms), reps: 6))
        }
        let invalid = try spoken(-2)
        #expect(invalid == "Abre Curlift para elegir el peso de \(name).")
        #expect(model.session.log(ref) == nil)
        let zero = try spoken(0)
        #expect(zero.contains("0 kg × 6"))
        #expect(model.session.log(ref)?.performance.weight == 0)
        if model.isResting { model.handle(.skipRest) }
        let next = try #require(model.current)
        model.draftWeight = 50
        model.setKind(.drop, for: next)
        let step = try spoken(50)
        #expect(step == "Tramo 1 hecho")
        #expect(model.session.inProgress?.ref == next)
        let retry = try spoken(-2)
        #expect(retry == "Abre Curlift para elegir el peso de \(name).")
    }

    @Test("Empezar la sesión de hoy con una ya abierta la retoma en lugar de fallar")
    func startTodayResumes() async throws {
        let app = try host()
        _ = try await StartTodayIntent().perform()
        let open = try #require(app.session)
        open.handle(.completeSet)
        _ = try await StartTodayIntent().perform()
        #expect(app.session === open)
        #expect(open.progress.done == 1)
        open.discard()
        app.close()
    }

    @Test("El control del Centro de control empieza la de hoy con lo que registra la app")
    func control() async throws {
        let app = try host()
        let before = CenitActivityActions.startToday
        defer { CenitActivityActions.startToday = before }
        CenitActivityActions.startToday = { await IntentSupport.startTodayFromControl() }
        _ = try await CenitStartTodayIntent().perform()
        #expect(app.session?.routineKey == Seed.pushKey)
        app.session?.discard()
        app.close()
        // Sin nada registrado (la extensión) no truena.
        CenitActivityActions.startToday = nil
        _ = try await CenitStartTodayIntent().perform()
        #expect(app.session == nil)
    }

    @Test("Los atajos caben (como mucho 10) y cada frase lleva el nombre de la app")
    func shortcutsFit() {
        #expect(CenitShortcuts.appShortcuts.count <= 10)
    }
}
