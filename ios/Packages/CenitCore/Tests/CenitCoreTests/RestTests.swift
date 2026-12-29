import Foundation
import Testing
@testable import CenitCore

@Suite("Descanso")
struct RestTests {
    @Test("Automático por tipo de serie: 60 s calentamiento, 2:00 trabajo, 3:00 pesadas; de 10 reps o más, 3:00 y 3:30")
    func automatic() {
        #expect(RestEngine.plan(after: .warmup, reps: 3, rpe: 9, setting: .automatic) == .timer(seconds: 60, category: .warmup))
        #expect(RestEngine.plan(after: .normal, reps: 10, rpe: nil, setting: .automatic) == .timer(seconds: 180, category: .work))
        #expect(RestEngine.plan(after: .normal, reps: 5, rpe: nil, setting: .automatic) == .timer(seconds: 180, category: .heavy))
        #expect(RestEngine.plan(after: .normal, reps: 6, rpe: nil, setting: .automatic) == .timer(seconds: 120, category: .work))
        #expect(RestEngine.plan(after: .amrap, reps: 12, rpe: 8, setting: .automatic) == .timer(seconds: 210, category: .heavy))
        #expect(RestEngine.plan(after: .normal, reps: 12, rpe: 7.5, setting: .automatic) == .timer(seconds: 180, category: .work))
        #expect(RestEngine.plan(after: .normal, reps: 9, planned: 12, rpe: 10, setting: .automatic) == .timer(seconds: 210, category: .heavy))
        #expect(RestEngine.plan(after: .timed, reps: nil, rpe: nil, setting: .automatic) == .timer(seconds: 120, category: .work))
    }

    @Test("Fijo en pasos de 15 s, entre 0:15 y 10:00")
    func fixedSteps() {
        #expect(RestSetting.fixed(rounding: 100) == .fixed(seconds: 105))
        #expect(RestSetting.fixed(rounding: 97) == .fixed(seconds: 90))
        #expect(RestSetting.fixed(rounding: 5) == .fixed(seconds: 15))
        #expect(RestSetting.fixed(rounding: 1000) == .fixed(seconds: 600))
        #expect(RestEngine.plan(after: .warmup, reps: 10, rpe: nil, setting: .fixed(seconds: 90)) == .timer(seconds: 90, category: .warmup))
    }

    @Test("Manual cuenta hacia arriba y nunca termina solo")
    func manual() {
        let plan = RestEngine.plan(after: .normal, reps: 8, rpe: nil, setting: .manual)
        #expect(plan == .open)
        let status = RestClock.status(plan, elapsed: 10_000)
        #expect(!status.isFinished)
        #expect(status.remaining == nil)
    }

    @Test("Temporizador: cuánto falta y cuándo termina")
    func timer() {
        let plan = RestPlan.timer(seconds: 120, category: .work)
        #expect(RestClock.status(plan, elapsed: 30).remaining == 90)
        #expect(!RestClock.status(plan, elapsed: 30).isFinished)
        #expect(RestClock.status(plan, elapsed: 120).isFinished)
        #expect(RestClock.status(plan, elapsed: 500).remaining == 0)
    }

    @Test("Regla dura: con el pulso ya abajo, una serie pesada no termina antes de 2:00")
    func heavyMinimumNeverShortened() {
        let plan = RestEngine.plan(after: .normal, reps: 3, rpe: nil, setting: .defaultRecovery)
        guard case .heartRate(_, let minimum, _, _, let category) = plan else { Issue.record("no es por FC"); return }
        #expect(category == .heavy)
        #expect(minimum == 120)
        let early = RestClock.status(plan, elapsed: 60, heartRate: 100, peak: 160)
        #expect(early.targetHeartRate == 112)
        #expect(early.phase == .waitingForMinimum)
        #expect(!early.isFinished)
        #expect(early.remaining == 60)
        let later = RestClock.status(plan, elapsed: 120, heartRate: 100, peak: 160)
        #expect(later.isFinished)
        #expect(later.phase == .heartRateReached)
    }

    @Test("RPE 8 o más también es pesada, aunque sean 10 reps")
    func heavyByRPE() {
        let plan = RestEngine.plan(after: .normal, reps: 10, rpe: 8, setting: .heartRateBelow(bpm: 110))
        #expect(RestClock.status(plan, elapsed: 100, heartRate: 100).isFinished == false)
        #expect(RestClock.status(plan, elapsed: 100, heartRate: 100).remaining == 20)
    }

