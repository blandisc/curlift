import Testing
import HealthKit
import Foundation
import CenitCore
import CenitDesign
import CenitMotion
@testable import CenitWatch

/// Del dato a la pantalla: los textos de las cuatro pantallas del diseño (en español de México).
@MainActor
@Suite("Reloj v1: lo que dice cada pantalla")
struct WatchScreenMappingTests {
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// Serie 3 de 3 de press inclinado, a 31:05 de empezar.
    func working() -> OfflineWorkout {
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-(31 * 60 + 5)))
        workout.complete(source: .manual, at: now.addingTimeInterval(-300))
        workout.complete(source: .manual, at: now.addingTimeInterval(-150))
        workout.endRest()
        return workout
    }

    @Test("En serie (lienzo 58): \"Serie 3 de 3\", 34 kg × 10, la vez pasada, lo que sube y el riel de sus series")
    func enSerie() {
        let c = WatchScreens.working(working().display, now: now)
        #expect(c.top == "Serie 3" && c.topDetail == "de 3")
        #expect(c.line == "Press inclinado")
        #expect(c.big == "34" && c.shoulder == "kg" && c.reps == "10")
        #expect(c.unit == "kg × 10")
        #expect(c.caption == "Antes 32 × 10")
        #expect(c.tag == "+2 kg")
        #expect(c.primary == "Hecha")
        #expect(c.bigAccessibility == "34 kilos, 10 repeticiones")
        // El riel, un tramo por serie del ejercicio; «Serie 3 de 3» lo lee VoiceOver.
        #expect(c.rail == .sets([.done, .done, .current]))
        #expect(c.railAccessibility == "Serie 3 de 3")
        #expect(c.focus == .set)
        guard case .time(let time) = c.corner else { Issue.record("Sin tiempo"); return }
        #expect(time == "31:05")
    }

    @Test("Sin peso se dicen las reps («10 reps», no «0 kg × 10») y la ayuda de la máquina como ayuda")
    func sinPesoYConAyuda() {
        var display = working().display
        display.load = WatchLoad(weight: 0, reps: 10)
        display.lastTime = WatchLoad(weight: 0, reps: 8)
        var c = WatchScreens.working(display, now: now)
        #expect(c.big == "10" && c.shoulder == "reps" && c.reps == nil && c.unit == "reps")
        #expect(c.caption == "Antes 8 reps")
        #expect(c.bigAccessibility == "10 repeticiones")
        #expect(WatchScreens.nextLoad(display) == "10 reps")
        // Con la corona se elige el peso: ahí sí es el peso, aunque pase por cero.
        c = WatchScreens.working(display, now: now, editingWeight: 0)
        #expect(c.big == "0" && c.shoulder == "kg" && c.reps == "10")
        display.load = WatchLoad(weight: -25, reps: 10)
        display.lastTime = WatchLoad(weight: -30, reps: 8)
        c = WatchScreens.working(display, now: now)
        #expect(c.big == "25" && c.shoulder == "kg ayuda" && c.reps == "10")
        #expect(c.caption == "Antes ayuda 30 kg × 8")
        #expect(WatchScreens.nextLoad(display) == "ayuda 25 kg × 10")
    }

    @Test("RL-A: en el descanso propone otro peso; con la corona, sin propuesta o con la muñeca abajo, no")
    func otroPeso() {
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        workout.complete(source: .manual, at: now.addingTimeInterval(-30))
        var display = workout.display
        #expect(WatchScreens.resting(display, now: now, heartRate: nil).offer == nil)
        display.offer = .init(weight: 32, harder: true)
        for pulse in [nil, WatchSetDisplay.PulseRest(target: 110, minimumSeconds: 120)] {
            display.pulseRest = pulse
            let c = WatchScreens.resting(display, now: now, heartRate: 130)
            #expect(c.offerReason == "Salió pesada" && c.line == display.exercise, "El nombre no cede su lugar")
            #expect(c.offer == WatchText.glued("Usar 32 kg"))
        }
        #expect(WatchScreens.resting(display, now: now, heartRate: 130, editingWeight: 30).offer == nil)
        #expect(WatchScreens.resting(display, now: now, heartRate: 130, reduced: true).offer == nil)
        display.offer = .init(weight: 36, harder: false)
        #expect(WatchScreens.resting(display, now: now, heartRate: 130).offerReason == "Sobraron reps")
    }

    @Test("La ficha conserva la serie, el historial y el ejercicio que abrió el video")
    func exercisePage() {
        var display = working().display
        display.exerciseDetail = WatchDemo.inclineDetail
        let original = display
        let page = WatchExercisePage(display)
        #expect(display == original)
        #expect(page.name == display.exercise)
        #expect(page.detail?.technique.count == 2)
        #expect(page.detail?.history.count == 3)
        #expect(page.detail?.history.first?.contains(" · ") == true)
        #expect(page.last == "34 kg × 10")
        #expect(page.detail?.best == page.last)
        #expect(page.combinedMark)
        display.exerciseDetail?.lastIsRecord = false
        #expect(!WatchExercisePage(display).combinedMark)
        display.exerciseDetail?.lastIsRecord = nil
        #expect(!WatchExercisePage(display).combinedMark)
        #expect(page.detail?.oneRepMax == "42 kg")
        #expect(page.detail?.change30Days == "+16 %")
        #expect(page.videoRequest(currentKey: display.exerciseID) == .action(.openExerciseVideo(key: "incline-press")))
        #expect(page.videoRequest(currentKey: "bench-press") == nil)
        #expect(page.videoRequest(currentKey: nil) == nil)
        display.exerciseID = nil
        #expect(WatchExercisePage(display).videoRequest(currentKey: display.exerciseID) == nil)
        #expect(page.key == "incline-press")
    }

    @Test("La ficha en descanso sin datos conserva la última serie y no ofrece video")
    func exercisePageDuringRest() {
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        workout.complete(source: .manual, at: now.addingTimeInterval(-30))
        var display = workout.display
        display.exerciseDetail = nil
        display.lastTime = WatchLoad(weight: 32, reps: 10)
        let page = WatchExercisePage(display)
        #expect(display.phase == .resting)
        #expect(page.last?.contains("32") == true)
        display.seconds = 45
        #expect(WatchExercisePage(display).last == nil)
        #expect(page.videoRequest(currentKey: display.exerciseID) == nil)
    }

    @Test("El lado y el nombre se leen sin otro aro junto al ejercicio")
    func sideKeepsNameWithoutRing() {
        var display = working().display
        display.exercise = "Remo con mancuerna"
        #expect(WatchScreens.working(display, now: now).line == display.exercise)
        for side in [SetSide.left, .right] {
            display.side = side.rawValue
            let screen = WatchScreens.working(display, now: now)
            #expect(screen.line == display.exercise)
            #expect(screen.notice == (side == .left ? WatchText.leftSide : WatchText.rightSide))
        }
    }

    @Test("TX1: con y sin iPhone la pantalla es la misma; el aviso del iPhone solo cuando importa")
    func sinIPhone() {
        let plain = WatchScreens.working(working().display, now: now)
        #expect(plain.top == "Serie 3")
        #expect(plain.caption == "Antes 32 × 10")
        let saved = WatchScreens.working(working().display, now: now, notice: .savedOnWatch)
        #expect(saved.caption == "Se guarda en tu reloj")
        let lost = WatchScreens.working(working().display, now: now, notice: .unreachable)
        #expect(lost.caption == "Sin conexión al iPhone")
        #expect(lost.captionTone == .review)
        // El aviso toma el lugar del ejercicio, en blanco y con `iphone.slash`.
        #expect(lost.notice == "Sin conexión al iPhone" && lost.noticeIcon == "iphone.slash")
    }

    @Test("TX1: la primera serie de cada ejercicio dice dónde vas en la rutina")
    func ejercicioIdeN() {
        let fresh = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now)
        #expect(WatchScreens.working(fresh.display, now: now).top.hasPrefix("Ejercicio 1 de"))
    }

    @Test("HS1: después de «Hecha», «¿Cuántas reps?» con «Listo» y «Deshacer»")
    func despuesDeHecha() {
        var prompt = RepsPrompt(setID: UUID(), ref: SetRef(slot: "a", index: 2), logged: 10, weight: 34,
                                setEnd: now.addingTimeInterval(-1), setNumber: 3, shownAt: now.addingTimeInterval(-1),
                                quality: .notCounted, confirmAfter: 3, isManual: true)
        var c = WatchScreens.adjusting(prompt, now: now, unit: .kilograms)
        #expect(c.top == "Serie 3 hecha")
        #expect(c.line == "¿Cuántas reps?")
        #expect(c.big == "10")
        #expect(c.unit == "reps" && c.caption == "a 34 kg")
        #expect(c.crownActive && c.dial == [12, 11, 10, 9, 8])
        #expect(c.primary == "Listo" && c.secondary == "Deshacer")
        #expect(c.primaryHint == "Se queda en 2 segundos")
        prompt.turnCrown(to: 8, at: now)
        c = WatchScreens.adjusting(prompt, now: now, unit: .kilograms)
        #expect(c.big == "8")
        #expect(prompt.review == .corrected(reps: 8))
    }

    @Test("Tu reloj contó la serie: la pregunta, el contador de 8 s y la ayuda de la corona")
    func contoLaSerie() {
        var prompt = RepsPrompt(setID: UUID(), ref: nil, logged: 10, weight: 34, setEnd: now.addingTimeInterval(-4), setNumber: 3,
                                shownAt: now.addingTimeInterval(-2))
        var c = WatchScreens.counted(prompt, now: now)
        #expect(c.top == "Serie 3 hecha")
        // La pregunta arriba, un solo número subrayado y «reps · con 34 kg» debajo.
        #expect(c.line == "¿Cuántas hiciste?")
        #expect(c.big == "10" && c.bigEditable && c.dial == nil)
        #expect(c.caption == "reps\u{00A0}· con 34 kg")
        #expect(c.primary == "Listo" && c.secondary == "Corregir", "Los botones dicen lo que hacen")
        // El riel se vacía solo y fluido entre el aviso y los 8 s (no lo dice el botón).
        #expect(c.rail == .draining(now.addingTimeInterval(-2)...now.addingTimeInterval(6)))
        guard case .draining(let range) = c.rail else { Issue.record("El riel no se vacía solo"); return }
        #expect(WatchRailMode.left(range, at: now) == 0.75, "El tiempo que queda lo dice el riel, no el botón (U5)")
        #expect(c.primaryHint == "Se confirma sola en 6 segundos")
        #expect(c.bigHint == "Gira la Digital Crown para corregir")
        prompt.turnCrown(to: 1, at: now)
        c = WatchScreens.counted(prompt, now: now)
        #expect(c.big == "1" && c.line == "¿Cuántas hiciste?")
        #expect(c.rail == .draining(now...now.addingTimeInterval(8)), "Al girar la corona la cuenta vuelve a empezar")
    }

    @Test("ALINEA-A: el cambio de ejercicio va como el descanso entre series; el que sigue en el título y toda su tarea abajo")
    func descanso() {
        var workout = working()
        workout.complete(source: .manual, at: now.addingTimeInterval(-72))
        let c = WatchScreens.resting(workout.display, now: now, heartRate: 118)
        #expect(c.focus == .rest && !c.lineIsTitle && c.titleDetail == nil)
        #expect(c.line == "Elevaciones laterales")
        #expect(c.nextValue?.contains("kg ×") == true && c.nextValue?.contains("series") == true)
        #expect(WatchScreens.resting(workout.display, now: now, heartRate: nil, editingWeight: 12).crownActive)
        // Al acabar, como entre series: lo que toca levantar, no «0:00».
        let over = WatchScreens.resting(workout.display, now: now.addingTimeInterval(600), heartRate: nil)
        #expect(over.focus == .set && over.secondary == nil && over.countdown == nil)
        #expect(c.big == "1:48")
        #expect(c.unit == "1:12 / 3:00")
        #expect(WatchScreens.resting(workout.display, now: now, heartRate: 118, reduced: true).unit == "de 3:00")
        #expect(c.primary == "Seguir" && c.secondary == "−30" && c.tertiary == "+30" && !c.quietButtons)
        #expect(c.bigAccessibility == "Quedan 1:48 de descanso, de 3:00")
        #expect(c.countdown != nil, "Con la muñeca abajo la cuenta la lleva el sistema")
        // El riel no se vuelve una barra; el tramo de la serie que sigue se carga de abajo arriba con el tiempo.
        guard case .sets(let steps) = c.rail, case .filling(let loaded)? = steps.first, case .heartRate(let bpm) = c.corner
        else { Issue.record("Sin riel"); return }
        #expect(abs(loaded - 0.4) < 0.001)
        #expect(steps.dropFirst().allSatisfy { $0 == .pending })
        #expect(bpm == 118)
    }

    @Test("Descanso entre series (CO1): «Sigue · serie 2 de 3» con su carga; la corona la cambia")
    func descansoEntreSeries() {
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        workout.complete(source: .manual, at: now.addingTimeInterval(-30))
        var c = WatchScreens.resting(workout.display, now: now, heartRate: nil)
        #expect(c.top == "Descanso")
        // Las hechas se quedan en el riel (abajo la primera) y la que sigue se carga.
        guard case .sets(let steps) = c.rail, steps.count == workout.display.setCount, steps.first == .done,
              case .filling = steps[1] else { Issue.record("El riel del descanso no tiene las hechas y la que sigue"); return }
        #expect(c.glow == .none, "Sin brillo fuera del récord y el final (BR-B)")
        #expect(c.nextLabel == "Sigue\u{00A0}· serie 2 de \(workout.display.setCount)")
        #expect(c.nextValue?.hasSuffix("kg × \(workout.display.load.reps)") == true)
        #expect(!c.crownActive)
        c = WatchScreens.resting(workout.display, now: now, heartRate: nil, editingWeight: 100)
        #expect(c.nextValue?.hasPrefix("100 kg") == true)
        #expect(c.crownActive)
    }

    @Test("13 dic 2026: acabado el descanso, lo grande es lo que toca levantar, no un «0» con «Empezar»")
    func descansoAcabadoDiceLaCarga() {
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        workout.complete(source: .manual, at: now.addingTimeInterval(-30))
        let d = workout.display
        let after = now.addingTimeInterval(3600)
        let c = WatchScreens.resting(d, now: after, heartRate: nil)
        #expect(c.focus == .set, "La pantalla de la serie que sigue")
        #expect(c.line == d.exercise, "Con el nombre del ejercicio")
        #expect(c.big == WatchScreens.weight(d.load.weight, d.unit) && c.shoulder == "kg" && c.reps == "\(d.load.reps)")
        #expect(!c.big.contains(":") && c.big != "0", "Nunca un tiempo en cero")
        #expect(c.primary == "Seguir" && c.secondary == nil && c.tertiary == nil, "Sin «−30» ni «+30»")
        #expect(c.countdown == nil, "Con la muñeca abajo tampoco queda «0:00»")
        // Mientras corre, sigue la cuenta.
        #expect(WatchScreens.resting(d, now: now, heartRate: nil).big.contains(":"))
        // Por tiempo: sus segundos.
        var timed = d
        timed.seconds = 45
        let t = WatchScreens.resting(timed, now: after, heartRate: nil)
        #expect(t.big == "45" && t.unit == WatchText.seconds && t.reps == nil)
    }

    @Test("Descanso por pulso (CO-B): el número en blanco, el corazón indica la zona y el riel la serie; tras un récord, su tramo en oro")
    func descansoPorPulsoYRecord() {
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        workout.complete(source: .manual, at: now.addingTimeInterval(-30))
        var display = workout.display
        display.pulseRest = .init(target: 110, minimumSeconds: 120, maximumSeconds: 240, peak: 152)
        display.zones = HeartRateZones(upperBounds: [104, 123, 141, 160, 190])
        let pulse = WatchScreens.resting(display, now: now, heartRate: 128)
        let zone = display.zone(of: 128)
        #expect(pulse.top == WatchText.minimumTitle && pulse.showsPulseMinimumClock)
        #expect(pulse.tone == .label && zone != nil && pulse.heartZone == zone && pulse.glow == .none)
        guard case .sets(let steps) = pulse.rail, case .filling = steps[1] else { Issue.record("Sin tramo que se carga"); return }
        #expect(pulse.railTone == .accent)
        // El tramo y «Récord · 36 kg × 8».
        let record = SetRef(slot: display.ref?.slot ?? "", index: 0)
        display.recordSet = record
        display.exercises = [.init(slot: record.slot, name: "Press inclinado", done: 1, total: 3, isCurrent: true)]
        // El récord se celebra los primeros segundos del descanso (empezó hace 30 s).
        let justRested = now.addingTimeInterval(-30 + WatchMetrics.recordSeconds / 2)
        let rested = WatchScreens.resting(display, now: justRested, heartRate: nil, records: [record], recordLoad: "36 kg × 8")
        #expect(rested.top == "Récord nuevo" && rested.topTone == .record && rested.glow == .record)
        #expect(rested.isRecordNotice && rested.line == "Press inclinado" && rested.recordLoad == "36 kg × 8")
        guard case .sets(let gold) = rested.rail else { Issue.record("Sin riel"); return }
        #expect(gold.first == .record)
    }

    @Test("Lote 1 (26 nov 2026): «· 3 de 3» junto al título (SER-A), el tipo de serie en el título (P2), el drop por tramos (P9), «A1 · Press inclinado» y tiempo transcurrido sobre mínimo en el descanso por pulso")
    func loteUnoTitulos() {
        let plain = WatchScreens.working(working().display, now: now)
        #expect(plain.titleDetail == "3 de 3" && plain.notice == nil)
        var warm = working().display
        warm.setKind = SetKind.warmup.rawValue
        let warmup = WatchScreens.working(warm, now: now)
        #expect(warmup.notice?.hasPrefix("Calentamiento\u{00A0}· ") == true && warmup.titleDetail == nil, "U14: el «·» va pegado con un espacio duro")
        var failure = working().display
        failure.setKind = SetKind.failure.rawValue
        #expect(WatchScreens.working(failure, now: now).notice == "Al fallo")
        var drop = working().display
        drop.setKind = SetKind.drop.rawValue
        drop.dropWeights = [34, 26, 18]
        drop.dropStep = 1
        let dropped = WatchScreens.working(drop, now: now)
        #expect(dropped.notice == "34 → 26 → 18" && dropped.noticeParts == ["34", "26", "18"] && dropped.noticeCurrent == 1)
        var superset = working().display
        superset.superset = .init(label: "A1", next: "A2", nextName: "Fondos")
        #expect(WatchScreens.working(superset, now: now).line == "A1\u{00A0}· Press inclinado")
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        workout.complete(source: .manual, at: now.addingTimeInterval(-100))
        var display = workout.display
        #expect(WatchScreens.resting(display, now: now, heartRate: nil).titleDetail == "2 de 3")
        display.pulseRest = .init(target: 110, minimumSeconds: 120, maximumSeconds: 240, peak: 152)
        display.zones = HeartRateZones(upperBounds: [104, 123, 141, 160, 190])
        let pulse = WatchScreens.resting(display, now: now, heartRate: 128)
        #expect(pulse.showsPulseMinimumClock && pulse.big == "0:20")
        // PULSO-A: «Mínimo», lo que falta, el pulso y su meta, y lo que sigue. Sin «Van» ni «Máx.».
        #expect(pulse.top == WatchText.minimumTitle && pulse.caption == nil)
        #expect(pulse.detail == "128 → 110")
        #expect(pulse.detailAccessibility == WatchText.glued("\(WatchText.heartRate(128)), \(WatchText.pulseGoal(110))"))
        #expect(pulse.nextValue?.hasSuffix("kg × \(display.load.reps)") == true, "Dice qué sigue")
        #expect(WatchScreens.resting(display, now: now, heartRate: 128, editingWeight: 100).nextValue?.hasPrefix("100 kg") == true)
        let afterMinimum = WatchScreens.resting(display, now: now.addingTimeInterval(35), heartRate: 128)
        #expect(!afterMinimum.showsPulseMinimumClock && afterMinimum.big == "128" && afterMinimum.top == WatchText.rest)
        #expect(afterMinimum.detail == WatchText.pulseGoal(110) && afterMinimum.nextValue != nil)
        let withoutSignal = WatchScreens.resting(display, now: now.addingTimeInterval(35), heartRate: nil)
        #expect(withoutSignal.detail == WatchText.noPulse)
        #expect(!WatchScreens.resting(display, now: now, heartRate: 128, reduced: true).showsPulseMinimumClock)
    }

    @Test("CORREGIR-A: la última serie se corrige con su peso y sus reps; por tiempo o sin series, no")
    @MainActor func corregirLaUltima() throws {
        let manager = WorkoutManager.shared
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil, replica: workout)
        #expect(manager.lastSet == nil, "Sin series no hay qué corregir")
        let done = workout.complete(reps: 8, source: .manual, at: now.addingTimeInterval(-60))
        let log = try #require(done)
        manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil, replica: workout)
        let last = try #require(manager.lastSet)
        #expect(last.ref == log.ref && last.logged == 8 && last.weight == log.performance.weight && last.setNumber == 1)
        #expect(last.review(weight: last.weight + 2, reps: 9) == .correctedLoad(weight: last.weight + 2, reps: 9))
        #expect(last.review(weight: last.weight, reps: 8) == .confirmed, "Sin cambios no se manda nada")
        // Sin iPhone, la corrección queda en la serie.
        workout.review(log.ref, .correctedLoad(weight: 40, reps: 9))
        #expect(workout.item(for: log.ref)?.setLog?.performance == SetPerformance(weight: 40, reps: 9))
    }

    @Test("La cuenta de preparación se cancela. El tiempo transcurrido se registra.")
    func timerActionMatchesState() {
        var display = working().display
        display.seconds = 45
        let c = WatchScreens.working(display, now: now, timedStart: now.addingTimeInterval(-10))
        #expect(c.primary == WatchText.logTimer)
        #expect(c.unit == "0:07 / 0:45")
        #expect(WatchScreens.working(display, now: now, timedStart: now).primary == WatchText.cancelTimer)
        #expect(WorkoutManager.timedDuration(start: now, now: now.addingTimeInterval(2), planned: 45) == nil)
        #expect(WorkoutManager.timedDuration(start: now, now: now.addingTimeInterval(3.2), planned: 45) == 1)
        #expect(WorkoutManager.timedDuration(start: now, now: now.addingTimeInterval(33), planned: 45) == 30)
        #expect(WorkoutManager.timedDuration(start: now, now: now.addingTimeInterval(60), planned: 45) == 45)
        #expect(WatchIdleScreen.previewLoad(.timed(seconds: 45, weight: 0), count: 3, unit: .kilograms).contains("45"))
    }

    @Test("Un plan sin catálogo no rescata rutinas antiguas al reiniciar ni al recibir un reenvío")
    func staleCatalog() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        func open() -> WatchConnector {
            WatchConnector(planURL: directory.appendingPathComponent("plan"), queueURL: directory.appendingPathComponent("queue"),
                           catalogURL: directory.appendingPathComponent("catalog"))
        }
        let connector = open()
        let old = try WatchRoutineCatalog(createdAt: now.addingTimeInterval(-60), routines: [WatchDemo.push(day: now)]).compressed()
        connector.receive(catalogData: old)
        #expect(connector.catalog != nil)
        connector.receive(planData: try WatchPlan(createdAt: now, unit: .kilograms, today: nil, next: nil).encoded())
        #expect(connector.catalog == nil)
        let reopened = open()
        #expect(reopened.catalog == nil)
        reopened.receive(catalogData: old)
        #expect(reopened.catalog == nil)
        reopened.receive(catalogData: try WatchRoutineCatalog(createdAt: now, routines: [WatchDemo.push(day: now)]).compressed())
        #expect(reopened.catalog != nil)
    }

    @Test func onlyStorageReceiptConfirmsTheLatestFinish() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let connector = WatchConnector(planURL: directory.appendingPathComponent("plan"), queueURL: directory.appendingPathComponent("queue"),
                                       catalogURL: directory.appendingPathComponent("catalog"))
        var workout = working()
        let transport = workout.finish(at: now)
        let receipt = workout.finish(at: now)
        connector.enqueue(transport)
        connector.delivered(transport.id)
        #expect(!connector.confirmedFinish(transport.id))
        connector.enqueue(receipt)
        connector.delivered(UUID(), savedByPhone: true)
        #expect(!connector.confirmedFinish(receipt.id))
        connector.delivered(receipt.id, savedByPhone: true)
        #expect(connector.confirmedFinish(receipt.id))
        #expect(!connector.confirmedFinish(nil))
    }

    @Test("DU1: con duda, las dos opciones como dos teclas; la probable primero")
    func duda() {
        let prompt = RepsPrompt(setID: UUID(), ref: nil, logged: 10, weight: 34, setEnd: now.addingTimeInterval(-4), setNumber: 3,
                                shownAt: now.addingTimeInterval(-2), quality: .unsure, alternative: 9)
        let c = WatchScreens.counted(prompt, now: now)
        #expect(c.top == "Con duda" && c.topTone == .accent, "La duda va en el color del tipo: el oro es solo de récords")
        #expect(c.line == "¿Cuántas hiciste?")
        #expect(c.choices == ["10", "9"])
        #expect(c.choiceHint == "probable")
    }

    @Test("El tiempo: minutos y segundos, y horas si pasa de una")
    func clock() {
        #expect(WatchScreens.clock(48) == "0:48")
        #expect(WatchScreens.clock(31 * 60 + 5) == "31:05")
        #expect(WatchScreens.clock(3725) == "1:02:05")
    }
}

