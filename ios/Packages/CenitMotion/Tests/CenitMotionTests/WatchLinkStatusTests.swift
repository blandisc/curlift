import Testing
@testable import CenitMotion

@Suite("El estado del reloj sale de un solo lugar")
struct WatchLinkStatusTests {
    private func status(_ events: WatchLinkStatus.Event...) -> WatchLinkStatus {
        events.reduce(.none) { $0.after($1) }
    }

    @Test("Empezar: llamando y luego su pulso; si se corta, sigue solo; si vuelve, su pulso")
    func answered() {
        #expect(status(.called) == .calling)
        #expect(status(.called, .mirrored) == .connected)
        #expect(status(.called, .mirrored, .dropped) == .alone)
        #expect(status(.called, .mirrored, .dropped, .mirrored) == .connected)
    }

    @Test("Sin respuesta se ofrece Reintentar, y Reintentar vuelve a llamar")
    func unanswered() {
        #expect(status(.called, .gaveUp) == .unanswered)
        #expect(status(.called, .gaveUp, .called) == .calling)
        #expect(WatchLinkStatus.allCases.filter(\.canRetry) == [.unanswered, .stopped])
    }

    @Test("Si contesta tarde, deja de decir que no contesta")
    func late() {
        #expect(status(.called, .gaveUp, .heard) == .none)
        #expect(status(.called, .gaveUp, .mirrored) == .connected)
    }

    @Test("Sin reloj no se dice nada; un corte sin haber estado conectado tampoco inventa que sigue solo")
    func nobody() {
        #expect(status(.nobody) == .none)
        #expect(status(.called, .dropped) == .calling)
    }

    @Test("Conectado, solo un corte o su final lo cambian")
    func connectedStays() {
        for event in WatchLinkStatus.Event.allCases where event != .dropped && event != .ended {
            #expect(WatchLinkStatus.connected.after(event) == .connected)
        }
    }

    @Test("Otra app tomó el entrenamiento: no mide hasta que lo pidas o el reloj avise; que hable no basta")
    func stopped() {
        #expect(status(.mirrored, .ended) == .stopped)
        #expect(status(.mirrored, .ended, .heard) == .stopped)
        #expect(status(.mirrored, .ended, .reopened) == .opening)
        #expect(status(.mirrored, .ended, .reopened, .gaveUp) == .stopped)
        #expect(status(.mirrored, .ended, .measures) == .none)
        #expect(status(.mirrored, .ended, .reopened, .mirrored) == .connected)
        #expect(status(.reopened) == .none)
    }

    @Test("Cada final de la llamada deja de decir «Llamando»")
    func neverStuckCalling() {
        for step in [WatchLaunch.Step.answered, .unanswered, .notInstalled, .noWatch] {
            #expect(step.event.map { WatchLinkStatus.calling.after($0) } != .calling)
            #expect(step.event != nil)
        }
    }
}
