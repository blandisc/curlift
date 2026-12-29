import Testing
import Foundation
import CenitCore
@testable import CenitMotion

/// «−30» y «+30» del descanso donde más se atoran: el último segundo, la pausa, sin iPhone y con varios toques seguidos.
@Suite("«−30» y «+30» del descanso")
struct WatchRestButtonsTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// La copia del iPhone descansando: `total` segundos desde `start`.
    func resting(_ total: Int, _ category: RestCategory = .work) -> OfflineWorkout {
        var workout = OfflineWorkout(routine: sampleRoutine(day: start), unit: .kilograms, startedAt: start.addingTimeInterval(-60))
        workout.complete(source: .manual, at: start)
        workout.endRest()
        let rest = WatchSetDisplay.Rest(startedAt: start, endsAt: start.addingTimeInterval(TimeInterval(total)))
        return OfflineWorkout(snapshot: WatchSessionSnapshot(
            routineKey: workout.routineKey, trainingType: workout.trainingType, unit: .kilograms, session: workout.session,
            lastTimes: [:], rest: rest, zones: nil, restPlan: .timer(seconds: total, category: category)))
    }

    func total(_ workout: OfflineWorkout) -> TimeInterval? { workout.rest?.endsAt?.timeIntervalSince(start) }

    @Test("En el último segundo, «+30» alarga y «−30» termina, sin quedar en negativo")
    func lastSecond() {
        let late = start.addingTimeInterval(89.5)
        var more = resting(90)
        more.extendRest(by: 30, at: late)
        #expect(total(more) == 120)
        let ended = more.endRestIfDone(at: start.addingTimeInterval(90))
        #expect(!ended)
        var less = resting(90)
        less.extendRest(by: -30, at: late)
        #expect(total(less) == 90)
        let done = less.endRestIfDone(at: start.addingTimeInterval(90))
        #expect(done)
        less.extendRest(by: 30, at: start.addingTimeInterval(91))
        #expect(less.rest == nil, "Terminado, un toque tardío no lo revive")
    }

    @Test("En pausa no cambian nada, y al seguir quitan sobre lo que de verdad falta")
    func paused() {
        var workout = resting(90)
        let didPause = workout.pause(at: start.addingTimeInterval(20))
        #expect(didPause)
        let later = start.addingTimeInterval(60)
        #expect(workout.display(at: later).canShortenRest == false)
        workout.extendRest(by: 30, at: later)
        workout.extendRest(by: -30, at: later)
        #expect(total(workout) == 90)
        let didResume = workout.resume(at: start.addingTimeInterval(200))
        #expect(didResume)
        workout.extendRest(by: -30, at: start.addingTimeInterval(200))
        #expect(total(workout) == 240, "Faltaban 70 s: quedan 40")
    }

    @Test("Varios toques seguidos: cada «+30» cuenta y «−30» se detiene en ya")
    func quickTaps() {
        var workout = resting(90)
        let now = start.addingTimeInterval(10)
        for _ in 0..<5 { workout.extendRest(by: 30, at: now) }
        #expect(total(workout) == 240)
        for _ in 0..<20 { workout.extendRest(by: -30, at: now) }
        #expect(total(workout) == 10)
        #expect(workout.display(at: now).canShortenRest == false)
    }

    @Test("Sin iPhone, «−30» tampoco baja una pesada de 2:00")
    func heavyFloorWithoutPhone() {
        var workout = resting(180, .heavy)
        for _ in 0..<5 { workout.extendRest(by: -30, at: start.addingTimeInterval(5)) }
        #expect(total(workout) == 120)
        #expect(workout.display(at: start.addingTimeInterval(5)).canShortenRest == false)
    }

    @Test("Los toques que el iPhone no confirmó se aplican al cortarse; uno de otro descanso, no")
    func unconfirmedTaps() {
        var workout = resting(90)
        func tap(_ change: WatchRestRequest.Change, of rest: Date) -> WatchRestRequest {
            WatchRestRequest(workout: workout.workoutID, startedAt: rest, nextSet: workout.session.current,
                             pressedAt: start.addingTimeInterval(10), change: change)
        }
        let plus = tap(.adjust(seconds: 30), of: start), minus = tap(.adjust(seconds: -30), of: start)
        let old = tap(.skip, of: start.addingTimeInterval(-300)), skip = tap(.skip, of: start)
        workout.apply(plus)
        workout.apply(plus)
        workout.apply(minus)
        workout.apply(old)
        #expect(total(workout) == 120)
        workout.apply(skip)
        #expect(workout.rest == nil)
    }

    @Test("Con iPhone, «−30» se apaga solo cuando ya no quita nada, sin esperar otro estado")
    func turnsOffOnTime() {
        var display = resting(90).display(at: start)
        display.canShortenRest = true
        display.restPlan = .heartRate(target: .below(bpm: 110), minimumSeconds: 60, maximumSeconds: 240, fallbackSeconds: 90, category: .work)
        #expect(display.shortensRest(at: start.addingTimeInterval(59)) == true)
        #expect(display.shortensRest(at: start.addingTimeInterval(61)) == false)
        display.clockPausedAt = start.addingTimeInterval(20)
        #expect(display.shortensRest(at: start.addingTimeInterval(30)) == false)
        display.restPlan = nil
        #expect(display.shortensRest(at: start.addingTimeInterval(61)) == true, "Un iPhone de antes: lo que él diga")
    }
}