/// Los flujos del reloj: confirmar con "Sí", con la corona o con los 8 s; corregir; "Hecha"; y la cola sin iPhone.
@MainActor
@Suite("Reloj v1: confirmar, corregir y la cola", .serialized)
struct WatchFlowTests {
    let manager = WorkoutManager.shared
    let queue = WatchConnector.shared.queue

    @Test("El reloj no termina una serie nueva con el temporizador del ejercicio anterior")
    func timerStaysWithItsSet() {
        let now = Date.now
        let workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now)
        var state = WorkoutManager.state(of: workout)
        state.display?.seconds = 45
        manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(timedStart: now.addingTimeInterval(-20))
        #expect(manager.timedStart != nil)
        state.display?.ref = SetRef(slot: "next", index: 0)
        state.display?.seconds = 15
        manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: nil)
        manager.tick(at: now)
        #expect(manager.timedStart == nil)
        #expect(manager.currentState?.display?.ref == state.display?.ref)
        manager.startTimed()
        #expect(manager.timedStart != nil)
        state.display?.clockPausedAt = now
        manager.loadDemo(phone: state, offline: nil, prompt: nil, heartRate: nil)
        manager.tick(at: now.addingTimeInterval(30))
        #expect(manager.timedStart == nil)
        #expect(manager.currentState?.display?.ref == state.display?.ref)
    }

    @Test("Libre sin teléfono: saltar no transfiere los segundos ni añade una serie a la cola")
    func offlineTimerCannotJump() throws {
        emptyQueue()
        defer { emptyQueue() }
        let now = Date.now
        var routine = WatchDemo.push(day: now)
        let exercises = [45, 15].map { seconds in
            SessionExercise(exerciseID: "plank-\(seconds)", name: "Plancha",
                            sets: [SetSpec(kind: .timed, weight: 0, reps: nil, seconds: seconds)])
        }
        routine.session = WorkoutSession(routineID: routine.key, routineName: routine.name, exercises: exercises,
                                         restPreferences: RestPreferences(always: .automatic), startedAt: now)
        let first = OfflineWorkout(routine: routine, unit: .kilograms, startedAt: now)
        var second = first
        second.skipExercise(try #require(first.display.ref?.slot))
        #expect(second.display.seconds == 15)
        manager.loadDemo(phone: nil, offline: first, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(timedStart: now.addingTimeInterval(-20))
        #expect(manager.timedStart != nil)
        manager.loadDemo(phone: nil, offline: second, prompt: nil, heartRate: nil)
        manager.loadDemo(phone: nil, offline: first, prompt: nil, heartRate: nil)
        #expect(manager.timedStart == nil)
        manager.loadDemo(phone: nil, offline: second, prompt: nil, heartRate: nil)
        manager.tick(at: now)
        #expect(manager.offline?.session.logs.isEmpty == true)
        #expect(queue.items.isEmpty)
        manager.loadDemoExtras(timedStart: now.addingTimeInterval(-20))
        manager.tick(at: now)
        #expect(manager.offline?.session.logs.count == 1)
        #expect(queuedSet()?.ref == second.display.ref)
    }

    func emptyQueue() {
        for item in queue.items { queue.acknowledge(item.id) }
    }

    /// Sin iPhone, en la serie 1 de press inclinado.
    func startOffline() -> Date {
        emptyQueue()
        let now = Date.now
        let workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-60))
        manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil)
        return now
    }

    func report(_ now: Date, reps: Int = 10) -> WatchSetReport {
        WatchSetReport(ref: manager.currentState?.current, start: now.addingTimeInterval(-34), end: now.addingTimeInterval(-4),
                       estimatedReps: reps, confidence: 0.8, repConfidence: 0.9, mobility: .moving)
    }

    func queuedSet() -> SetLog? { queue.items.last?.setLog }

    @Test("Sin iPhone, \"Sí\": la serie queda confirmada y va a la cola")
    func yes() throws {
        let now = startOffline()
        manager.detectedSet(report(now), state: manager.currentState)
        let prompt = try #require(manager.prompt)
        #expect(prompt.logged == 10)
        #expect(manager.currentState?.display?.phase == .resting, "El descanso empieza al soltar la pesa")
        manager.resolve(prompt.review)
        #expect(manager.prompt == nil)
        #expect(queuedSet()?.source == .watchConfirmed)
        #expect(queuedSet()?.performance.reps == 10)
        #expect(WatchConnector.shared.pendingSets == 1)
    }

    @Test("La corona corrige: queda corregida con el número nuevo")
    func crown() throws {
        let now = startOffline()
        manager.detectedSet(report(now), state: manager.currentState)
        manager.turnCrown(to: 8)
        manager.resolve(try #require(manager.prompt).review)
        #expect(queuedSet()?.source == .watchCorrected)
        #expect(queuedSet()?.performance.reps == 8)
    }

    /// Un conteo que llega cuando la prueba quiere.
    @MainActor
    final class HeldCounts {
        private var open: [UUID: CheckedContinuation<(set: DetectedSet, milliseconds: Double), Never>] = [:]

        func run(_ count: SetCount) async -> (set: DetectedSet, milliseconds: Double) {
            await withCheckedContinuation { open[count.set.id] = $0 }
        }

        func arrive(_ set: DetectedSet, reps: Int?, in manager: WorkoutManager) async throws {
            for _ in 0..<200 where open[set.id] == nil { try await Task.sleep(for: .milliseconds(5)) }
            var done = set
            done.estimatedReps = reps
            done.repConfidence = reps == nil ? nil : 0.9
            let held = open.removeValue(forKey: set.id)
            try #require(held).resume(returning: (done, 640))
            for _ in 0..<200 where manager.counting.contains(set.id) { try await Task.sleep(for: .milliseconds(5)) }
            #expect(!manager.counting.contains(set.id))
        }
    }

    /// El detector cerró una serie en el ejercicio de ahora; su conteo queda detenido en `counts`.
    private func sawSet(_ counts: HeldCounts, at now: Date) -> DetectedSet {
        manager.runCount = { await counts.run($0) }
        let end = now.timeIntervalSinceReferenceDate - 1
        let set = DetectedSet(start: end - 30, end: end, estimatedReps: nil, confidence: 0.8, repConfidence: nil, mobility: .moving)
        manager.handle(.setEnded(set), clockOffset: 0, count: SetCount(set, samples: []))
        return set
    }

    /// Sin iPhone, en un curl de 10 reps donde el reloj ya se ganó decir su número.
    private func startTrusted() throws -> (now: Date, key: String) {
        emptyQueue()
        let now = Date.now
        let exercises = [SessionExercise(exerciseID: "db-curl", name: "Curl", sets: Array(repeating: SetSpec(weight: 12, reps: 10), count: 3))]
        var routine = WatchDemo.push(day: now)
        routine.session = WorkoutSession(routineID: routine.key, routineName: routine.name, exercises: exercises,
                                         restPreferences: RestPreferences(always: .automatic), startedAt: now)
        manager.loadDemo(phone: nil, offline: OfflineWorkout(routine: routine, unit: .kilograms, startedAt: now.addingTimeInterval(-60)),
                         prompt: nil, heartRate: nil)
        let key = try #require(manager.currentState?.exerciseKey)
        var trust = RepTrust()
        for _ in 0..<5 { trust.record(exerciseKey: key, corrected: false) }
        manager.loadDemoExtras(trust: trust)
        #expect(manager.trust.proposes(for: key))
        return (now, key)
    }

    private func cleanUp() {
        manager.runCount = WorkoutManager.countAside
        manager.loadDemoExtras()
        emptyQueue()
    }

    @Test("«Hecha» guarda la serie y pregunta sin esperar el conteo; al llegar, lo propone")
    func countArrivesLater() async throws {
        defer { cleanUp() }
        let (now, _) = try startTrusted(), counts = HeldCounts()
        let set = sawSet(counts, at: now)
        manager.completeManually()
        let asked = try #require(manager.prompt)
        #expect(asked.setID == set.id && asked.counted == nil && asked.confirmsAlone)
        #expect(manager.offline?.session.logs.count == 1)
        manager.primaryChanged(at: .distantPast)
        try await counts.arrive(set, reps: 8, in: manager)
        let shown = try #require(manager.prompt)
        #expect(shown.alternative == 8 && shown.logged == 10 && shown.quality == .unsure && shown.showsCount)
        #expect(!manager.acceptsPrimary(), "Cambiaron los botones: un toque en camino no elige")
    }

    @Test("25 dic 2026: la sentadilla empieza callada: pregunta con las reps del plan, compara con lo que dejas y no dice su número")
    func squatComparesQuietly() async throws {
        defer { cleanUp() }
        emptyQueue()
        let now = Date.now, counts = HeldCounts()
        let exercises = [SessionExercise(exerciseID: "squat", name: "Sentadilla", sets: Array(repeating: SetSpec(weight: 100, reps: 8), count: 3))]
        var routine = WatchDemo.legs(day: now)
        routine.session = WorkoutSession(routineID: routine.key, routineName: routine.name, exercises: exercises,
                                         restPreferences: RestPreferences(always: .automatic), startedAt: now)
        manager.loadDemo(phone: nil, offline: OfflineWorkout(routine: routine, unit: .kilograms, startedAt: now.addingTimeInterval(-60)),
                         prompt: nil, heartRate: nil)
        manager.loadDemoExtras()
        let key = try #require(manager.currentState?.exerciseKey)
        #expect(key == "squat" && RepCountability.counts(key))

        let set = sawSet(counts, at: now)
        manager.completeManually()
        #expect(manager.prompt?.setID == set.id && manager.prompt?.logged == 8)
        try await counts.arrive(set, reps: 7, in: manager)
        let open = try #require(manager.prompt)
        #expect(open.counted == 7, "Contó por dentro")
        #expect(open.logged == 8 && open.alternative == nil && !open.showsCount && open.confirmsAlone, "Y no lo dice")
        manager.turnCrown(to: 7)
        manager.resolve(try #require(manager.prompt).review, byTouch: true)
        #expect(queuedSet()?.performance.reps == 7)
        #expect(manager.trust.history[key] == [false], "Coincidió con lo que dejó la persona")
        #expect(!manager.trust.proposes(for: key), "Con una sola serie sigue callado")
    }

    @Test("Dos toques seguidos en «Hecha»: una sola serie, y el conteo sigue siendo de ella")
    func doubleTap() async throws {
        defer { cleanUp() }
        let (now, _) = try startTrusted(), counts = HeldCounts()
        let set = sawSet(counts, at: now)
        manager.primaryChanged(at: .distantPast)
        manager.primaryAction()
        manager.primaryChanged()
        manager.primaryAction()
        #expect(manager.offline?.session.logs.count == 1 && manager.prompt?.setID == set.id)
        try await counts.arrive(set, reps: 10, in: manager)
        #expect(manager.prompt?.counted == 10 && manager.offline?.session.logs.count == 1)
    }

    @Test("El conteo tardío no pisa el número que ya se movió con la corona")
    func lateCountKeepsTheCorrection() async throws {
        defer { cleanUp() }
        let (now, key) = try startTrusted(), counts = HeldCounts()
        let set = sawSet(counts, at: now)
        manager.completeManually()
        manager.turnCrown(to: 7)
        try await counts.arrive(set, reps: 9, in: manager)
        let open = try #require(manager.prompt)
        #expect(open.reps == 7 && open.alternative == nil && !open.showsCount && open.confirmsAlone)
        manager.resolve(open.review, byTouch: true)
        #expect(queuedSet()?.performance.reps == 7)
        #expect(manager.trust.history[key]?.count == 6, "Se compara contra lo que dejó")
    }

    @Test("Con la serie siguiente ya hecha, cada conteo cae en la suya; el de una ya contestada solo se compara")
    func countsNeverCross() async throws {
        defer { cleanUp() }
        let (now, key) = try startTrusted(), counts = HeldCounts()
        let first = sawSet(counts, at: now)
        manager.completeManually()
        manager.turnCrown(to: 9)
        manager.resolve(try #require(manager.prompt).review, byTouch: true)
        #expect(manager.trust.history[key]?.count == 5, "Todavía no hay con qué comparar")
        manager.primaryChanged(at: .distantPast)
        manager.primaryAction()
        #expect(manager.currentState?.display?.phase == .working)
        let second = sawSet(counts, at: .now)
        manager.completeManually()
        #expect(manager.prompt?.setID == second.id)
        // Llegan al revés, y el de la primera no toca la pregunta de la segunda.
        try await counts.arrive(first, reps: 9, in: manager)
        #expect(manager.prompt?.setID == second.id && manager.prompt?.counted == nil)
        #expect(manager.trust.history[key]?.count == 6)
        try await counts.arrive(second, reps: 8, in: manager)
        #expect(manager.prompt?.counted == 8)
        #expect(manager.offline?.session.logs.map(\.performance.reps) == [9, 10])
    }

    @Test("Una serie quitada con «Deshacer» antes de su conteo no enseña ni marca nada")
    func undoneBeforeItsCount() async throws {
        defer { cleanUp() }
        let (now, key) = try startTrusted(), counts = HeldCounts()
        let set = sawSet(counts, at: now)
        manager.completeManually()
        manager.resolve(try #require(manager.prompt).notASet, byTouch: true)
        try await counts.arrive(set, reps: 9, in: manager)
        #expect(manager.prompt == nil && manager.offline?.session.logs.isEmpty == true)
        #expect(manager.trust.history[key]?.count == 5)
    }

    @Test("Terminar antes del conteo: el resultado no revive nada ni toca el entrenamiento siguiente")
    func endedBeforeItsCount() async throws {
        defer { cleanUp() }
        let (now, _) = try startTrusted(), counts = HeldCounts()
        let set = sawSet(counts, at: now)
        manager.completeManually()
        _ = try startTrusted()
        try await counts.arrive(set, reps: 8, in: manager)
        #expect(manager.prompt == nil && manager.offline?.session.logs.isEmpty == true)
    }

    @Test("«Marcar solo»: marca al llegar el conteo; si antes se toca «Hecha», no la marca dos veces")
    func marksWhenTheCountArrives() async throws {
        let before = UserDefaults.standard.object(forKey: WorkoutManager.autoDetectKey)
        WorkoutManager.autoDetect = true
        defer {
            UserDefaults.standard.set(before, forKey: WorkoutManager.autoDetectKey)
            cleanUp()
        }
        let counts = HeldCounts()
        var set = sawSet(counts, at: try startTrusted().now)
        #expect(manager.prompt == nil)
        try await counts.arrive(set, reps: 9, in: manager)
        #expect(manager.prompt?.logged == 9 && manager.prompt?.isManual == false)
        #expect(manager.offline?.session.logs.map(\.performance.reps) == [9])

        set = sawSet(counts, at: try startTrusted().now)
        manager.completeManually()
        #expect(manager.prompt?.isManual == true)
        try await counts.arrive(set, reps: 9, in: manager)
        #expect(manager.offline?.session.logs.count == 1 && manager.prompt?.counted == 9)

        // Otro botón antes del conteo: la serie no se pierde, queda con las reps del plan.
        set = sawSet(counts, at: try startTrusted().now)
        #expect(manager.canAct())
        #expect(manager.offline?.session.logs.map(\.performance.reps) == [10] && manager.prompt == nil)
        try await counts.arrive(set, reps: 9, in: manager)
        #expect(manager.offline?.session.logs.map(\.performance.reps) == [10] && manager.prompt == nil)
    }

    @Test("«Marcar solo»: donde se apagó, el reloj se calla pero sigue comparando, y puede volver")
    func quietButComparing() throws {
        _ = startOffline()
        manager.loadDemoExtras()
        let key = try #require(manager.currentState?.exerciseKey)
        /// El reloj contó 8; la persona deja el número que se le pide con un toque.
        func set(leaving reps: Int, touch: Bool = true) throws {
            let now = startOffline()
            manager.detectedSet(report(now, reps: 8), state: manager.currentState)
            manager.turnCrown(to: reps)
            manager.resolve(try #require(manager.prompt).review, byTouch: touch)
        }
        for _ in 0..<5 { try set(leaving: 9) }
        #expect(manager.countsOff(key))
        let now = startOffline()
        manager.detectedSet(report(now, reps: 8), state: manager.currentState)
        let prompt = try #require(manager.prompt)
        #expect(prompt.quality == .notCounted && prompt.logged == 10 && !prompt.showsCount, "Callado: enseña lo planeado")
        manager.resolve(prompt.review)
        #expect(manager.trust.history[key]?.count == 5, "Si se cierra sola, no se compara")
        for _ in 0..<9 { try set(leaving: 8) }
        #expect(!manager.countsOff(key) && manager.trust.proposes(for: key))
        manager.loadDemoExtras()
    }

    @Test("A los 8 s sin tocar se confirma sola; tocar la corona vuelve a contar")
    func eightSeconds() throws {
        let now = startOffline()
        manager.detectedSet(report(now), state: manager.currentState)
        let shown = try #require(manager.prompt).lastTouch
        manager.tick(at: shown.addingTimeInterval(7))
        #expect(manager.prompt != nil)
        manager.tick(at: shown.addingTimeInterval(8))
        #expect(manager.prompt == nil)
        #expect(queuedSet()?.source == .watchConfirmed)
    }

    @Test("\"Cambiar\" corrige el peso y las reps")
    func change() throws {
        let now = startOffline()
        manager.detectedSet(report(now), state: manager.currentState)
        let prompt = try #require(manager.prompt)
        manager.resolve(prompt.review(weight: 32, reps: 9))
        #expect(queuedSet()?.source == .watchCorrected)
        #expect(queuedSet()?.performance == SetPerformance(weight: 32, reps: 9))
    }

    @Test("\"Hecha\": a mano, con lo planeado; a la cola al decir «Listo» (HS1)")
    func done() throws {
        _ = startOffline()
        manager.completeManually()
        let prompt = try #require(manager.prompt)
        #expect(prompt.isManual && prompt.reps == 10)
        #expect(queue.pendingSetCount == 0, "Todavía se puede ajustar o deshacer")
        manager.resolve(prompt.review)
        #expect(queuedSet()?.source == .manual)
        #expect(queuedSet()?.performance == SetPerformance(weight: 34, reps: 10))
        manager.skipRest()
        #expect(manager.currentState?.display?.phase == .working)
        #expect(queue.pendingSetCount == 1)
    }

    @Test("HS1: la corona corrige las reps de «Hecha»; «Deshacer» la quita sin mandarla")
    func adjustOrUndo() throws {
        _ = startOffline()
        manager.completeManually()
        manager.turnCrown(to: 8)
        manager.resolve(try #require(manager.prompt).review)
        #expect(queuedSet()?.performance.reps == 8)
        #expect(queuedSet()?.source == .manual)
        manager.skipRest()
        manager.completeManually()
        manager.undoLast()
        #expect(manager.prompt == nil)
        #expect(queue.pendingSetCount == 1, "La deshecha no sale")
        #expect(manager.currentState?.display?.setNumber == 2)
    }

    @Test("Con el iPhone: la revisión se anota en la serie del reloj (y se manda por la sesión reflejada)")
    func online() throws {
        emptyQueue()
        let now = Date.now
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-60))
        workout.endRest()
        manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil)
        let r = report(now, reps: 11)
        manager.detectedSet(r, state: manager.currentState)
        #expect(manager.prompt?.ref == workout.display.ref)
        manager.turnCrown(to: 10)
        manager.resolve(try #require(manager.prompt).review)
        #expect(queue.isEmpty, "Con iPhone no hay cola")
    }

    @Test("«Terminar» con el iPhone nunca se queda esperando en silencio: sale a «Terminando…» y tiene salida")
    func finishNeverHangs() async throws {
        emptyQueue()
        let now = Date.now
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        // Con al menos una serie (sin ninguna no hay final que mostrar).
        workout.complete(source: .manual, at: now.addingTimeInterval(-60))
        manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil)
        await manager.finishWorkout()
        #expect(manager.isFinishing, "Confirmar «Terminar» sale de la sesión aunque el iPhone no conteste")
        await manager.finishOnWatch()
        #expect(manager.phase != .running, "«Terminar en el reloj» siempre termina")
        #expect(!manager.isFinishing)
        // Por el final (lo hecho y el esfuerzo), no directo a guardar; dice que se guardó en el reloj.
        #expect(manager.finishedSummary != nil && manager.finishedOffline)
        manager.saveFinished(effort: .good)
        #expect(manager.outcome == .savedOnWatch || manager.outcome == .healthFailed || manager.outcome == .healthDenied)
        manager.dismissOutcome()
    }
}

/// Lote 1, parte B: cómo terminó, sin conexión al empezar, el pulso, el drop sin iPhone y los básicos de Libre.
extension WatchFlowTests {
    /// El final con iPhone en pantalla (el iPhone ya abrió su Fin).
    func phoneFinal() -> OfflineWorkout {
        emptyQueue()
        let now = Date.now
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        workout.complete(source: .manual, at: now.addingTimeInterval(-60))
        manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: 120)
        manager.loadDemoFinished(.init(routineName: "Empuje B", minutes: 10, summary: WatchSetDisplay.Summary(workout.session),
                                       seconds: 600))
        return workout
    }

    @Test("H2: si guardas en el iPhone con el final en el reloj, el reloj dice «Se guardó en Salud»; si descartas, «Descartado»")
    func phoneSavesOrDiscards() async throws {
        let saved = phoneFinal()
        try await #require(manager.sessionEnded(saved: true, workout: saved.workoutID, endedAt: nil)).value
        #expect(manager.finishedSummary == nil, "Ya no pide «Guardar en Salud»")
        #expect([WatchOutcome.savedToHealth, .healthFailed, .healthDenied].contains(manager.outcome))
        #expect(manager.outcomeSummary?.minutes == 10)
        manager.dismissOutcome()
        let discarded = phoneFinal()
        try await #require(manager.sessionEnded(saved: false, workout: discarded.workoutID, endedAt: nil)).value
        #expect(manager.outcome == .discarded)
        manager.dismissOutcome()
        #expect(manager.outcome == nil)
    }

    @Test("H2: «Guardar en Salud» en el reloj con iPhone dice que se guardó")
    func saveShowsConfirmation() {
        _ = phoneFinal()
        manager.saveFinished(effort: .hard)
        #expect(manager.finishedSummary == nil)
        #expect([WatchOutcome.savedToHealth, .healthDenied].contains(manager.outcome))
        manager.dismissOutcome()
    }

    @Test("GA-1: el final se guarda solo, sin tocar nada, con el esfuerzo de la corona")
    func finalSavesWithoutTaps() async throws {
        let previous = WorkoutManager.autoSaveDelay
        WorkoutManager.autoSaveDelay = .milliseconds(10)
        defer { WorkoutManager.autoSaveDelay = previous }
        _ = phoneFinal()
        manager.finishEffort = .hard
        manager.scheduleAutoSave()
        try await Task.sleep(for: .milliseconds(200))
        #expect(manager.finishedSummary == nil, "Se guardó sin ningún toque")
        #expect([WatchOutcome.savedToHealth, .healthDenied].contains(manager.outcome))
        manager.dismissOutcome()
    }

    @Test("GA-1: «No guardar» cancela el guardado solo (y antes pregunta en la pantalla)")
    func discardCancelsAutoSave() async throws {
        let previous = WorkoutManager.autoSaveDelay
        WorkoutManager.autoSaveDelay = .milliseconds(10)
        defer { WorkoutManager.autoSaveDelay = previous }
        _ = phoneFinal()
        manager.scheduleAutoSave()
        manager.discardFinished()
        try await Task.sleep(for: .milliseconds(200))
        #expect(manager.outcome == .discardPending)
        manager.dismissOutcome()
    }

    @Test("DES-A: «No guardar…» en el final con iPhone descarta (y lo dice); sin iPhone no se ofrece")
    func discardFromFinal() {
        _ = phoneFinal()
        manager.discardFinished()
        // Mientras el iPhone no lo confirma, no se da por hecho.
        #expect(manager.outcome == .discardPending && manager.finishedSummary == nil)
        manager.dismissOutcome()
        manager.loadDemoFinished(.init(routineName: "Empuje B", minutes: 10, summary: .init(sets: 1, volume: 0), seconds: 600),
                                 offline: true)
        manager.discardFinished()
        #expect(manager.finishedSummary != nil, "Sin iPhone ya se guardó: no hay «No guardar…»")
        manager.dismissFinished()
    }

    @Test("H8: el iPhone empezó y no contesta: «Seguir en el reloj» sigue solo; «Salir sin guardar» no deja nada")
    func phoneSilentAtStart() async throws {
        emptyQueue()
        try plan(Date.now)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: false)
        manager.loadDemoExtras(phoneSilent: true, workoutStart: .now)
        #expect(manager.canContinueOnWatch)
        manager.continueOnWatch()
        #expect(manager.mode == .offline && manager.currentState?.display?.phase == .working)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: false)
        manager.loadDemoExtras(phoneSilent: true, workoutStart: .now)
        await manager.exitWithoutSaving()
        #expect(manager.phase == .idle && manager.finishedSummary == nil && queue.isEmpty)
        #expect(manager.outcome == .discardPending, "S15: el iPhone se entera por la cola segura; hasta que confirme, «Por descartar»")
    }

    @Test("H10: al terminar, el pulso de antes no se queda")
    func heartRateClears() async {
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: 140)
        await manager.end(save: false)
        #expect(manager.heartRate == nil)
    }

    @Test("H10: descanso por pulso sin lectura: «—», no el último número")
    func pulseRestWithoutReading() {
        let now = Date.now
        var workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
        workout.complete(source: .manual, at: now.addingTimeInterval(-30))
        var display = workout.display
        display.pulseRest = .init(target: 110, minimumSeconds: 120, maximumSeconds: 240, peak: 152)
        let c = WatchScreens.resting(display, now: now, heartRate: nil)
        #expect(c.big == "1:30" && c.unit == WatchText.pulseGoal(110))
        #expect(c.showsPulseMinimumClock && c.detail?.hasPrefix("—") == true)
        #expect(c.detailAccessibility?.contains(WatchText.noPulse) == true)
    }

    @Test("H12: drop sin iPhone: «Bajar a…» marca un tramo por toque; el último cierra la serie")
    func dropOneStepOffline() throws {
        emptyQueue()
        let now = Date.now
        let drop = SetSpec(kind: .drop, weight: 34, reps: 10, dropWeights: [26, 18])
        let exercises = [SessionExercise(exerciseID: "triceps-pushdown", name: "Tríceps en polea", sets: [drop])]
        let session = WorkoutSession(routineID: "d", routineName: "Drop", exercises: exercises,
                                     restPreferences: RestPreferences(always: .automatic), startedAt: now)
        let routine = WatchPlannedRoutine(key: "d", name: "Drop", trainingType: "empuje", day: now, session: session, lastTimes: [:])
        manager.loadDemo(phone: nil, offline: OfflineWorkout(routine: routine, unit: .kilograms, startedAt: now), prompt: nil,
                         heartRate: nil)
        #expect(manager.currentState?.display?.dropStep == 0)
        manager.completeManually()
        #expect(manager.currentState?.display?.dropStep == 1, "Un toque, un tramo")
        #expect(manager.prompt == nil)
        manager.completeManually()
        #expect(manager.currentState?.display?.dropStep == 2)
        manager.completeManually()
        #expect(manager.prompt != nil, "El último tramo cierra la serie y pregunta las reps")
        if let open = manager.prompt { manager.resolve(open.review) }
    }

    @Test("LIB-A: Libre trae primero los tuyos y luego los básicos, sin repetir; sin rutinas, los básicos")
    func freeHasBasics() {
        let mine = [WatchSetDisplay.FreeChoice(key: "squat", name: "Sentadilla", last: WatchLoad(weight: 100, reps: 5))]
        let rows = WatchConnector.withBasics(mine)
        #expect(rows.first == mine.first)
        #expect(rows.filter { $0.key == "squat" }.count == 1)
        #expect(rows.count == WatchText.basicExercises.count)
        #expect(WatchConnector.withBasics([]).map(\.key) == WatchText.basicExercises.map(\.key))
    }
}

