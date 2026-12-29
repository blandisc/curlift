import Testing
import Foundation
@testable import CenitMotion

@Suite("«Empezar» nunca se queda callado con el reloj")
struct WatchLaunchTests {
    private let ready = WatchLaunch.Facts(linkIsReady: true, isPaired: true, isInstalled: true)

    @Test("Con el enlace todavía despertando, la llamada espera en vez de perderse")
    func waitsForTheLink() {
        let asleep = WatchLaunch.Facts(linkIsReady: false, isPaired: false, isInstalled: false)
        #expect(WatchLaunch.step(asleep, elapsed: 0) == .wait)
        #expect(WatchLaunch.step(ready, elapsed: 1) == .wake)
    }

    @Test("Bloqueado, apagado o lejos: a los 20 s dice que no contesta")
    func silentWatch() {
        var facts = ready
        facts.wasCalled = true
        #expect(WatchLaunch.step(facts, elapsed: 19) == .wait)
        #expect(WatchLaunch.step(facts, elapsed: 20) == .unanswered)
    }

    @Test("Si el sistema no pudo abrirla, se dice enseguida")
    func refused() {
        var facts = ready
        facts.wasCalled = true
        facts.wasRefused = true
        #expect(WatchLaunch.step(facts, elapsed: 1) == .unanswered)
    }

    @Test("Un reloj que contesta manda sobre todo lo demás, aunque sea tarde")
    func answers() {
        var facts = ready
        facts.wasCalled = true
        facts.wasRefused = true
        facts.hasAnswered = true
        #expect(WatchLaunch.step(facts, elapsed: 90) == .answered)
    }

    @Test("Sin Cénit en el reloj se dice; sin reloj, no hay nada que decir")
    func missing() {
        #expect(WatchLaunch.step(.init(linkIsReady: true, isPaired: true, isInstalled: false), elapsed: 1) == .wait)
        #expect(WatchLaunch.step(.init(linkIsReady: true, isPaired: true, isInstalled: false), elapsed: 3) == .notInstalled)
        #expect(WatchLaunch.step(.init(linkIsReady: true, isPaired: false, isInstalled: false), elapsed: 3) == .noWatch)
    }

    @Test("Con reloj emparejado, ningún caso se queda esperando para siempre")
    func neverHangs() {
        for installed in [true, false] { for refused in [true, false] { for answered in [true, false] {
            let facts = WatchLaunch.Facts(linkIsReady: true, isPaired: true, isInstalled: installed, wasCalled: true,
                                          wasRefused: refused, hasAnswered: answered)
            let step = WatchLaunch.step(facts, elapsed: WatchLaunch.patience)
            #expect(step.isFinal && step != .noWatch)
        } } }
    }
}
