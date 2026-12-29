import Testing
import Foundation
import SwiftData
@testable import Cenit

/// Un almacén que falla a propósito hasta que se le diga.
@MainActor
final class FailingSaveTarget: SaveTarget {
    struct DiskFull: Error {}
    var fails = true
    var attempts = 0
    func save() throws {
        attempts += 1
        if fails { throw DiskFull() }
    }
}

@MainActor
@Suite("Avisar cuando un guardado falla")
struct SaveProblemsTests {
    @Test func failedDraftDoesNotRetryTheRevert() {
        let problems = SaveProblems()
        let store = FailingSaveTarget()
        var reverted = false
        let result = problems.saveDraft(store) { reverted = true }
        #expect(!result && reverted)
        #expect(!problems.canRetry)
        #expect(problems.notice != nil)
        store.fails = false
        let saved = problems.saveDraft(store) { Issue.record("No se revierte un guardado correcto") }
        #expect(saved && store.attempts == 2)
        #expect(problems.notice == nil && problems.diagnostic.isEmpty && !problems.canRetry)
        store.fails = true
        problems.save(store, origin: "previous")
        store.fails = false
        let retried = problems.saveDraft(store) {}
        #expect(retried && !problems.canRetry && problems.notice == nil)
    }

    @Test("Un fallo muestra el aviso una vez; los que siguen no lo repiten en cascada")
    func oneNoticeForManyFailures() {
        let problems = SaveProblems()
        let target = FailingSaveTarget()
        #expect(!problems.save(target, origin: "prueba"))
        let first = problems.notice
        #expect(first?.failures == 1)
        for _ in 0..<20 { problems.save(target, origin: "prueba") }
        #expect(problems.notice?.id == first?.id)
        #expect(problems.notice?.failures == 21)
        #expect(problems.timesShown == 1)
        #expect(problems.totalFailures == 21)
    }

    @Test func diagnosticOmitsUserDataAndClearsAfterRetry() {
        let problems = SaveProblems()
        let target = FailingSaveTarget()
        let error = NSError(domain: "Storage", code: 42, userInfo: [NSLocalizedDescriptionKey: "privado"])
        problems.report(error, target: target, origin: "test")
        #expect(problems.diagnostic == "Storage · 42")
        #expect(problems.canRetry)
        target.fails = false
        #expect(problems.retry())
        #expect(problems.diagnostic.isEmpty)
        #expect(!problems.canRetry)
    }

    @Test("Cerrado, no vuelve a salir en un minuto; después sí")
    func quietAfterDismiss() {
        var now = Date(timeIntervalSinceReferenceDate: 0)
        let problems = SaveProblems(now: { now })
        problems.report(CocoaError(.coderInvalidValue), target: nil, origin: "prueba")
        problems.dismiss()
        #expect(problems.notice == nil)
        now.addTimeInterval(30)
        problems.report(CocoaError(.coderInvalidValue), target: nil, origin: "prueba")
        #expect(problems.notice == nil)
        now.addTimeInterval(SaveProblems.quietPeriod)
        problems.report(CocoaError(.coderInvalidValue), target: nil, origin: "prueba")
        #expect(problems.notice != nil)
        #expect(problems.timesShown == 2)
    }

    @Test func retryableFailuresBypassSilenceAndKeepEachTarget() {
        let problems = SaveProblems()
        problems.report(CocoaError(.coderInvalidValue), target: nil, origin: "prueba")
        problems.dismiss()
        let first = FailingSaveTarget()
        let second = FailingSaveTarget()
        problems.save(first, origin: "uno")
        problems.save(second, origin: "dos")
        problems.dismiss()
        #expect(problems.notice != nil)
        first.fails = false
        #expect(!problems.retry())
        #expect(problems.canRetry)
        second.fails = false
        #expect(problems.retry())
        #expect(first.attempts == 2)
        #expect(second.attempts == 3)
    }

    @Test("Reintentar guarda lo pendiente: si sale bien, el aviso se va; si no, se queda")
    func retry() {
        let problems = SaveProblems()
        let target = FailingSaveTarget()
        problems.save(target, origin: "prueba")
        #expect(!problems.retry())
        #expect(problems.notice != nil)
        target.fails = false
        #expect(problems.retry())
        #expect(problems.notice == nil)
        #expect(target.attempts == 3)
    }

    @Test("Un guardado bueno del mismo almacén quita el aviso; el de otro no")
    func successClears() {
        let problems = SaveProblems()
        let broken = FailingSaveTarget()
        let other = FailingSaveTarget()
        other.fails = false
        problems.save(broken, origin: "prueba")
        problems.save(other, origin: "prueba")
        #expect(problems.notice != nil)
        broken.fails = false
        problems.save(broken, origin: "prueba")
        #expect(problems.notice == nil)
    }

    @Test("context.saveOrReport() guarda de verdad y avisa al observador de la app")
    func modelContextGoesThroughTheObserver() throws {
        let previous = SaveProblems.current
        let problems = SaveProblems()
        SaveProblems.current = problems
        defer { SaveProblems.current = previous }
        let context = ModelContext(try CenitSchema.makeContainer(inMemory: true))
        context.insert(Preferences())
        #expect(context.saveOrReport())
        #expect(!context.hasChanges)
        #expect(problems.notice == nil)
        // La sesión que no se puede codificar también avisa (y no borra la última foto buena).
        problems.report(CocoaError(.coderInvalidValue), target: nil, origin: "prueba")
        #expect(problems.notice != nil)
        #expect(problems.retry())
        #expect(problems.notice == nil)
    }
}