/// Companion e independiente (análisis): el reloj nunca se queda colgado, no mezcla sesiones y no pierde ni duplica lo que
/// mide. Van en la misma suite serializada que los flujos (comparten `WorkoutManager.shared`).
extension WatchFlowTests {
    func plan(_ now: Date) throws {
        let plan = WatchPlan(createdAt: now, unit: .kilograms, today: WatchDemo.push(day: now), next: nil)
        WatchConnector.shared.receive(planData: try plan.encoded())
    }

    func workout(_ now: Date) -> OfflineWorkout {
        OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-600))
    }

    @Test("G1, H6: «Terminar» termina aunque el iPhone no haya abierto nada, y pasa por el final (aquí, muy corta)")
    func finishWithoutPhoneSession() async {
        emptyQueue()
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: true)
        await manager.finishWorkout()
        // Sin ninguna serie no se pregunta ni se guarda nada en Salud: sale y lo dice.
        #expect(manager.askShort == nil)
        #expect(manager.phase == .idle && manager.outcome == .noSets)
        manager.dismissOutcome()
    }

    @Test("G1: el iPhone no pudo abrir nada (día de descanso): el reloj sigue solo con la rutina que enseñaba")
    func phoneDeclines() throws {
        emptyQueue()
        let now = Date.now
        try plan(now)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: true)
        manager.receiveFromPhone([try WatchMessage.startDeclined.encoded()])
        #expect(manager.mode == .offline)
        #expect(manager.currentState?.display?.phase == .working, "Hay una serie que marcar")
        #expect(manager.currentState?.routineName == WatchDemo.push(day: now).name)
    }

    @Test("G2, m4: el estado y el fin de otra sesión no tocan la que lleva el reloj")
    func otherSessionDoesNotTouchThisOne() throws {
        emptyQueue()
        let now = Date.now
        var mine = workout(now)
        mine.complete(source: .manual, at: now.addingTimeInterval(-300))
        manager.loadDemo(phone: nil, offline: mine, prompt: nil, heartRate: nil, mirrored: true, tookOver: true)
        let other = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-7200))
        var finished = other
        _ = finished.finish(at: now.addingTimeInterval(-3600))
        manager.receiveFromPhone([try WatchMessage.state(WorkoutManager.state(of: finished)).encoded()])
        #expect(manager.phase == .running, "El Fin de otra sesión no termina esta")
        #expect(manager.offline?.workoutID == mine.workoutID)
        let ended = manager.sessionEnded(saved: false, workout: other.workoutID, endedAt: nil)
        #expect(ended == nil)
        #expect(manager.phase == .running)
    }

    @Test("G5: «Descartar» llega tarde pero el reloj marcó series que el iPhone no vio: no se tiran, se terminan y se mandan")
    func lateDiscardKeepsUnseenSets() async throws {
        emptyQueue()
        let now = Date.now
        var copy = workout(now)
        let completed = copy.complete(source: .manual, at: now.addingTimeInterval(-60))
        let logged = try #require(completed)
        WatchConnector.shared.enqueue(try #require(copy.item(for: logged.ref)))
        manager.loadDemo(phone: nil, offline: copy, prompt: nil, heartRate: nil, mirrored: true, tookOver: true)
        let task = try #require(manager.sessionEnded(saved: false, workout: copy.workoutID, endedAt: now.addingTimeInterval(-30)))
        await task.value
        #expect(manager.phase == .idle)
        guard case .finished(let session)? = queue.items.last?.kind else { Issue.record("No salió el fin"); return }
        #expect(session.logs.count == 1)
    }

    @Test("G5, G6: «Guardar» del iPhone cierra el entrenamiento del reloj; el Fin fija la hora con la que se cierra")
    func finishTimeComesFromThePhone() async throws {
        emptyQueue()
        let now = Date.now
        var live = workout(now)
        live.endRest()
        manager.loadDemo(phone: WorkoutManager.state(of: live), offline: nil, prompt: nil, heartRate: nil)
        var done = live
        done.complete(source: .manual, at: now.addingTimeInterval(-120))
        let fin = now.addingTimeInterval(-90)
        _ = done.finish(at: fin)
        manager.receiveFromPhone([try WatchMessage.state(WorkoutManager.state(of: done)).encoded()])
        #expect(manager.phase == .finished)
        #expect(manager.finishedAt == fin, "Se cierra a la hora del Fin, no a la de «Guardar»")
        let task = try #require(manager.sessionEnded(saved: true, workout: done.workoutID, endedAt: fin))
        await task.value
        #expect(manager.phase == .idle)
    }

    @Test("SG1: «Seguir entrenando» en el iPhone saca al reloj de su Fin: vuelve a la serie, sin guardar solo ni la hora del Fin")
    func keepTrainingReopensTheWatch() async throws {
        emptyQueue()
        let now = Date.now
        var live = workout(now)
        live.endRest()
        manager.loadDemo(phone: WorkoutManager.state(of: live), offline: nil, prompt: nil, heartRate: nil)
        var done = live
        done.complete(source: .manual, at: now.addingTimeInterval(-120))
        var finished = done
        _ = finished.finish(at: now.addingTimeInterval(-90))
        manager.receiveFromPhone([try WatchMessage.state(WorkoutManager.state(of: finished)).encoded()])
        #expect(manager.phase == .finished)
        #expect(manager.savesOnItsOwn)
        // El iPhone deshace la última serie y reabre la misma sesión.
        manager.receiveFromPhone([try WatchMessage.state(WorkoutManager.state(of: live)).encoded()])
        #expect(manager.phase == .running, "Vuelve a la pantalla de la serie")
        #expect(manager.currentState?.display?.phase == .working)
        #expect(!manager.savesOnItsOwn, "Ya no guarda solo a los 10 minutos")
        #expect(manager.finishedAt == nil)
        #expect(manager.finishedSummary == nil)
        #expect(manager.workoutID == live.workoutID, "Es la misma sesión, no otra")
        await manager.end(save: false)
        #expect(manager.phase == .idle)
    }

    @Test("G7: si otra app termina el entrenamiento de Salud, el reloj guarda lo medido y sigue con la copia")
    func healthEndedByAnotherApp() async throws {
        emptyQueue()
        let now = Date.now
        var live = workout(now)
        live.endRest()
        manager.loadDemo(phone: WorkoutManager.state(of: live), offline: nil, prompt: nil, heartRate: nil, replica: live)
        await manager.healthEnded(at: now)
        #expect(manager.phase == .running)
        #expect(manager.mode == .offline, "Sigue con la copia: lo que marque va a la cola")
        manager.completeManually()
        manager.resolve(try #require(manager.prompt).review)
        #expect(queue.pendingSetCount == 1)
    }

    /// Un entrenamiento de Salud puesto a mano, sin permiso ni sensor: basta para que los avisos de HealthKit pasen por el
    /// mismo camino que en el reloj.
    private func measuring() throws -> HKWorkoutSession {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        let session = try HKWorkoutSession(healthStore: HKHealthStore(), configuration: configuration)
        try put("session", session)
        try put("builder", session.associatedWorkoutBuilder())
        return session
    }

    /// Escribe lo que el reloj guarda para sí. La cuenta de dueños se lleva a mano: `object_setIvar` no la lleva en Swift.
    private func put(_ name: String, _ value: AnyObject?) throws {
        let ivar = try #require(class_getInstanceVariable(WorkoutManager.self, "_" + name) ?? class_getInstanceVariable(WorkoutManager.self, name))
        if let value { _ = Unmanaged.passRetained(value) }
        object_setIvar(manager, ivar, value)
    }

    private func stopMeasuring() {
        try? put("session", nil)
        try? put("builder", nil)
    }

    /// Lo que mandó HealthKit ya se atendió; lo medido puede seguirse guardando.
    private func attended() async {
        for _ in 0..<200 where manager.healthStoppedAt == nil { await Task.yield() }
    }

    /// Ojo: también pasó con el código anterior al arreglo; cuida el resultado, no demuestra ese arreglo.
    @Test("G7: Salud avisa dos veces y se cierra una; si ya empezaste otro mientras se guardaba, no lo toca")
    func healthEndsOnce() async throws {
        defer { stopMeasuring(); cleanUp() }
        let now = Date.now
        manager.loadDemo(phone: nil, offline: workout(now), prompt: nil, heartRate: nil)
        manager.loadDemoExtras(workoutStart: now.addingTimeInterval(-600))
        let session = try measuring()
        manager.workoutSession(session, didChangeTo: .ended, from: .running, date: now)
        manager.workoutSession(session, didFailWithError: HKError(.errorAnotherWorkoutSessionStarted))
        await attended()
        #expect(manager.healthStoppedAt != nil, "Se enteró")

        manager.loadDemo(phone: nil, offline: workout(now), prompt: nil, heartRate: nil)
        manager.loadDemoExtras(workoutStart: now)
        try await Task.sleep(for: .seconds(3))
        #expect(manager.healthStoppedAt == nil, "El que sigue no hereda «Salud dejó de medir»")
        #expect(manager.phase == .running && manager.offline != nil)
    }

    @Test("G7: con el puro error de «otra app empezó» el reloj deja de creer que mide")
    func anotherAppIsEnough() async throws {
        defer { stopMeasuring(); cleanUp() }
        manager.loadDemo(phone: nil, offline: workout(.now), prompt: nil, heartRate: nil)
        manager.loadDemoExtras()
        let session = try measuring()
        manager.workoutSession(session, didFailWithError: HKError(.errorAnotherWorkoutSessionStarted))
        await attended()
        #expect(manager.healthStoppedAt != nil)
        #expect(manager.offline != nil, "La sesión sigue en el reloj")
    }

    @Test("G7: si Salud se corta en «Terminaste», no se dice que falta una parte")
    func healthEndsAfterTheFinish() async {
        manager.loadDemo(phone: nil, offline: workout(.now), prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .finished)
        await manager.healthEnded(at: .now)
        #expect(manager.phase == .idle)
        #expect(manager.healthStoppedAt == nil)
    }

    @Test("G7: si Salud se corta mientras empieza, el entrenamiento sigue empezando sin Salud")
    func healthEndsWhileStarting() async {
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .starting)
        await manager.healthEnded(at: .now)
        #expect(manager.phase == .starting)
        #expect(manager.healthStoppedAt == nil)
        manager.loadDemoExtras(phase: .idle)
    }

    @Test("G7: el error de «otra app empezó» basta, aunque el estado llegue después")
    func anotherAppErrorEndsTheSession() {
        #expect(WorkoutManager.endsSession(HKError(.errorAnotherWorkoutSessionStarted), state: .running))
        #expect(!WorkoutManager.endsSession(HKError(.errorHealthDataUnavailable), state: .running))
        #expect(WorkoutManager.endsSession(HKError(.errorHealthDataUnavailable), state: .stopped))
        #expect(!WorkoutManager.isOver(.paused))
    }

    @Test("M1: la corrección que se hace justo cuando se corta la conexión llega (va a la cola)")
    func correctionSurvivesTheCut() throws {
        emptyQueue()
        let now = Date.now
        var before = workout(now)
        before.endRest()
        var after = before
        after.complete(source: .manual, at: now)
        manager.loadDemo(phone: WorkoutManager.state(of: before), offline: nil, prompt: nil, heartRate: nil, replica: after)
        manager.completeManually()
        manager.turnCrown(to: 8)
        manager.connectionLost()
        #expect(manager.prompt == nil)
        #expect(queuedSet()?.performance.reps == 8)
    }

    @Test("Un doble toque en «Hecha» no borra la serie: «Deshacer» espera un momento")
    func doubleTapKeepsTheSet() throws {
        emptyQueue()
        let now = Date.now
        let before = workout(now)
        let ref = try #require(before.display.ref)
        manager.loadDemo(phone: nil, offline: before, prompt: nil, heartRate: nil)
        manager.completeManually()
        manager.primaryChanged(at: now)
        _ = manager.promptSecondary(try #require(manager.prompt))
        #expect(manager.offline?.session.log(ref) != nil, "El segundo toque no hace nada")
        manager.primaryChanged(at: .distantPast)
        _ = manager.promptSecondary(try #require(manager.prompt))
        #expect(manager.offline?.session.log(ref) == nil, "«Deshacer» a propósito sí la quita")
        emptyQueue()
    }

    @Test("«Hecha» con la corona todavía girando registra el peso que se ve")
    func doneWhileTurningTheCrown() throws {
        emptyQueue()
        let before = workout(.now)
        let ref = try #require(before.display.ref)
        for offline in [true, false] {
            manager.loadDemo(phone: offline ? nil : WorkoutManager.state(of: before), offline: offline ? before : nil, prompt: nil,
                             heartRate: nil, mirrored: !offline, replica: offline ? nil : before)
            manager.turnWeight(to: 41)
            manager.completeManually()
            let session = offline ? manager.offline?.session : manager.localState?.state.snapshot?.session
            #expect(manager.prompt?.weight == 41)
            if offline { #expect(session?.log(ref)?.performance.weight == 41) }
            if !offline { #expect(manager.unconfirmed.last?.weight == 41) }
            manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        }
        emptyQueue()
    }

    @Test("Sin peso elegido, «Hecha» no guarda 0 kg; un 0 elegido con la corona sí vale")
    func noSilentZero() throws {
        emptyQueue()
        let now = Date.now
        var routine = WatchDemo.push(day: now)
        let exercise = SessionExercise(id: "x", exerciseID: "x", name: "Remo", sets: [SetSpec(weight: 0, reps: 10), SetSpec(weight: 0, reps: 10)])
        routine.session = WorkoutSession(routineID: routine.key, routineName: routine.name, exercises: [exercise],
                                         restPreferences: RestPreferences(always: .automatic), startedAt: now)
        routine.weightless = ["x"]
        manager.loadDemo(phone: nil, offline: OfflineWorkout(routine: routine, unit: .kilograms, startedAt: now), prompt: nil, heartRate: nil)
        manager.completeManually()
        #expect(manager.offline?.session.logs.isEmpty == true)
        manager.setWeight(0)
        manager.completeManually()
        #expect(manager.offline?.session.logs.count == 1)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        emptyQueue()
    }

    @Test("La última serie con iPhone: el Fin espera a que se cierre la pregunta de las reps")
    func lastSetWaitsForTheQuestion() async throws {
        emptyQueue()
        let now = Date.now
        var routine = WatchDemo.push(day: now)
        let exercise = SessionExercise(id: "x", exerciseID: "x", name: "Remo", sets: [SetSpec(weight: 40, reps: 10)])
        routine.session = WorkoutSession(routineID: routine.key, routineName: routine.name, exercises: [exercise],
                                         restPreferences: RestPreferences(always: .automatic), startedAt: now)
        let copy = OfflineWorkout(routine: routine, unit: .kilograms, startedAt: now)
        manager.loadDemo(phone: WorkoutManager.state(of: copy), offline: nil, prompt: nil, heartRate: nil, mirrored: true, replica: copy)
        manager.completeManually()
        #expect(manager.finishAfterPrompt == SetRef(slot: "x", index: 0))
        #expect(manager.finishRequestedAt == nil)
        manager.turnCrown(to: 7)
        manager.resolve(try #require(manager.prompt).review)
        #expect(manager.finishAfterPrompt == nil)
        // Termina por el iPhone o, si el aviso no le llega (aquí no hay ninguno), en el reloj con lo corregido.
        for _ in 0..<200 where manager.finishRequestedAt == nil && manager.finishedSummary == nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(manager.finishRequestedAt != nil || manager.finishedSummary != nil)
        if let own = manager.offline { #expect(own.session.logs.last?.performance.reps == 7) }
        manager.dismissFinished()
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        emptyQueue()
    }

    @Test("El esfuerzo elegido sin iPhone sale por la cola con el cierre")
    func effortReachesTheQueue() async throws {
        emptyQueue()
        var done = workout(.now)
        done.complete(source: .manual, at: .now)
        manager.loadDemo(phone: nil, offline: done, prompt: nil, heartRate: nil)
        await manager.finishWorkout()
        manager.saveFinished(effort: .hard)
        #expect(queue.items.last?.effort == "hard")
        manager.dismissOutcome()
        emptyQueue()
    }

    @Test("La serie marcada justo cuando se corta la conexión no se pierde, con su corrección", arguments: [false, true])
    func setSurvivesTheCut(answered: Bool) throws {
        emptyQueue()
        let now = Date.now
        var before = workout(now)
        before.endRest()
        let done = before.session.logs.count
        let ref = try #require(before.display.ref)
        // El iPhone nunca contestó: su copia no tiene la serie.
        manager.loadDemo(phone: WorkoutManager.state(of: before), offline: nil, prompt: nil, heartRate: nil, mirrored: true,
                         replica: before)
        manager.completeManually()
        manager.turnCrown(to: 7)
        if answered { manager.resolve(try #require(manager.prompt).review) }
        manager.connectionLost()
        #expect(manager.offline?.session.logs.count == done + 1)
        #expect(manager.offline?.session.log(ref)?.performance.reps == 7)
        #expect(manager.currentState?.display?.phase == .resting)
        #expect(queue.items.count { $0.ref == ref } == 1)
        #expect(queuedSet()?.performance.reps == 7)
        emptyQueue()
    }

    @Test("Saltaste de ejercicio, marcaste una serie y se cortó la conexión: la serie queda en ese ejercicio y va a la cola")
    func setAfterSkippingSurvivesTheCut() throws {
        emptyQueue()
        var before = workout(.now)
        before.endRest()
        let here = try #require(before.display.ref)
        var ahead = before
        ahead.skipExercise(here.slot)
        let next = try #require(ahead.display.ref)
        try #require(next.slot != here.slot)
        // El iPhone ya va en el ejercicio que sigue; la copia del reloj todavía va en el anterior.
        manager.loadDemo(phone: WorkoutManager.state(of: ahead), offline: nil, prompt: nil, heartRate: nil, mirrored: true,
                         replica: before)
        manager.completeManually()
        manager.turnCrown(to: 7)
        manager.connectionLost()
        #expect(manager.offline?.session.logs.count == before.session.logs.count + 1)
        #expect(manager.offline?.session.log(next)?.performance.reps == 7)
        #expect(manager.offline?.session.log(here) == nil)
        #expect(queue.items.count { $0.ref == next } == 1)
        emptyQueue()
    }

    @Test("M3: si se cortó en pausa, «Seguir» funciona sin iPhone")
    func resumeWithoutPhone() throws {
        emptyQueue()
        let now = Date.now
        var session = workout(now).session
        session.pause(at: now.addingTimeInterval(-30))
        let snapshot = WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms, session: session,
                                            lastTimes: [:], rest: nil, zones: nil)
        manager.loadDemo(phone: nil, offline: OfflineWorkout(snapshot: snapshot), prompt: nil, heartRate: nil, tookOver: true)
        #expect(manager.isPaused)
        #expect(manager.canTogglePause)
        manager.togglePause()
        #expect(!manager.isPaused)
    }

    @Test("G4: lo que quedó de un entrenamiento que watchOS cerró se termina (sin perder lo hecho) solo si el reloj lo llevaba solo")
    func leftoverAfterACrash() throws {
        let now = Date.now
        var alone = workout(now)
        alone.complete(source: .manual, at: now.addingTimeInterval(-300))
        let saved = WorkoutManager.Recovery(offline: alone, replica: nil, tookOver: true, startedAlone: true, finishedAt: nil,
                                            workoutStart: alone.startedAt)
        guard case .finished(let session)? = WorkoutManager.leftoverFinish(saved)?.kind else { Issue.record("No se cerró"); return }
        #expect(session.endedAt == now.addingTimeInterval(-300), "Termina a la hora de su última serie")
        var copy = saved
        copy.startedAlone = false
        #expect(WorkoutManager.leftoverFinish(copy) == nil, "La copia del iPhone la termina el iPhone")
        let url = URL.temporaryDirectory.appending(path: "recuperacion-\(UUID().uuidString).json")
        try WorkoutManager.write(saved, to: url)
        #expect(WorkoutManager.loadRecovery(from: url) == saved)
        // La zona más alta de Salud no tiene techo: también se guarda (con el JSON normal no quedaba nada que retomar).
        copy.offline = OfflineWorkout(snapshot: WatchSessionSnapshot(
            routineKey: alone.routineKey, trainingType: alone.trainingType, unit: .kilograms, session: alone.session, lastTimes: [:],
            rest: nil, zones: HeartRateZones(upperBounds: [104, 123, 141, 160, .infinity])))
        try WorkoutManager.write(copy, to: url)
        #expect(WorkoutManager.loadRecovery(from: url) == copy)
        try? FileManager.default.removeItem(at: url)
    }

    @Test("RETOMAR-A: se pregunta por lo de hace menos de dos horas; no por lo terminado, lo descartado ni lo que no tiene series")
    func resumesOnlyWhatMakesSense() {
        let now = Date.now
        var alone = workout(now)
        var saved = WorkoutManager.Recovery(offline: alone, replica: nil, tookOver: true, startedAlone: true)
        #expect(WorkoutManager.canResume(saved, now: now) == nil, "Sin series no hay nada que seguir")
        alone.complete(source: .manual, at: now.addingTimeInterval(-720))
        saved.offline = alone
        #expect(WorkoutManager.canResume(saved, now: now) == alone)
        #expect(WorkoutManager.canResume(saved, now: now.addingTimeInterval(2 * 3600)) == nil, "Lo viejo se cierra")
        var copy = saved
        copy.offline = nil
        copy.replica = alone
        #expect(WorkoutManager.canResume(copy, now: now) == alone, "La copia del iPhone también")
        var done = saved
        done.finishedAt = now
        #expect(WorkoutManager.canResume(done, now: now) == nil)
        done = saved
        done.discarded = true
        #expect(WorkoutManager.canResume(done, now: now) == nil)
    }

    @Test("RETOMAR-A: «Seguir» deja la rutina en la serie donde iba, con lo del iPhone en el reloj; «Terminar» la cierra y lo dice")
    func resumeLeftover() async throws {
        let now = Date.now
        var alone = workout(now)
        alone.complete(source: .manual, at: now.addingTimeInterval(-300))
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        manager.loadDemoLeftover(.init(offline: nil, replica: alone, tookOver: false, startedAlone: false))
        await manager.resumeLeftover()
        #expect(manager.leftover == nil && manager.phase == .running)
        #expect(manager.offline?.session.logs == alone.session.logs, "Sigue donde iba")
        #expect(manager.currentState?.display?.ref == alone.display.ref)
        await manager.end(save: false)

        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        manager.loadDemoLeftover(.init(offline: alone, replica: nil, tookOver: true, startedAlone: true))
        manager.finishLeftover()
        #expect(manager.leftover == nil && manager.offline == nil)
        #expect(manager.outcome == .healthFailed, "Salud no lo guardó; las series sí")
        manager.dismissOutcome()
    }

    @Test("RETOMAR-A: si se cerró con todo hecho, «Seguir» lleva al final; no enseña el inicio mientras sigue midiendo")
    func resumeAfterTheLastSet() async throws {
        let now = Date.now
        var alone = workout(now)
        for _ in 0..<200 where !alone.isFinished { alone.complete(source: .manual, at: now.addingTimeInterval(-60)) }
        #expect(alone.isFinished && alone.session.endedAt == nil)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        manager.loadDemoLeftover(.init(offline: alone, replica: nil, tookOver: true, startedAlone: true))
        await manager.resumeLeftover()
        #expect(manager.offlineDone && manager.finishedSummary != nil)
        manager.dismissFinished()
        await manager.end(save: false)
    }

    @Test("RETOMAR-A: si se cerró en pausa, «Seguir» quita la pausa")
    func resumeFromAPause() async throws {
        let now = Date.now
        var alone = workout(now)
        alone.complete(source: .manual, at: now.addingTimeInterval(-300))
        let paused = alone.pause(at: now.addingTimeInterval(-200))
        #expect(paused)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        manager.loadDemoLeftover(.init(offline: alone, replica: nil, tookOver: true, startedAlone: true))
        await manager.resumeLeftover()
        #expect(manager.phase == .running && !manager.isPaused)
        await manager.end(save: false)
    }

    @Test("La app se cerró tras cambiar un ejercicio sin iPhone: al volver, la copia del iPhone no deshace el cambio")
    func swapSurvivesACrash() throws {
        emptyQueue()
        let now = Date.now
        let snapshot = WatchSessionSnapshot(routineKey: "empuje-b", trainingType: "empuje", unit: .kilograms,
                                            session: workout(now).session, lastTimes: [:], rest: nil, zones: nil)
        var mine = OfflineWorkout(snapshot: snapshot)
        let slot = try #require(mine.session.current?.slot)
        let replaced = mine.replaceExercise(slot, with: press)
        #expect(replaced != nil)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.restore(.init(offline: mine, replica: nil, tookOver: true, startedAlone: false))
        var state = WorkoutManager.state(of: OfflineWorkout(snapshot: snapshot))
        state.snapshot = snapshot
        manager.receiveFromPhone([try WatchMessage.state(state).encoded()])
        #expect(manager.offline?.display.exerciseID == press.key)
        emptyQueue()
    }

    @Test("Salud retoma el entrenamiento y no hay archivo: el reloj le pide la sesión al iPhone en vez de quedarse esperando")
    func recoveredWithoutAFileAsksThePhone() async {
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.restore(nil)
        #expect(manager.isAskingPhone)
        await manager.end(save: false)
        #expect(!manager.isAskingPhone)
    }

    @Test("RETOMAR-A: descartado en el iPhone, ya no se pregunta; con algo que el iPhone no ha visto, sí")
    func leftoverDiscardedOnThePhone() {
        emptyQueue()
        let now = Date.now
        var copy = workout(now)
        copy.complete(source: .manual, at: now.addingTimeInterval(-300))
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        manager.loadDemoLeftover(.init(offline: nil, replica: copy, tookOver: false, startedAlone: false))
        #expect(manager.sessionEnded(saved: false, workout: workout(now.addingTimeInterval(-9000)).workoutID, endedAt: nil) == nil)
        #expect(manager.leftover != nil, "El fin de otra sesión no la toca")
        #expect(manager.sessionEnded(saved: false, workout: copy.workoutID, endedAt: nil) == nil)
        #expect(manager.leftover == nil)
        manager.loadDemoLeftover(.init(offline: copy, replica: nil, tookOver: true, startedAlone: false, asking: copy.session.logs.last?.ref))
        manager.sessionEnded(saved: false, workout: copy.workoutID, endedAt: nil)
        #expect(manager.leftover != nil, "Esa serie nunca salió del reloj")
        manager.loadDemoLeftover(nil)
    }

    @Test("La app se cerró con «¿Cuántas reps?» en pantalla: esa serie sale antes que el fin")
    func askedSetIsSentAfterACrash() throws {
        emptyQueue()
        let now = Date.now
        var copy = workout(now)
        let done = copy.complete(source: .manual, at: now.addingTimeInterval(-60))
        let log = try #require(done)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        manager.loadDemoExtras(phase: .idle)
        manager.loadDemoLeftover(.init(offline: copy, replica: nil, tookOver: true, startedAlone: false, asking: log.ref))
        manager.finishLeftover()
        #expect(queue.items.first?.setLog?.ref == log.ref)
        guard case .finished? = queue.items.last?.kind else { Issue.record("No salió el fin"); return }
        manager.dismissOutcome()
        emptyQueue()
    }

    @Test("LIBRE-A: ya hay algo hecho cuando Libre vuelve a la lista; al empezar, no")
    func finishFromTheFreeList() {
        WatchDemo.show("libre-terminar", now: .now)
        #expect(manager.currentState?.display?.phase == .choosing)
        #expect((manager.currentState?.display?.setsProgress?.done ?? 0) > 0)
        WatchDemo.show("libre", now: .now)
        #expect((manager.currentState?.display?.setsProgress?.done ?? 0) == 0)
    }

    @Test("m3: cerrar dos veces a la vez cierra una sola")
    func endTwice() async {
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil)
        async let first: Void = manager.end(save: true)
        async let second: Void = manager.end(save: true)
        _ = await (first, second)
        #expect(manager.phase == .idle)
    }
}

/// Sin iPhone se pausa, se sigue y se descarta; «Tus rutinas» elige la que se empieza.
extension WatchFlowTests {
    @Test("IR3: sin iPhone, «Pausar» detiene la sesión del reloj y «Seguir» la reanuda")
    func pauseWithoutPhone() throws {
        _ = startOffline()
        #expect(manager.canTogglePause)
        manager.togglePause()
        #expect(manager.isPaused)
        #expect(manager.offline?.isPaused == true)
        manager.togglePause()
        #expect(!manager.isPaused)
    }

    @Test("IR3: «Descartar» solo con la sesión que empezó el reloj; sale a la cola y el reloj vuelve a la de hoy")
    func discardWithoutPhone() async throws {
        emptyQueue()
        let now = Date.now
        let workout = OfflineWorkout(routine: WatchDemo.push(day: now), unit: .kilograms, startedAt: now.addingTimeInterval(-60))
        manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil, tookOver: true, replica: workout)
        #expect(!manager.canDiscard, "La copia del iPhone se descarta en el iPhone")
        manager.loadDemo(phone: nil, offline: workout, prompt: nil, heartRate: nil, startedAlone: true)
        #expect(manager.canDiscard)
        await manager.discardOffline()
        #expect(manager.phase == .idle)
        #expect(manager.offline == nil)
        #expect(queue.items.last?.kind == .discarded)
        #expect(queue.items.last.map(workout.workoutID.owns) == true)
        emptyQueue()
    }
}

/// «Vamos con todo».
extension WatchFlowTests {
    var press: WatchSwap { WatchSwap(key: "db-press", name: "Press con mancuernas", weight: 30, reps: 10) }

    @Test("CAMBIAR-A: sin iPhone, tocar otro ejercicio lo pone en su lugar con su peso; otro que no es el de ahora, no")
    func replaceWithoutPhone() throws {
        _ = startOffline()
        let key = try #require(manager.currentState?.display?.exerciseID)
        #expect(!manager.canReplace("otro"))
        let done = manager.replaceExercise(key, with: press)
        #expect(done)
        #expect(manager.currentState?.display?.exerciseID == "db-press")
        #expect(manager.currentState?.display?.load.weight == 30)
        let again = manager.replaceExercise(key, with: press)
        #expect(!again, "La ficha vieja ya no cambia nada")
        manager.completeManually()
        manager.resolve(try #require(manager.prompt).review)
        #expect(queuedSet()?.exerciseID == "db-press")
        emptyQueue()
    }

    @Test("«Deshacer» el ejercicio saltado sin iPhone lo regresa aunque el salto se haya hecho con él")
    func undoSkipWithoutPhone() throws {
        _ = startOffline()
        let slot = try #require(manager.currentSlot)
        manager.skipExercise()
        #expect(manager.currentSlot != slot)
        manager.undoLast()
        #expect(manager.currentSlot == slot)
        #expect(queuedSet() == nil, "No tocó ninguna serie")
    }

    @Test("Un récord dice su peso con unidad, en kilos y en libras: en el final y en «Récord posible»")
    func recordsSayTheirUnit() throws {
        let now = Date.now
        let routine = WatchDemo.push(day: now)
        for unit in [WeightUnit.kilograms, .pounds] {
            var display = OfflineWorkout(routine: routine, unit: unit, startedAt: now).display
            var summary = WatchSetDisplay.Summary(sets: 6, volume: 0)
            summary.recordLines = [.init(name: "Press inclinado", load: WatchLoad(weight: 36, reps: 10))]
            #expect(WatchScreens.records(summary, unit).first?.load.contains(unit == .kilograms ? "36 kg" : "lb") == true)
            display.recordPossible = true
            display.lastTime = WatchLoad(weight: 34, reps: 10)
            let caption = try #require(WatchScreens.working(display, now: now, heartRate: nil).caption)
            #expect(caption.contains(unit == .kilograms ? "34 kg" : "lb"), "\(caption)")
        }
    }

    @Test("Sin iPhone, «Deshacer» un salto no se lleva lo que hiciste después: la pausa y la serie agregada se quedan")
    func undoSkipKeepsLaterChanges() throws {
        _ = startOffline()
        let slot = try #require(manager.currentSlot)
        let sets = try #require(manager.currentState?.display?.setsProgress?.total)
        manager.skipExercise()
        manager.addSet()
        manager.togglePause()
        #expect(manager.isPaused)
        manager.undoLast()
        #expect(manager.currentSlot == slot)
        #expect(manager.isPaused, "El reloj sigue en pausa, como Salud")
        #expect(manager.currentState?.display?.setsProgress?.total == sets + 1)
    }

    @Test("El estado guardado del reloj se rehace con cada cambio")
    func cachedStateFollowsChanges() throws {
        _ = startOffline()
        let before = try #require(manager.currentState?.display?.setsProgress?.total)
        manager.addSet()
        #expect(manager.currentState?.display?.setsProgress?.total == before + 1)
        manager.togglePause()
        #expect(manager.currentState?.display?.clockPausedAt != nil)
    }

    @Test("DISCOS-A: los discos de un lado; la barra sola; lo más cerca si no se arma; nada sin barra o sin peso elegido")
    func platesPerSide() throws {
        _ = startOffline()
        var display = try #require(manager.currentState?.display)
        var card = WatchExerciseDetail(technique: [], muscle: "", equipment: "", last: nil, best: nil, note: nil, hasVideo: false)
        display.load.weight = 90
        display.needsWeight = nil
        #expect(WatchScreens.discs(display, detail: card) == nil)
        card.plates = [25, 20, 10, 5, 2.5].map { PlateStock(weight: $0) }
        card.plateUnit = .kilograms
        #expect(WatchScreens.discs(display, detail: card)?.plates == "25 + 20 kg")
        #expect(WatchScreens.discs(display, detail: card)?.note == nil)
        display.load.weight = 0
        #expect(WatchScreens.discs(display, detail: card)?.plates == WatchText.barOnly)
        display.load.weight = 91
        #expect(WatchScreens.discs(display, detail: card)?.plates == "25 + 20 kg")
        #expect(WatchScreens.discs(display, detail: card)?.note == WatchText.platesOff("90 kg", "91"))
        // Con discos en libras, las dos cifras en libras.
        var pounds = card
        pounds.plates = [45, 25, 10, 5].map { PlateStock(weight: $0) }
        pounds.plateUnit = .pounds
        display.load.weight = WeightUnit.pounds.kilograms(203)
        #expect(WatchScreens.discs(display, detail: pounds)?.note == WatchText.platesOff("200 lb", "203"))
        display.needsWeight = true
        #expect(WatchScreens.discs(display, detail: card) == nil)
    }

    @Test("Sin conexión, el descanso lo dice en el título y no solo por dentro")
    func noticeWhileResting() throws {
        _ = startOffline()
        manager.completeManually()
        manager.primaryAction()
        let display = try #require(manager.currentState?.display)
        #expect(display.phase == .resting)
        let content = WatchScreens.resting(display, now: .now, heartRate: nil, notice: .unreachable)
        #expect(content.notice == WatchText.phoneUnreachable)
        #expect(content.settled().notice == nil && content.settled().noticeBadge != nil)
        emptyQueue()
    }
}

/// Lote 2 (cacería de estados): cada cierre dice qué pasó, nada se toca dos veces sin querer y lo que el reloj dice de sí
/// mismo es verdad.
extension WatchFlowTests {
    @Test("S1, S2: «No guardar» con iPhone espera su confirmación; al llegar, «Descartado»; si allá se guardó, eso")
    func discardWaitsForPhone() async throws {
        let first = phoneFinal()
        await manager.dontSaveShort()
        #expect(manager.outcome == .discardPending, "Sin pregunta de muy corta, «No guardar» es el del final")
        try await #require(manager.sessionEnded(saved: false, workout: first.workoutID, endedAt: nil)).value
        #expect(manager.outcome == .discarded)
        manager.dismissOutcome()
        let second = phoneFinal()
        manager.discardFinished()
        try await #require(manager.sessionEnded(saved: true, workout: second.workoutID, endedAt: nil)).value
        #expect([WatchOutcome.savedToHealth, .healthDenied, .healthFailed, .healthIncomplete].contains(manager.outcome))
        manager.dismissOutcome()
    }

    @Test("S3: sin rutina que bajara, empezar en el reloj entrena Libre con los básicos (no Salud abierto sin nada)")
    func noRoutineStartsFree() throws {
        emptyQueue()
        WatchConnector.shared.loadDemo(plan: nil, catalog: nil)
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: true)
        manager.receiveFromPhone([try WatchMessage.startDeclined.encoded()])
        #expect(manager.offline?.routineKey == WatchSetDisplay.freeRoutineKey)
        #expect(manager.currentState?.display?.freeChoices?.isEmpty == false)
        manager.choose(WatchDemo.push(day: .now).key)
    }

    @Test("S5: el botón principal nuevo no acepta toques un momento; luego sí")
    func newPrimaryWaits() {
        let now = Date.now
        manager.primaryChanged(at: now)
        #expect(!manager.acceptsPrimary(at: now.addingTimeInterval(WatchMetrics.primaryRespite / 2)))
        #expect(manager.acceptsPrimary(at: now.addingTimeInterval(WatchMetrics.primaryRespite + 0.1)))
        manager.primaryChanged(at: .distantPast)
    }

    @Test("S6: el botón de Acción no guarda, no descarta ni termina desde un final; en la serie hace lo del botón")
    func actionButtonIsSafe() {
        _ = phoneFinal()
        manager.actionButton()
        #expect(manager.finishedSummary != nil, "El final sigue esperando la decisión")
        manager.dismissFinished()
        _ = startOffline()
        manager.primaryChanged(at: .distantPast)
        manager.actionButton()
        #expect(manager.prompt != nil, "En la serie, «Hecha»")
        if let open = manager.prompt { manager.resolve(open.review) }
    }

    @Test("S7: un «Terminar» que quedó abierto después del final no abre otro")
    func lateFinishDoesNothing() async {
        _ = phoneFinal()
        await manager.finishWorkout()
        #expect(manager.finishRequestedAt == nil && !manager.isFinishing)
        manager.dismissFinished()
    }

    @Test("S8: el iPhone descarta a media serie: el reloj dice «Descartado en tu iPhone» con lo hecho")
    func phoneDiscardsMidSet() async throws {
        emptyQueue()
        let now = Date.now
        var workout = workout(now)
        workout.complete(source: .manual, at: now.addingTimeInterval(-60))
        manager.loadDemo(phone: WorkoutManager.state(of: workout), offline: nil, prompt: nil, heartRate: nil)
        try await #require(manager.sessionEnded(saved: false, workout: workout.workoutID, endedAt: nil)).value
        #expect(manager.outcome == .discardedOnPhone)
        #expect(manager.outcomeSummary?.summary.sets == 1)
        manager.dismissOutcome()
    }

    @Test("S9: sin sesión que mostrar (conectando) no hay «Pausar»")
    func noPauseWhileConnecting() {
        manager.loadDemo(phone: nil, offline: nil, prompt: nil, heartRate: nil, mirrored: true)
        #expect(!manager.canTogglePause)
        _ = startOffline()
        #expect(manager.canTogglePause)
    }

    @Test("S13: sin iPhone, la última serie lleva a «Terminaste» sin cerrar Salud; «Otra serie» vuelve a entrenar")
    func lastSetWaitsBeforeClosing() {
        emptyQueue()
        let now = Date.now
        let spec = SetSpec(kind: .timed, weight: 0, reps: nil, seconds: 30)
        let exercises = [SessionExercise(exerciseID: "plank", name: "Plancha", sets: [spec])]
        let session = WorkoutSession(routineID: "t", routineName: "T", exercises: exercises,
                                     restPreferences: RestPreferences(always: .automatic), startedAt: now)
        let routine = WatchPlannedRoutine(key: "t", name: "T", trainingType: "core", day: now, session: session, lastTimes: [:])
        manager.loadDemo(phone: nil, offline: OfflineWorkout(routine: routine, unit: .kilograms, startedAt: now.addingTimeInterval(-900)),
                         prompt: nil, heartRate: nil, startedAlone: true)
        manager.completeManually()
        #expect(manager.finishedSummary == nil)
        #expect(queue.items.isEmpty)
        manager.loadDemoExtras(timedStart: now.addingTimeInterval(-WorkoutManager.timedLeadIn - 30))
        manager.completeManually()
        #expect(manager.finishedSummary != nil && manager.phase == .running, "«Terminaste», con Salud aún abierto")
        manager.keepTrainingAfterDone()
        #expect(manager.finishedSummary == nil)
        #expect(manager.currentState?.display?.phase == .working, "Otra serie del último ejercicio")
        emptyQueue()
    }

    @Test("S14: lo que el reloj terminó solo se recuerda por rutina")
    func remembersDoneRoutine() {
        let connector = WatchConnector.shared
        connector.forgetMemory()
        let at = Date(timeIntervalSinceReferenceDate: 800_000_000)
        connector.markDone("empuje-b", at: at)
        #expect(connector.doneRoutines["empuje-b"] == at)
        connector.forgetMemory()
        #expect(connector.doneRoutines.isEmpty)
    }

    @Test("S18: sin permiso de Salud, el final dice que las series sí quedan en Cénit")
    func deniedKeepsSetsInCenit() {
        #expect(WatchOutcome.healthDenied.detail(stats: "") == WatchText.setsStayInCenit)
    }

    @Test("S21: un básico de Libre empieza con lo último que hiciste en el reloj")
    func basicsRememberLastLoad() {
        let connector = WatchConnector.shared
        connector.forgetMemory()
        emptyQueue()
        let now = Date.now
        var workout = OfflineWorkout(freeNamed: WatchText.free, choices: WatchConnector.withBasics([]), unit: .kilograms,
                                     startedAt: now)
        workout.addExercise(key: "bench-press")
        workout.setWeight(42)
        if let log = workout.complete(reps: 8, source: .manual, at: now), let item = workout.item(for: log.ref) {
            connector.enqueue(item)
        }
        #expect(connector.lastLoads["bench-press"]?.weight == 42)
        #expect(WatchConnector.withBasics([], lastLoads: connector.lastLoads).first { $0.key == "bench-press" }?.last?.weight == 42)
        connector.forgetMemory()
        emptyQueue()
    }

    @Test("S4, H16, H26: el aviso dice lo que pasó: Salud dejó de medir, el iPhone sigue, «Otra serie» agregada")
    func noticesSayWhatHappened() {
        let now = Date.now
        _ = startOffline()
        manager.loadDemoExtras(healthStoppedAt: now)
        #expect(manager.notice(at: now) == .healthStopped)
        manager.loadDemoExtras(followedPhoneAt: now)
        #expect(manager.notice(at: now) == .followsPhone)
        manager.loadDemoExtras()
        manager.addSet()
        #expect(manager.notice(at: .now) == .setAdded)
        manager.loadDemoExtras()
    }

    @Test("H20: en el descanso también se dice «Sin conexión al iPhone»")
    func restSaysUnreachable() {
        let now = Date.now
        var workout = workout(now)
        workout.complete(source: .manual, at: now.addingTimeInterval(-20))
        let c = WatchScreens.resting(workout.display(at: now), now: now, heartRate: nil, notice: .unreachable)
        #expect(c.caption == WatchText.phoneUnreachable)
    }

    @Test("H25: «Deshacer» justo después de «Saltar ejercicio» lo regresa")
    func undoSkip() {
        _ = startOffline()
        let before = manager.currentState?.display?.exerciseID
        manager.skipExercise()
        #expect(manager.currentState?.display?.exerciseID != before)
        #expect(manager.canUndo)
        manager.undoLast()
        #expect(manager.currentState?.display?.exerciseID == before)
    }
}
