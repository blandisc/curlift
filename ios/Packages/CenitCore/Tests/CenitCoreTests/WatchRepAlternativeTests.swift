import Testing
@testable import CenitCore

/// "Eran N±1" (Agregados v1): el valor más probable del otro lado de lo que contó el reloj.
struct WatchRepAlternativeTests {
    @Test("Contó menos que lo planeado: una más")
    func belowPlan() {
        #expect(WatchRepAlternative.likely(counted: 9, planned: 10) == 10)
        #expect(WatchRepAlternative.likely(counted: 6, planned: 10) == 7)
    }

    @Test("Contó más que lo planeado: una menos")
    func abovePlan() {
        #expect(WatchRepAlternative.likely(counted: 11, planned: 10) == 10)
    }

    @Test("Justo lo planeado o sin plan: una menos (el motor se pasa más seguido de lo que se queda corto)")
    func atPlan() {
        #expect(WatchRepAlternative.likely(counted: 10, planned: 10) == 9)
        #expect(WatchRepAlternative.likely(counted: 8, planned: nil) == 7)
        #expect(WatchRepAlternative.likely(counted: 8, planned: 0) == 7)
    }

    @Test("Nunca baja de 1")
    func floor() {
        #expect(WatchRepAlternative.likely(counted: 1, planned: 1) == 2)
        #expect(WatchRepAlternative.likely(counted: 0, planned: nil) == 1)
    }
}