    @Test("Aunque se configure un mínimo menor, el de pesadas no baja de 2:00")
    func heavyMinimumClamped() {
        let durations = RestDurations(heartRateMinimum: [.warmup: 30, .work: 60, .heavy: 45])
        #expect(durations.minimumSeconds(.heavy) == 120)
        let plan = RestEngine.plan(after: .normal, reps: 2, rpe: nil, setting: .heartRateBelow(bpm: 110), durations: durations)
        #expect(RestClock.status(plan, elapsed: 60, heartRate: 90).isFinished == false)
        #expect(durations.minimumSeconds(.work) == 60)
    }

    @Test("En una serie de trabajo el pulso no termina antes del mínimo de 2:00 (como el canvas)")
    func workSetShortensToMinimum() {
        let plan = RestEngine.plan(after: .normal, reps: 10, rpe: nil, setting: .heartRateBelow(bpm: 110))
        #expect(RestClock.status(plan, elapsed: 125, heartRate: 109).isFinished)
        #expect(RestClock.status(plan, elapsed: 80, heartRate: 109).remaining == 40)
    }

    @Test("Esperando el pulso no se sabe cuánto falta; al máximo termina")
    func waitingAndMaximum() {
        let plan = RestEngine.plan(after: .normal, reps: 10, rpe: nil, setting: .heartRateBelow(bpm: 110))
        let waiting = RestClock.status(plan, elapsed: 150, heartRate: 130)
        #expect(waiting.phase == .waitingForHeartRate)
        #expect(waiting.remaining == nil)
        let maxed = RestClock.status(plan, elapsed: 240, heartRate: 130)
        #expect(maxed.phase == .maximumReached)
        #expect(maxed.isFinished)
    }

    @Test("Sin señal, sin pico o sin zonas vuelve al tiempo automático")
    func fallback() {
        let recovery = RestEngine.plan(after: .normal, reps: 10, rpe: nil, setting: .defaultRecovery)
        let noSignal = RestClock.status(recovery, elapsed: 100, heartRate: nil, peak: 160)
        #expect(noSignal.phase == .fallbackCounting)
        #expect(noSignal.remaining == 80)
        #expect(RestClock.status(recovery, elapsed: 180, heartRate: 90, peak: nil).phase == .fallbackDone)
        let zone = RestEngine.plan(after: .normal, reps: 10, rpe: nil, setting: .heartRateZone(zone: 1))
        #expect(RestClock.status(zone, elapsed: 100, heartRate: 100, zones: nil).phase == .fallbackCounting)
    }

    @Test("Zona de Salud: listo bajo el techo de la zona")
    func zone() {
        let plan = RestEngine.plan(after: .normal, reps: 10, rpe: nil, setting: .heartRateZone(zone: 1))
        let zones = HeartRateZones(upperBounds: [120, 140, 155, 170])
        #expect(RestClock.status(plan, elapsed: 130, heartRate: 118, zones: zones).isFinished)
        #expect(RestClock.status(plan, elapsed: 100, heartRate: 125, zones: zones).targetHeartRate == 120)
    }

    @Test("Alcance: la serie gana al ejercicio y el ejercicio a todos; «Todos» quita los ajustes propios")
    func scopes() {
        var prefs = RestPreferences()
        let ref = SetRef(slot: "bench", index: 2)
        prefs.apply(.fixed(seconds: 150), scope: .thisExercise, set: ref, exerciseID: "bench")
        prefs.apply(.manual, scope: .thisSet, set: ref, exerciseID: "bench")
        #expect(prefs.setting(for: ref, exerciseID: "bench") == .manual)
        #expect(prefs.setting(for: SetRef(slot: "bench", index: 3), exerciseID: "bench") == .fixed(seconds: 150))
        #expect(prefs.setting(for: SetRef(slot: "dips", index: 0), exerciseID: "dips") == .automatic)
        prefs.apply(.fixed(seconds: 60), scope: .thisExercise, set: SetRef(slot: "row", index: 0), exerciseID: "row")
        prefs.apply(.defaultRecovery, scope: .always, set: ref, exerciseID: "bench")
        #expect(prefs.setting(for: SetRef(slot: "row", index: 0), exerciseID: "row") == .defaultRecovery, "«Todos» es todos")
        #expect(prefs.setting(for: ref, exerciseID: "bench") == .defaultRecovery)
        #expect(prefs.setting(for: SetRef(slot: "dips", index: 0), exerciseID: "dips") == .defaultRecovery)
    }

