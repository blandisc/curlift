import Foundation
import Testing
@testable import CenitActivity
import CenitDesign

@Suite struct ContentStateTests {
    typealias State = CenitActivityAttributes.ContentState

    @Test func codableRoundTrip() throws {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        for state in [State.sampleWorking, .sampleTimeRest(now: now), .samplePulseRest(now: now)] {
            let data = try JSONEncoder().encode(state)
            #expect(try JSONDecoder().decode(State.self, from: data) == state)
        }
        let attributes = CenitActivityAttributes.sample(now: now)
        let decoded = try JSONDecoder().decode(CenitActivityAttributes.self, from: JSONEncoder().encode(attributes))
        #expect(decoded.routineName == attributes.routineName)
        #expect(decoded.trainingType == .empuje)
    }

    /// La unidad viaja en el estado; un estado viejo (sin `weightUnit`) se lee con la de los atributos.
    @Test func weightUnitInState() throws {
        var state = State.sampleWorking
        state.weightUnit = .pounds
        let decoded = try JSONDecoder().decode(State.self, from: JSONEncoder().encode(state))
        #expect(decoded.weightUnit == .pounds)
        #expect(decoded.shownUnit(.sample()) == .pounds)
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(State.sampleWorking)) as! [String: Any]
        old.removeValue(forKey: "weightUnit")
        let legacy = try JSONDecoder().decode(State.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(legacy.weightUnit == nil)
        let pounds = CenitActivityAttributes(routineName: "Empuje B", trainingType: .empuje, startedAt: .now, weightUnit: .pounds)
        #expect(legacy.shownUnit(pounds) == .pounds)
    }

    /// Sin peso, el botón principal abre la app ("Elige el peso"); un estado viejo (sin `needsWeight`) sigue con "Hecha".
    @Test func needsWeightOpensKeypad() throws {
        var state = State.sampleWorking
        #expect(!state.opensWeightKeypad)
        state = State(exercise: "Press", set: 1, setCount: 3, load: .init(weight: 0, reps: 10), phase: .working, next: .finish,
                      setsDone: 0, setsTotal: 3, exercises: [.init(sets: 3, done: 0)], currentExercise: 0, needsWeight: true)
        #expect(state.opensWeightKeypad)
        let decoded = try JSONDecoder().decode(State.self, from: JSONEncoder().encode(state))
        #expect(decoded.opensWeightKeypad)
        let resting = State(exercise: "Press", set: 1, setCount: 3, load: .init(weight: 0, reps: 10), phase: .resting,
                            next: .finish, setsDone: 1, setsTotal: 3, exercises: [.init(sets: 3, done: 1)], currentExercise: 0,
                            needsWeight: true)
        #expect(!resting.opensWeightKeypad, "en el descanso el botón es «Saltar»")
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(State.sampleWorking)) as! [String: Any]
        old.removeValue(forKey: "needsWeight")
        #expect(!(try JSONDecoder().decode(State.self, from: JSONSerialization.data(withJSONObject: old))).opensWeightKeypad)
    }

    /// ActivityKit limita atributos más estado a 4 KB. Una sesión grande con nombres largos y el pulso lleno cabe holgada.
    @Test func staysUnderFourKilobytes() throws {
        let long = String(repeating: "Press inclinado con mancuernas ", count: 3)
        let state = State(exercise: long, set: 4, setCount: 5, load: .init(weight: 102.5, reps: 12), rir: 2,
                          lastTime: .init(weight: 100, reps: 12), phase: .resting,
                          rest: .init(kind: .heartRate, startedAt: .now, endsAt: .now.addingTimeInterval(240),
                                      heartRate: 131, heartRateGoal: 112, heartRatePeak: 168,
                                      heartRateSamples: Array(stride(from: 168, to: 100, by: -1))),
                          next: .exercise(name: long, sets: 4, load: .init(weight: 22.5, reps: 15)),
                          setsDone: 30, setsTotal: 40,
                          exercises: Array(repeating: .init(sets: 4, done: 2), count: 12), currentExercise: 7)
        let attributes = CenitActivityAttributes(routineName: long, trainingType: .full, startedAt: .now)
        let size = try JSONEncoder().encode(state).count + JSONEncoder().encode(attributes).count
        #expect(size < 2048, "pesa \(size) bytes")
        #expect(state.rest?.heartRateSamples.count == State.maxPulseSamples)
        #expect(state.rest?.heartRateSamples.first == 168)
        #expect(state.rest?.heartRateSamples.last == 101)
    }

    @Test func setsDoneFollowsPhase() {
        #expect(State.sampleWorking.exerciseSetsDone == 1)
        #expect(State.sampleTimeRest().exerciseSetsDone == 2)
    }

    @Test func workingStateDropsRest() {
        let state = State(exercise: "Remo", set: 1, setCount: 3, load: .init(weight: 40, reps: 8), phase: .working,
                          rest: .init(kind: .time, startedAt: .now, endsAt: .now), next: .finish,
                          setsDone: 0, setsTotal: 3, exercises: [.init(sets: 3, done: 0)], currentExercise: 0)
        #expect(state.rest == nil)
    }

    @Test func delta() {
        var state = State.sampleWorking
        #expect(state.delta == .weight(2))
        state.load = .init(weight: 32, reps: 11)
        #expect(state.delta == .reps(1))
        state.load = .init(weight: 30, reps: 12)
        #expect(state.delta == nil)
        state.lastTime = nil
        #expect(state.delta == nil)
    }

    @Test func restInterval() {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let rest = State.sampleTimeRest(now: now).rest
        #expect(rest?.interval == now.addingTimeInterval(-72)...now.addingTimeInterval(48))
        let manual = State.Rest(kind: .time, startedAt: now, endsAt: nil)
        #expect(manual.interval == nil)
    }
}

/// El intent solo publica la acción; quien la atiende está detrás de `CenitActivityActionHandling`.
@MainActor
@Suite(.serialized) struct ActionTests {
    final class Recorder: CenitActivityActionHandling, @unchecked Sendable {
        var actions: [CenitActivityAction] = []
        func handle(_ action: CenitActivityAction) async { actions.append(action) }
    }

    @Test func intentPublishesToHandler() async throws {
        let recorder = Recorder()
        CenitActivityActions.handler = recorder
        defer { CenitActivityActions.handler = nil }
        _ = try await CenitActivityActionIntent(.skipRest).perform()
        _ = try await CenitActivityActionIntent(.completeSet).perform()
        #expect(recorder.actions == [.skipRest, .completeSet])
        #expect(CenitActivityActions.lastAction == .completeSet)
    }

    @Test func intentPostsNotification() async throws {
        nonisolated(unsafe) var received: String?
        let token = NotificationCenter.default.addObserver(forName: CenitActivityActions.notification, object: nil, queue: nil) {
            received = $0.userInfo?[CenitActivityActions.actionKey] as? String
        }
        defer { NotificationCenter.default.removeObserver(token) }
        _ = try await CenitActivityActionIntent(.extendRest).perform()
        #expect(received == CenitActivityAction.extendRest.rawValue)
    }
}
