import Testing
import CenitMotion
@testable import Cenit

/// El reloj se lee en el pulso, sin renglones aparte.
@Suite("El reloj en el pulso")
struct WatchPulseReadingTests {
    @Test("Cada estado del reloj dice lo suyo cuando no hay pulso")
    func words() {
        #expect(WatchPulseReading(bpm: nil, link: .calling).caption == "llamando")
        #expect(WatchPulseReading(bpm: nil, link: .unanswered).caption == "sin reloj")
        #expect(WatchPulseReading(bpm: nil, link: .alone).caption == "sigue solo")
        #expect(WatchPulseReading(bpm: nil, link: .stopped).caption == "no mide")
        #expect(WatchPulseReading(bpm: nil, link: .opening).caption == "abriendo")
        #expect(WatchPulseReading(bpm: nil, link: .connected).caption == "sin pulso")
        #expect(WatchPulseReading(bpm: nil, link: .none).caption == "sin pulso")
        #expect(WatchPulseReading(bpm: 128, link: .connected).caption == "pulso")
    }

    @Test("Con pulso de otro sensor, «sin reloj» y «sigue solo» no se pierden", arguments: [WatchLinkStatus.unanswered, .alone, .stopped])
    func otherSensor(link: WatchLinkStatus) {
        let with = WatchPulseReading(bpm: 96, link: link), without = WatchPulseReading(bpm: nil, link: link)
        #expect(with.caption == without.caption)
        #expect(with.barSymbol == without.barSymbol)
        #expect(with.barColor == without.barColor)
    }

    @Test("La barra usa el mismo ícono que la cajita si no hay número", arguments: WatchLinkStatus.allCases)
    func sameSymbol(link: WatchLinkStatus) {
        let reading = WatchPulseReading(bpm: nil, link: link)
        #expect(reading.barSymbol == reading.symbol)
    }
}
