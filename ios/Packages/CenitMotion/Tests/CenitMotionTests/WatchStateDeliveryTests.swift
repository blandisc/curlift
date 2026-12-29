import Foundation
import Testing
@testable import CenitMotion

@Suite("El estado que el iPhone manda al reloj")
struct WatchStateDeliveryTests {
    private func state(resting: Bool, weight: Double = 34) -> WatchSessionState {
        WatchSessionState(routineName: "Empuje B", current: nil, exerciseKey: nil, exerciseName: nil, mobility: nil, weight: weight,
                          plannedReps: 10, isTimed: false, isResting: resting, isFinished: false, display: nil)
    }

    /// Un reloj que guarda lo último que le llegó, y un camino que pierde los envíos que se le digan.
    private struct Trip {
        var delivery = WatchStateDelivery()
        var watch: WatchSessionState?
        var losses = 0
        var waits: [TimeInterval] = []

        mutating func publish(_ state: WatchSessionState) { if delivery.publish(state) { send(state) } }
        mutating func send(_ state: WatchSessionState) {
            guard losses > 0 else { watch = state; return }
            losses -= 1
            if let wait = delivery.failed(state) { waits.append(wait) }
        }
        /// Pasan los segundos del descanso: nadie publica nada nuevo, solo corren los reintentos pedidos.
        mutating func restGoesOn() {
            var next = 0
            while next < waits.count { next += 1; if let state = delivery.retry() { send(state) } }
        }
    }

    @Test("Si se pierde el estado que empieza el descanso, el reloj se entera sin esperar otro cambio", arguments: [1, 2, 6])
    func restReachesTheWatch(losses: Int) {
        var trip = Trip()
        trip.publish(state(resting: false))
        trip.losses = losses
        trip.publish(state(resting: true))
        #expect(trip.watch?.isResting == false)
        trip.restGoesOn()
        #expect(trip.watch?.isResting == true)
        #expect(!trip.delivery.isPending && trip.waits.count == losses)
    }

    @Test("Uno viejo que falla no pisa al nuevo ni pide reintento")
    func oldFailureIsDropped() {
        var delivery = WatchStateDelivery()
        let working = state(resting: false), resting = state(resting: true)
        _ = delivery.publish(working)
        _ = delivery.publish(resting)
        #expect(!delivery.isCurrent(working) && delivery.isCurrent(resting))
        let wait = delivery.failed(working), late = delivery.retry()
        #expect(wait == nil && !delivery.isPending && late == nil)
    }

    @Test("Lo repetido no se manda dos veces, salvo que no haya llegado")
    func repeats() {
        var delivery = WatchStateDelivery()
        let resting = state(resting: true)
        let first = delivery.publish(resting), same = delivery.publish(resting)
        _ = delivery.failed(resting)
        let lost = delivery.publish(resting)
        #expect(first && !same && lost)
    }

    @Test("Insiste cada vez más espaciado, sin pasar de 15 s, y un cambio empieza de nuevo")
    func backsOff() {
        var delivery = WatchStateDelivery()
        let resting = state(resting: true)
        _ = delivery.publish(resting)
        var waits: [TimeInterval] = []
        for _ in 0..<6 {
            waits.append(delivery.failed(resting) ?? 0)
            let second = delivery.failed(resting)
            #expect(second == nil, "un solo reintento a la vez")
            _ = delivery.retry()
        }
        #expect(waits == [2, 4, 8, 15, 15, 15])
        let next = state(resting: false)
        _ = delivery.publish(next)
        let wait = delivery.failed(next)
        delivery.reset()
        let after = delivery.retry()
        #expect(wait == 2 && after == nil)
    }
}
