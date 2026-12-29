import Testing
@testable import CenitDesign

/// Un aviso en la serie se lee completo
/// `noticeFullSeconds` y luego vuelve el ejercicio; el aviso queda como su símbolo junto a «2 de 3».
@Suite struct WatchNoticeTests {
    @Test func elAvisoSeLeeYVuelveElEjercicio() {
        #expect(WatchMetrics.noticeFullSeconds == 3)
        #expect(WatchMetrics.noticeFullSeconds < WatchMetrics.noticeSeconds, "Se alcanza a ver el símbolo antes de irse")
        for content in [WatchSamples.offline, WatchSamples.recordPossible] {
            #expect(content.notice != nil && content.noticeBadge != nil)
            let after = content.settled()
            #expect(after.notice == nil, "Vuelve el nombre del ejercicio")
            #expect(after.noticeBadge == content.noticeBadge, "El símbolo se queda")
            #expect(after.caption == content.caption, "VoiceOver lo sigue leyendo")
        }
        // El récord posible sigue en oro en el número.
        #expect(WatchSamples.recordPossible.settled().captionTone == .record)
    }

    /// Lo que toma el título y no es un aviso (el tipo de serie, el drop, el lado) no se va.
    @Test func loQueNoEsAvisoSeQueda() {
        for content in [WatchSamples.warmup, WatchSamples.drop, WatchSamples.oneSide] {
            #expect(content.noticeBadge == nil)
            #expect(content.settled().notice == content.notice)
        }
    }
}
