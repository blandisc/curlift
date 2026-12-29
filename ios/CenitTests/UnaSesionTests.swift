import ActivityKit
import Foundation
import Testing
import CenitActivity
@testable import Cenit

/// ActivityKit en memoria: lo que el sistema estaría mostrando.
@MainActor
private final class MemoryActivityStore: LiveActivityStore {
    var live: [String] = []
    var updates: [(id: String, set: Int)] = []
    private var next = 0

    func liveIDs() -> [String] { live }
    func request(_ attributes: CenitActivityAttributes, content: ActivityContent<CenitActivityAttributes.ContentState>) throws -> String {
        next += 1
        let id = "actividad-\(next)"
        live.append(id)
        return id
    }
    func update(id: String, content: ActivityContent<CenitActivityAttributes.ContentState>, alert: AlertConfiguration?) async {
        updates.append((id, content.state.set))
    }
    func end(id: String, content: ActivityContent<CenitActivityAttributes.ContentState>?) async {
        live.removeAll { $0 == id }
    }
    var appeared: (@MainActor (String) -> Void)?
    func observe(_ appeared: @escaping @MainActor (String) -> Void) { self.appeared = appeared }
    /// El sistema da a conocer tarde una actividad que ya estaba en pantalla (relanzar la app).
    func lateAppear(_ id: String) {
        live.insert(id, at: 0)
        appeared?(id)
    }
}

/// UNA-SESION: solo se ve una sesión a la vez. La actividad de una sesión que se termina para empezar otra se quita, y su
/// fin (que llega después) ya no quita ni pisa la de la nueva.
@MainActor
@Suite("Una sola sesión a la vez")
struct UnaSesionTests {
    private let attributes = CenitActivityAttributes.sample()

    private func settle(_ sinks: LiveActivitySink...) async {
        for sink in sinks { await sink.settle() }
        // Lo que `start` y `resume` quitan va en su propia tarea.
        for _ in 0..<5 { await Task.yield() }
    }

    /// «Terminar y empezar otra»: la primera termina (su fin va en cola) y la nueva empieza enseguida.
    @Test func finishAndStartLeavesOnlyTheNewOne() async {
        let store = MemoryActivityStore()
        let controller = LiveActivityController(store: store)
        let first = LiveActivitySink(controller: controller, checksAuthorization: false)
        first.start(attributes, state: .sampleWorking)
        first.update(.sampleWorking, alert: false)
        first.end()
        let second = LiveActivitySink(controller: controller, checksAuthorization: false)
        second.start(attributes, state: .sampleWorking)
        await settle(first, second)

        #expect(store.live == [second.activityID].compactMap { $0 })
        #expect(controller.isRunning)
    }

    /// La sesión que empezó otra vez antes de que la primera se quitara: nunca quedan dos.
    @Test func startingEndsAnyOther() async {
        let store = MemoryActivityStore()
        let controller = LiveActivityController(store: store)
        let first = LiveActivitySink(controller: controller, checksAuthorization: false)
        first.start(attributes, state: .sampleWorking)
        let second = LiveActivitySink(controller: controller, checksAuthorization: false)
        second.start(attributes, state: .sampleWorking)
        await settle(first, second)

        #expect(store.live.count == 1)
        #expect(store.live.first == second.activityID)
    }

    /// Las últimas actualizaciones de la sesión que se fue no llegan a la nueva.
    @Test func oldUpdatesNeverReachTheNewOne() async {
        let store = MemoryActivityStore()
        let controller = LiveActivityController(store: store)
        let first = LiveActivitySink(controller: controller, checksAuthorization: false)
        first.start(attributes, state: .sampleWorking)
        let firstID = first.activityID
        let second = LiveActivitySink(controller: controller, checksAuthorization: false)
        second.start(attributes, state: .sampleWorking)
        first.update(.sampleWorking, alert: false)
        await settle(first, second)

        #expect(!store.updates.contains { $0.id == second.activityID })
        #expect(store.updates.allSatisfy { $0.id == firstID })
    }

    /// Al relanzar la app con dos actividades vivas (las dejaba la versión anterior), se queda la más nueva.
    @Test func resumeKeepsOnlyOne() async {
        let store = MemoryActivityStore()
        store.live = ["vieja", "nueva"]
        let controller = LiveActivityController(store: store)
        let sink = LiveActivitySink(controller: controller, checksAuthorization: false)
        #expect(sink.resume())
        await settle(sink)

        #expect(store.live == ["nueva"])
        #expect(sink.activityID == "nueva")
    }

    /// DOS-AVISOS (iPhone Duo): al relanzar, la actividad de antes llega tarde (después de que la sesión retomada ya pidió
    /// otra). Nunca quedan dos «Serie 1 de 8»: se queda la de la sesión.
    @Test func lateActivityAfterRelaunchLeavesOnlyOne() async {
        let store = MemoryActivityStore()
        let controller = LiveActivityController(store: store)
        let sink = LiveActivitySink(controller: controller, checksAuthorization: false)
        #expect(sink.resume() == false)
        sink.start(attributes, state: .sampleWorking)
        store.lateAppear("de-antes")
        await settle(sink)

        #expect(store.live == [sink.activityID].compactMap { $0 })
        #expect(controller.activityID == sink.activityID)
    }
}
