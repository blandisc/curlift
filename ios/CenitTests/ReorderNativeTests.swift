import Testing
import SwiftUI
@testable import Cenit

/// El arrastre de iOS 27 dice "antes de tal"; el plan se mueve a la posición correcta.
@Suite("Reordenar con el arrastre del sistema")
struct ReorderNativeTests {
    typealias Stack = ReorderStack<String, EmptyViewRow>
    struct EmptyViewRow: View { var body: some View { EmptyView() } }

    @Test func movesToTheRightPlace() {
        // a b c d: "a" antes de "c" → queda en 1; "d" antes de "a" → 0; "b" al final → 3.
        #expect(Stack.finalIndex(from: 0, before: 2, count: 4) == 1)
        #expect(Stack.finalIndex(from: 3, before: 0, count: 4) == 0)
        #expect(Stack.finalIndex(from: 1, before: nil, count: 4) == 3)
        #expect(Stack.finalIndex(from: 1, before: 2, count: 4) == 1) // justo donde estaba: no se mueve
    }
}
