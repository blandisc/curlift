import Testing
import Foundation
@testable import CenitMotion

@Suite("El contador por ciclos: lo que ve la app")
struct TapRepCountTests {
    @Test("Cada contador lleva su versión, y la de por omisión es la del contador por ciclos")
    func versions() {
        #expect(RepCounter.Kind.legacy.version == 1)
        #expect(RepCounter.Kind.tap.version == 2)
        #expect(RepCounter.version == RepCounter.Kind.tap.version)
        #expect(Set(RepCounter.Kind.allCases.map(\.version)).count == RepCounter.Kind.allCases.count)
    }

    @Test("Una serie grabada antes del contador por ciclos se sigue leyendo")
    func oldSetsStillDecode() throws {
        let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","start":5,"end":30,"estimatedReps":11,"confidence":0.9,"repConfidence":0.3,"mobility":"moving"}"#
        let set = try JSONDecoder().decode(DetectedSet.self, from: Data(old.utf8))
        #expect(set.estimatedReps == 11)
        #expect(set.legacyReps == nil)
        #expect(set.tapCount == nil)
    }

    @Test("Los dos conteos viajan con la serie")
    func bothCountsRoundTrip() throws {
        let tap = TapRepCount(reps: 10, confidence: 0.71, proposes: true, closedByTap: true)
        let set = DetectedSet(start: 5, end: 30, estimatedReps: 10, confidence: 0.9, repConfidence: 0.71, mobility: .moving,
                              legacyReps: 9, tapCount: tap)
        let back = try JSONDecoder().decode(DetectedSet.self, from: JSONEncoder().encode(set))
        #expect(back == set)
        #expect(back.legacyReps == 9)
        #expect(back.tapCount == tap)
    }

    @Test("Sin tocar el interruptor, el detector aprendido usa el contador por ciclos")
    func tapIsTheDefault() throws {
        let model = try #require(SetModel.bundled)
        #expect(LearnedSetDetector(model: model).counter == .tap)
    }
}
