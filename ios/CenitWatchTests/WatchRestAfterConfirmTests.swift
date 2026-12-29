import Testing
import Foundation
import CenitCore
import CenitMotion
import CenitDesign
@testable import CenitWatch

/// Al confirmar «¿Cuántas hiciste?» el descanso tardaba en salir: el reloj esperaba a que el iPhone contestara. Cada forma
/// de confirmar debe dejar el descanso en pantalla al instante, sin el iPhone.
@MainActor
@Suite("El descanso sale al confirmar las reps", .serialized)
struct WatchRestAfterConfirmTests {
    /// Con iPhone (espejo), en la serie `done + 1` de press inclinado; el iPhone todavía no contesta nada.
    private func manager(done: Int = 1) -> WorkoutManager {
        let now = Date.now
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-900))
        for i in 0..<done { workout.complete(source: .manual, at: now.addingTimeInterval(TimeInterval(-600 + i * 150))) }
        workout.endRest()
        let m = WorkoutManager.shared
        m.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil, mirrored: true,
                   replica: workout)
        m.primaryChanged(at: .distantPast)
        return m
    }

    private func resting(_ m: WorkoutManager) -> Bool { m.currentState?.display?.phase == .resting && m.prompt == nil }

    @Test("Cada segundo vibra una vez y el final del iPhone no repite el del reloj")
    func restCountdownSignals() {
        let end = Date(timeIntervalSinceReferenceDate: 100)
        var clock = WatchRestCountdown()
        #expect(WatchRestCountdown.delay(until: nil, at: end) == 0.5)
        #expect(WatchRestCountdown.delay(until: end, at: end.addingTimeInterval(-0.25)) == 0.255)
        for second in [3.0, 2.0, 1.0] {
            let tick = end.addingTimeInterval(-second)
            let first = clock.signal(until: end, at: tick)
            let repeated = clock.signal(until: end, at: tick.addingTimeInterval(0.2))
            #expect(first == .click)
            #expect(repeated == nil)
        }
        let zero = clock.signal(until: end, at: end)
        let duplicate = clock.finish(end)
        #expect(zero == .finished)
        #expect(!duplicate)
        let skipped = end.addingTimeInterval(120)
        clock.silence(skipped)
        let late = clock.signal(until: skipped, at: skipped)
        #expect(late == nil)
    }

    @Test("«+30», «−30» y «Empezar» cambian el reloj antes de que responda el iPhone")
    func restControlsUpdateImmediately() throws {
        let m = manager()
        m.primaryAction()
        m.primaryAction()
        var state = try #require(m.currentState)
        state.acknowledgedRestRequests = []
        let end = try #require(state.display?.rest?.endsAt)
        m.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: nil, mirrored: true)

        m.extendRest()
        #expect(m.currentState?.display?.rest?.endsAt == end.addingTimeInterval(30))
        m.shortenRest()
        #expect(m.currentState?.display?.rest?.endsAt == end)
        m.skipRest()
        #expect(m.currentState?.display?.phase == .working)
        #expect(m.currentState?.isResting == false)
    }

    @Test("Con el iPhone lejos, «+30» y «−30» recién tocados siguen contando al cortarse la conexión")
    func restControlsSurviveTheCut() throws {
        let now = Date.now
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-900))
        workout.complete(source: .manual, at: now.addingTimeInterval(-5))
        let end = try #require(workout.rest?.endsAt)
        var state = WorkoutManager.state(of: workout)
        state.acknowledgedRestRequests = []
        let m = WorkoutManager.shared
        for (taps, change) in [([30, 30, 30], 90.0), ([30, 30, -30], 30.0)] {
            m.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: nil, mirrored: true, replica: workout)
            for seconds in taps { m.extendRest(by: seconds) }
            m.connectionLost()
            #expect(m.offline?.rest?.endsAt == end.addingTimeInterval(change))
        }
    }

    @Test("«Hecha» y luego «Listo»")
    func manualReady() throws {
        let m = manager()
        let done = try #require(m.currentState?.display?.setsProgress?.done)
        m.primaryAction()
        let open = try #require(m.prompt)
        #expect(open.isManual)
        #expect(m.currentState?.display?.setsProgress?.done == done + 1)
        m.primaryAction()
        #expect(resting(m))
        #expect(m.currentState?.display?.setsProgress?.done == done + 1)
    }

    @Test("«Hecha», la corona y «Listo»")
    func manualCrown() throws {
        let m = manager()
        m.completeManually()
        m.turnCrown(to: 8)
        m.resolve(try #require(m.prompt).review)
        #expect(resting(m))
    }

    @Test("«Hecha» y se confirma sola")
    func manualAuto() throws {
        let m = manager()
        m.completeManually()
        m.tick(at: .now.addingTimeInterval(20))
        #expect(m.prompt == nil)
        #expect(m.currentState?.display?.phase == .resting || m.currentState?.display?.phase == .working)
    }

    @Test("La serie que contó el reloj: «Listo», corona, 8 s y «Corregir»")
    func counted() throws {
        for path in 0..<4 {
            let m = manager()
            let report = WatchSetReport(ref: m.currentState?.current, start: .now.addingTimeInterval(-30), end: .now,
                                        estimatedReps: 10, confidence: 0.9, repConfidence: 0.9, mobility: .moving)
            m.detectedSet(report, state: m.currentState)
            let open = try #require(m.prompt)
            switch path {
            case 0: m.resolve(open.review)
            case 1: m.turnCrown(to: 12); m.resolve(try #require(m.prompt).review)
            case 2: m.tick(at: open.deadline.addingTimeInterval(1))
            default: m.resolve(open.review(weight: 36, reps: 9))
            }
            #expect(resting(m), "camino \(path)")
        }
    }

    @Test("La última serie del ejercicio descansa antes del que sigue")
    func lastSetOfExercise() throws {
        let m = manager(done: 2)
        m.completeManually()
        m.resolve(try #require(m.prompt).review)
        #expect(resting(m))
        #expect(m.currentState?.display?.exerciseID == "lateral-raise")
    }

    @Test("Del descanso a la serie las pantallas no se enciman: la nueva entra cuando la otra ya salió")
    func noOverlapOnSwap() {
        #expect(WatchMetrics.screenInDelay >= WatchMetrics.screenOutDuration)
    }

    @Test("PU1: el pulso sigue arriba en la serie (también con la muñeca abajo), en la pausa y en «¿Cuántas hiciste?»")
    func pulseEverywhere() throws {
        let m = manager()
        let display = try #require(m.currentState?.display)
        let working = WatchScreens.working(display, now: .now, reduced: true, heartRate: 131)
        #expect(working.headerPulse == 131)
        #expect(WatchScreens.paused(display, now: .now, heartRate: 120).headerPulse == 120)
        m.completeManually()
        let prompt = try #require(m.prompt)
        #expect(WatchScreens.adjusting(prompt, now: .now, unit: .kilograms, heartRate: 140).headerPulse == 140)
        let sure = RepsPrompt(setID: UUID(), ref: nil, logged: 10, weight: 34, setEnd: .now, setNumber: 1, shownAt: .now)
        #expect(WatchScreens.counted(sure, now: .now, heartRate: 140).headerPulse == 140)
        // Sin lectura, el lugar del pulso se queda: «♥ –» si el reloj dice que se perdió.
        let lost = WatchScreens.working(display, now: .now, heartRate: nil)
        #expect(lost.pulseSlot(lost: true) == .some(nil))
        #expect(lost.pulseSlot(lost: false) == nil)
    }
}