    @Test("−30 s por tiempo nunca baja de «ya»; +30 s es lo de siempre")
    func shortenTimer() {
        let plan = RestPlan.timer(seconds: 120, category: .work)
        #expect(plan.adjusted(by: -30, elapsed: 20) == .timer(seconds: 90, category: .work))
        // Faltan 10: quitar 30 termina el descanso ahora, no lo deja en negativo.
        #expect(plan.adjusted(by: -30, elapsed: 110) == .timer(seconds: 110, category: .work))
        #expect(plan.adjusted(by: -30, elapsed: 109.4) == .timer(seconds: 110, category: .work))
        // Ya terminó: no cambia.
        #expect(plan.adjusted(by: -30, elapsed: 130) == plan)
        #expect(plan.adjusted(by: 30, elapsed: 50) == .timer(seconds: 150, category: .work))
        #expect(plan.canShorten(elapsed: 119))
        #expect(!plan.canShorten(elapsed: 120))
    }

    @Test("PD-A: en una serie pesada, −30 s nunca baja de 2:00; ahí se apaga")
    func shortenHeavyFloor() {
        let timer = RestPlan.timer(seconds: 180, category: .heavy)
        #expect(timer.adjusted(by: -30, elapsed: 10) == .timer(seconds: 150, category: .heavy))
        #expect(timer.adjusted(by: -60, elapsed: 10) == .timer(seconds: 120, category: .heavy))
        let atFloor = RestPlan.timer(seconds: 120, category: .heavy)
        #expect(!atFloor.canShorten(elapsed: 10))
        #expect(atFloor.adjusted(by: -30, elapsed: 10) == atFloor)
        let pulse = RestPlan.heartRate(target: .recovery(drop: 0.3), minimumSeconds: 120, maximumSeconds: 240,
                                       fallbackSeconds: 120, category: .heavy)
        #expect(!pulse.canShorten(elapsed: 10))
        #expect(pulse.adjusted(by: -30, elapsed: 10) == pulse)
        // +30 s sigue sumando y, después, −30 s regresa al mínimo, no más abajo.
        let longer = pulse.adjusted(by: 30, elapsed: 10)
        #expect(longer.canShorten(elapsed: 10))
        #expect(longer.adjusted(by: -30, elapsed: 10) == pulse)
    }

    @Test("−30 s por pulso mueve el mínimo sin bajar de lo transcurrido; pasado el mínimo, se apaga (DF-A)")
    func shortenHeartRate() {
        let plan = RestPlan.heartRate(target: .recovery(drop: 0.3), minimumSeconds: 120, maximumSeconds: 240,
                                      fallbackSeconds: 120, category: .work)
        #expect(plan.adjusted(by: -30, elapsed: 10) == .heartRate(target: .recovery(drop: 0.3), minimumSeconds: 90,
                                                                  maximumSeconds: 210, fallbackSeconds: 90, category: .work))
        // A 1:40, el mínimo baja a 1:40 (no a 1:30) y lo demás se recorre lo mismo.
        #expect(plan.adjusted(by: -30, elapsed: 100) == .heartRate(target: .recovery(drop: 0.3), minimumSeconds: 100,
                                                                   maximumSeconds: 220, fallbackSeconds: 100, category: .work))
        #expect(plan.canShorten(elapsed: 100))
        // Ya pasó el mínimo: nada que quitar.
        #expect(!plan.canShorten(elapsed: 120))
        #expect(plan.adjusted(by: -30, elapsed: 150) == plan)
        #expect(plan.adjusted(by: 30, elapsed: 150) == plan.extended(by: 30))
        // El respaldo más corto que el mínimo nunca baja de lo transcurrido.
        let warmup = RestPlan.heartRate(target: .below(bpm: 110), minimumSeconds: 90, maximumSeconds: 180,
                                        fallbackSeconds: 60, category: .warmup)
        #expect(warmup.adjusted(by: -30, elapsed: 70) == .heartRate(target: .below(bpm: 110), minimumSeconds: 70,
                                                                    maximumSeconds: 160, fallbackSeconds: 60, category: .warmup))
    }

    @Test("Manual y sin descanso: ±30 no hacen nada")
    func shortenOpen() {
        #expect(RestPlan.open.adjusted(by: -30, elapsed: 10) == .open)
        #expect(!RestPlan.open.canShorten(elapsed: 0))
        #expect(!RestPlan.none(.sessionEnd).canShorten(elapsed: 0))
    }

    @Test func zoneOfPulse() {
        let zones = HeartRateZones(upperBounds: [120, 140, 155, 170])
        #expect(zones.zone(of: 100) == 1)
        #expect(zones.zone(of: 120) == 1)
        #expect(zones.zone(of: 141) == 3)
        #expect(zones.zone(of: 200) == 5)
        #expect(HeartRateZones(upperBounds: [110, 130, 150, 170, .infinity]).zone(of: 250) == 5)
        #expect(HeartRateZones(upperBounds: []).zone(of: 130) == nil)
    }
}
