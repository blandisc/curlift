import Foundation
import Testing
import CenitCore
@testable import CenitMotion

/// El reloj se actualiza después que el iPhone: los dos entienden lo de la versión anterior.
@Suite("Reloj e iPhone con versiones distintas")
struct WatchVersionsTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_003_600)

    /// Los toques como los conoce la 2612.28.1.
    private enum Before: Codable, Equatable {
        case addSet(slot: String)
        case addExercise(key: String)
    }

    private func session(exercises: Int = 2, sets: Int = 3) -> WorkoutSession {
        WorkoutSession(routineID: "r", routineName: "Empuje B", exercises: (0..<exercises).map { n in
            SessionExercise(exerciseID: "ejercicio-de-prueba-\(n)", name: "Press inclinado con mancuernas \(n)",
                            sets: Array(repeating: .work(34, reps: 10), count: sets))
        }, restPreferences: RestPreferences(always: .automatic), startedAt: start)
    }

    private func copy(of session: WorkoutSession) -> OfflineWorkout {
        OfflineWorkout(snapshot: WatchSessionSnapshot(routineKey: "r", trainingType: "empuje", unit: .kilograms, session: session,
                                                      lastTimes: [:], rest: nil, zones: nil))
    }

    @Test("Un iPhone de antes entiende los toques de ahora, y al revés")
    func tapsBothWays() throws {
        let now = WatchAction.addSet(slot: "a", id: UUID())
        #expect(try WatchJSON.decoder().decode(Before.self, from: WatchJSON.encoder().encode(now)) == .addSet(slot: "a"))
        let pick = WatchAction.addExercise(key: "squat", id: UUID())
        #expect(try WatchJSON.decoder().decode(Before.self, from: WatchJSON.encoder().encode(pick)) == .addExercise(key: "squat"))
        let old = try WatchJSON.decoder().decode(WatchAction.self, from: WatchJSON.encoder().encode(Before.addSet(slot: "a")))
        #expect(old == .addSet(slot: "a") && old.tapID == nil)
    }

    @Test("Un estado y un cierre de antes, sin los datos nuevos, se leen y se aplican")
    func oldStateAndFinish() throws {
        let old = #"{"state":{"_0":{"routineName":"Empuje B","isTimed":false,"isResting":false,"isFinished":false}}}"#
        guard case .state(let state) = try WatchMessage.decode(Data(old.utf8)) else { Issue.record("No se leyó"); return }
        var order = WatchStateOrder()
        let first = order.accepts(state), second = order.accepts(state)
        #expect(first && second, "Sin hora, siempre vale")
        var watch = copy(of: session())
        _ = watch.complete(source: .manual, at: start.addingTimeInterval(60))
        let close = try watch.finish(at: start.addingTimeInterval(90)).encoded()
        var json = try #require(try JSONSerialization.jsonObject(with: close) as? [String: Any])
        let new = json.removeValue(forKey: "onPhone")
        #expect(new != nil)
        let item = try WatchOfflineItem.decode(JSONSerialization.data(withJSONObject: json))
        #expect(item.onPhone == nil)
    }

    @Test("El estado más nuevo manda aunque llegue antes; repetido o con el iPhone en otra hora, vale")
    func order() throws {
        let plain = WatchSessionState(routineName: "Empuje B", current: nil, exerciseKey: nil, exerciseName: nil, mobility: nil,
                                      weight: nil, plannedReps: nil, isTimed: false, isResting: false, isFinished: false)
        func sent(_ seconds: TimeInterval) throws -> WatchSessionState {
            let data = try WatchMessage.state(plain).stamped(at: start.addingTimeInterval(seconds)).encoded()
            guard case .state(let state) = try WatchMessage.decode(data) else { throw CocoaError(.coderInvalidValue) }
            return state
        }
        var order = WatchStateOrder()
        var results: [Bool] = []
        for seconds: TimeInterval in [10, 8, 10, 11, -3600] {
            let state = try sent(seconds)
            results.append(order.accepts(state))
        }
        #expect(results == [true, false, true, true, true])
    }

    @Test("El cierre dice qué series ya estaban en el iPhone; una deshecha y vuelta a marcar aquí, no")
    func finishKnowsWhatThePhoneHad() throws {
        var phone = session()
        for minute in 1...2 { _ = phone.logCurrent(.target(.work(34, reps: 10), source: .manual), at: start.addingTimeInterval(Double(minute) * 60)) }
        var watch = copy(of: phone)
        _ = watch.undoLast()
        for minute in 3...4 {
            _ = watch.complete(source: .manual, at: start.addingTimeInterval(Double(minute) * 60))
            watch.endRest()
        }
        let item = watch.finish(at: start.addingTimeInterval(300))
        #expect(watch.session.logs.count == 3)
        #expect(item.onPhone == [phone.logs[0].ref])
        var alone = OfflineWorkout(routine: WatchPlannedRoutine(key: "r", name: "R", trainingType: "empuje", day: start, session: session(), lastTimes: [:]),
                                   unit: .kilograms, startedAt: start)
        _ = alone.complete(source: .manual, at: start)
        let close = alone.finish(at: start.addingTimeInterval(60))
        #expect(close.onPhone == nil)
    }

    /// `transferUserInfo` y `sendMessageData` aceptan 65,536 bytes: algo más grande no sale nunca.
    @Test("Una sesión larga (12 ejercicios de 5 series) cabe en un mensaje")
    func longSessionFits() throws {
        var watch = copy(of: session(exercises: 12, sets: 5))
        for n in 0..<60 {
            _ = watch.complete(source: .manual, at: start.addingTimeInterval(Double(n) * 180))
            watch.endRest()
        }
        #expect(watch.session.logs.count == 60)
        let last = try #require(watch.session.logs.last?.ref)
        let set = try #require(watch.item(for: last)).encoded().count
        let finish = try watch.finish(at: start.addingTimeInterval(12_000)).encoded().count
        #expect(set < 65_536 && finish < 65_536, "serie \(set) · cierre \(finish) bytes")
    }
}
