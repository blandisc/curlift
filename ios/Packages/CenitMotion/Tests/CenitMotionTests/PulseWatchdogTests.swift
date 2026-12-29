import Foundation
import Testing
@testable import CenitMotion

struct PulseWatchdogTests {
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    @Test func sinEntrenamientoDeSaludNoHayPulso() {
        let dog = PulseWatchdog()
        #expect(dog.status(at: t0, session: nil, workoutPaused: false) == .unavailable)
        var started = PulseWatchdog()
        started.begin(at: t0)
        #expect(started.status(at: t0, session: .ended, workoutPaused: false) == .unavailable)
    }

    @Test func esperaLaPrimeraYLuegoEstaVivo() {
        var dog = PulseWatchdog()
        dog.begin(at: t0)
        #expect(dog.status(at: t0.addingTimeInterval(5), session: .running, workoutPaused: false) == .waiting)
        dog.sample(at: t0.addingTimeInterval(6))
        #expect(dog.status(at: t0.addingTimeInterval(10), session: .running, workoutPaused: false) == .live)
        #expect(dog.isFresh(at: t0.addingTimeInterval(21)))
    }

    @Test func quinceSegundosCalladoSeVuelveAPedirCadaQuince() {
        var dog = PulseWatchdog()
        dog.begin(at: t0)
        dog.sample(at: t0)
        #expect(dog.check(at: t0.addingTimeInterval(10), session: .running, workoutPaused: false) == .none)
        #expect(!dog.isFresh(at: t0.addingTimeInterval(16)))
        #expect(dog.status(at: t0.addingTimeInterval(16), session: .running, workoutPaused: false) == .stalled)
        #expect(dog.check(at: t0.addingTimeInterval(16), session: .running, workoutPaused: false) == .requestAgain)
        #expect(dog.check(at: t0.addingTimeInterval(20), session: .running, workoutPaused: false) == .none)
        #expect(dog.check(at: t0.addingTimeInterval(31), session: .running, workoutPaused: false) == .requestAgain)
        // Vuelve el pulso: vivo otra vez y sin reintentos.
        dog.sample(at: t0.addingTimeInterval(32))
        #expect(dog.status(at: t0.addingTimeInterval(33), session: .running, workoutPaused: false) == .live)
        #expect(dog.check(at: t0.addingTimeInterval(40), session: .running, workoutPaused: false) == .none)
    }

    @Test func saludEnPausaSinQueLaSesionLoEsteSeReanudaTrasDiezSegundos() {
        var dog = PulseWatchdog()
        dog.begin(at: t0)
        #expect(dog.check(at: t0.addingTimeInterval(1), session: .paused, workoutPaused: false) == .none)
        #expect(dog.check(at: t0.addingTimeInterval(5), session: .paused, workoutPaused: false) == .none)
        #expect(dog.check(at: t0.addingTimeInterval(11), session: .paused, workoutPaused: false) == .resume)
    }

    @Test func laPausaDelIPhoneLlegaATiempoYNoSeReanuda() {
        var dog = PulseWatchdog()
        dog.begin(at: t0)
        #expect(dog.check(at: t0.addingTimeInterval(1), session: .paused, workoutPaused: false) == .none)
        // Llega la pausa del iPhone: es a propósito.
        #expect(dog.check(at: t0.addingTimeInterval(2), session: .paused, workoutPaused: true) == .none)
        #expect(dog.check(at: t0.addingTimeInterval(60), session: .paused, workoutPaused: true) == .none)
        #expect(dog.status(at: t0.addingTimeInterval(60), session: .paused, workoutPaused: true) == .paused)
    }

    @Test func sinEntrenamientoNoSeHaceNada() {
        var dog = PulseWatchdog()
        #expect(dog.check(at: t0, session: .running, workoutPaused: false) == .none)
        dog.begin(at: t0)
        #expect(dog.check(at: t0.addingTimeInterval(60), session: .ended, workoutPaused: false) == .none)
        dog.stop()
        #expect(dog.startedAt == nil)
    }

    @Test func elRelevoVaSoloSinEspejoYCadaCincoSegundos() {
        #expect(!PulseWatchdog.shouldRelay(mirrored: true, lastRelayAt: nil, at: t0))
        #expect(PulseWatchdog.shouldRelay(mirrored: false, lastRelayAt: nil, at: t0))
        #expect(!PulseWatchdog.shouldRelay(mirrored: false, lastRelayAt: t0, at: t0.addingTimeInterval(3)))
        #expect(PulseWatchdog.shouldRelay(mirrored: false, lastRelayAt: t0, at: t0.addingTimeInterval(5)))
    }

    @Test func elPulsoViajaEnJSON() throws {
        let message = WatchMessage.heartRate(bpm: 132, at: t0)
        #expect(try WatchMessage.decode(message.encoded()) == message)
    }
}
