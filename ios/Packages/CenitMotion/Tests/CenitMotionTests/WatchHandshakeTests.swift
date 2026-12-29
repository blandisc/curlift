import Testing
import Foundation
@testable import CenitMotion

/// «Se queda en "Conectando con tu iPhone"»: el reloj pide el estado hasta tenerlo.
@Suite("Reloj espejo: pedir el estado hasta tenerlo")
struct WatchHandshakeTests {
    @Test("Sin pantalla, se vuelve a pedir cada 2 s al principio y cada 10 s después de los 30 s")
    func retries() {
        #expect(WatchHandshake.nextRequest(elapsed: 0, hasDisplay: false) == 2)
        #expect(WatchHandshake.nextRequest(elapsed: 28, hasDisplay: false) == 2)
        #expect(WatchHandshake.nextRequest(elapsed: 30, hasDisplay: false) == 10)
        #expect(WatchHandshake.nextRequest(elapsed: 300, hasDisplay: false) == 10)
    }

    @Test("Con pantalla ya no se pide nada")
    func stopsWithDisplay() {
        #expect(WatchHandshake.nextRequest(elapsed: 0, hasDisplay: true) == nil)
        #expect(WatchHandshake.nextRequest(elapsed: 45, hasDisplay: true) == nil)
    }

    @Test("A los 5 s sin contestar, el reloj dice que no hay conexión; con pantalla, nunca")
    func silent() {
        #expect(!WatchHandshake.isSilent(elapsed: 4, hasDisplay: false))
        #expect(WatchHandshake.isSilent(elapsed: 5, hasDisplay: false))
        #expect(!WatchHandshake.isSilent(elapsed: 60, hasDisplay: true))
    }

    @Test("El estado que llegó antes de abrir el entrenamiento se usa si es de hace menos de un minuto")
    func earlyState() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        #expect(WatchHandshake.usesEarlyState(receivedAt: start.addingTimeInterval(-3), startedAt: start))
        #expect(WatchHandshake.usesEarlyState(receivedAt: start.addingTimeInterval(-60), startedAt: start))
        #expect(!WatchHandshake.usesEarlyState(receivedAt: start.addingTimeInterval(-61), startedAt: start))
        #expect(!WatchHandshake.usesEarlyState(receivedAt: start.addingTimeInterval(5), startedAt: start), "Del futuro, no")
    }
}
