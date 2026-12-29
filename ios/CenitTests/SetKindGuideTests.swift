import Testing
import CenitCore
@testable import Cenit

/// Cada tipo de serie se explica sin palabras de gimnasio.
@MainActor
struct SetKindGuideTests {
    @Test("Todo tipo que se puede elegir trae su propia explicación")
    func everyKindIsExplained() {
        let texts = RoutineDraft.editableKinds.map(SetKindGuide.explanation)
        #expect(texts.allSatisfy { !$0.isEmpty } && Set(texts).count == texts.count)
        #expect(Set(RoutineDraft.editableKinds.map(SetKindGuide.name)).count == RoutineDraft.editableKinds.count)
        #expect(SetKindGuide.name(.amrap) != RoutineDraft.kindName(.amrap) && SetKindGuide.name(.drop) != RoutineDraft.kindName(.drop))
    }
}
