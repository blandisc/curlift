import Testing
import Foundation
import SwiftUI
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

// Auditoría del flujo principal, parte A: la sesión de entrenamiento y el movimiento.

// MARK: - El vocabulario de movimiento

@MainActor
@Suite("Auditoría M7: vocabulario de movimiento")
struct AuditoriaMovimientoTests {
    @Test("Seis movimientos con nombre y los valores de la auditoría")
    func vocabulary() {
        #expect(CenitMotion.press == .easeOut(duration: 0.1))
        #expect(CenitMotion.tick == .spring(duration: 0.3, bounce: 0.15))
        #expect(CenitMotion.settle == .spring(duration: 0.4, bounce: 0))
        #expect(CenitMotion.travel == .spring(duration: 0.5, bounce: 0))
        #expect(CenitMotion.celebrate == .spring(duration: 0.6, bounce: 0.3))
        #expect(CenitMotion.reduced == .easeInOut(duration: 0.15))
    }

    @Test("Una sola función elige el respaldo de Reducir movimiento: un fundido de 0.15 s")
    func reducedFallback() {
        #expect(CenitMotion.animation(CenitMotion.travel, reduceMotion: true) == CenitMotion.reduced)
        #expect(CenitMotion.animation(CenitMotion.travel, reduceMotion: false) == CenitMotion.travel)
    }

    @Test("La guardia no deja curvas sueltas en Features")
    func lintRule() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("scripts/design-lint-rules.json")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let rules = json?["reglas"] as? [[String: Any]] ?? []
        let rule = try #require(rules.first { $0["id"] as? String == "curva-suelta" })
        #expect((rule["solo_en"] as? [String] ?? []).contains("Cenit/Features/"))
        let regex = try NSRegularExpression(pattern: rule["patron"] as? String ?? "")
        func hits(_ line: String) -> Bool { regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil }
        #expect(hits("withAnimation(.spring(duration: 0.5, bounce: 0.12)) {"))
        #expect(!hits("withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {"))
    }
}

// MARK: - Ayudas

@MainActor
private func auditRoutine(_ name: String, _ items: [(String, [SetSpec])], in context: ModelContext) throws -> Routine {
    var draft = RoutineDraft(type: .full)
    draft.name = name
    for (key, sets) in items {
        let exercise = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first)
        draft.add(exercise, last: nil)
        draft.items[draft.items.count - 1].sets = sets.map(RoutineDraft.DraftSet.init(spec:))
    }
    return draft.save(into: nil, context: context, now: canvasToday)
}

/// Marca la serie que toca y, si queda descansando, salta el descanso.
@MainActor
private func mark(_ model: SessionModel, clock: TestClock) {
    if model.isResting { model.endRest(ready: false) }
    model.primaryAction()
    clock.advance(60)
}

/// Empuje B con el press banca en su primera serie de trabajo (los dos calentamientos hechos): 100 × 6 rompe el récord
/// (antes 97.5 × 6).
@MainActor
private func pushAtFirstWorkSet() throws -> (SessionModel, TestClock) {
    let context = try makeContext()
    let clock = TestClock(canvasToday)
    let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
    model.isVoiceOverRunning = { false }
    while model.currentSpec?.kind == .warmup { mark(model, clock: clock) }
    if model.isResting { model.endRest(ready: false) }
    return (model, clock)
}

// MARK: - La sesión

@MainActor
@Suite("Auditoría A: la sesión de entrenamiento")
struct AuditoriaSesionTests {
    @Test("M1 + M8: marcar suena al soltar; deshacer vacía el punto, regresa 'ahora' y suena ligero")
    func markAndUndo() throws {
        let (model, _) = try pushAtFirstWorkSet()
        let ref = try #require(model.current)
        let ticks = model.tickCount
        model.primaryAction()
        #expect(model.tickCount == ticks + 1)
        #expect(model.session.status(of: ref) == .done)
        model.performUndo()
        #expect(model.undoCount == 1)
        #expect(model.current == ref)
        #expect(model.session.status(of: ref) == .current)
    }

    @Test("M2 + H13: el récord se celebra una sola vez, en la serie que se marca, y VoiceOver lo dice")
    func recordCelebratesOnce() throws {
        let (model, clock) = try pushAtFirstWorkSet()
        let ref = try #require(model.current)
        model.primaryAction()
        #expect(model.recordCount == 1)
        #expect(model.celebratingRecord == ref)
        #expect(model.lastAnnouncement?.contains(String(localized: "Serie \(model.setNumber(ref)) hecha")) == true)
        #expect(model.lastAnnouncement?.contains("Récord") == true)
        mark(model, clock: clock)
        #expect(model.celebratingRecord != ref, "La siguiente serie suelta la celebración: el aro no se repite al reaparecer")
    }

    @Test("M3: el descanso cuenta 3, 2 y 1 en la mano y deja ver el anillo en menta un momento")
    func restCountdownAndReady() throws {
        let (model, clock) = try pushAtFirstWorkSet()
        model.applyRest(.fixed(seconds: 60), scope: .always)
        model.primaryAction()
        #expect(model.isResting)
        clock.advance(57)
        model.tick()
        #expect(model.countdownCount == 1)
        model.tick()
        #expect(model.countdownCount == 1, "El mismo segundo no se cuenta dos veces")
        clock.advance(1); model.tick()
        clock.advance(1); model.tick()
        #expect(model.countdownCount == 3)
        clock.advance(1); model.tick()
        #expect(!model.isResting)
        #expect(model.readyCount == 1)
        #expect(model.readyRest != nil)
        #expect(model.lastAnnouncement == String(localized: "Descanso terminado"))
        model.settleReadyRest()
        #expect(model.readyRest == nil)
    }

    @Test("U1 + H8: la última serie se anuncia y el botón dice 'Hecha y terminar'; con saltadas, cuántas quedan")
    func lastSetIsAnnounced() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let routine = try auditRoutine("Remo", [("barbell-row", [.work(60, reps: 8), .work(60, reps: 8), .work(60, reps: 8)])], in: context)
        let model = SessionModel(routine: routine, context: context, clock: clock)
        #expect(!model.isLastSet)
        #expect(SessionText.lastSet(model) == nil)
        // El planeador puede agregar calentamientos: se salta la segunda serie de trabajo y se llega a la última.
        let slot = try #require(model.current).slot
        let exercise = try #require(model.session.exercise(slot))
        let work = exercise.sets.indices.filter { exercise.sets[$0].kind.isWorking }
        model.skip(SetRef(slot: slot, index: work[1]))
        while !model.isLastSet, model.current != nil { mark(model, clock: clock) }
        if model.isResting { model.endRest(ready: false) }
        #expect(model.isLastSet && model.finishesNow)
        #expect(SessionText.lastSet(model) == String(localized: "Última serie del entrenamiento · quedan \(1) sin hacer"))
        #expect(SessionText.primary(model: model).hasPrefix(String(localized: "Hecha y terminar · \("60") × \(8)").prefix(16)))
        mark(model, clock: clock)
        #expect(model.isFinished)
    }

    @Test("U2 + H9: durante el descanso se ve el reloj y la pregunta del esfuerzo a la vez")
    func restAndEffortTogether() throws {
        let (model, _) = try pushAtFirstWorkSet()
        model.primaryAction()
        #expect(model.rest != nil && model.effortPrompt != nil)
        let rest = try #require(model.rest)
        #expect(!SessionText.whileResting(rest).contains(String(localized: "Llevas \("0:00") de descanso")))
    }

    @Test("U3: el récord se anuncia antes de hacer la serie, con lo que hay en la placa")
    func recordAhead() throws {
        let (model, _) = try pushAtFirstWorkSet()
        let record = try #require(model.recordPreview)
        #expect(record.previous.weight < model.draftWeight || record.previous.reps < model.draftReps)
        let previous = SessionText.recordBefore(record.previous, bodyweight: false)
        #expect(previous.contains("\u{00A0}·\u{00A0}"))
        let bodyweight = SessionText.recordBefore(SetPerformance(weight: 0, reps: 8), bodyweight: true)
        #expect(bodyweight.contains("8\u{00A0}reps"))
        model.setWeight(40)
        model.setReps(2)
        #expect(model.recordPreview == nil)
    }

    @Test("U6 + H10: el calentamiento lleva su propia pista; la progresión llega con la serie de trabajo")
    func warmupHint() throws {
        let context = try makeContext()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
        #expect(model.currentSpec?.kind == .warmup)
        let line = try #require(model.warmupLine)
        #expect(line.hasPrefix(String(localized: "Calentamiento \(1) de \(2)")))
        #expect(line.contains("%"))
    }

    @Test("H16: por lado, sin 'c/l'")
    func perSideWords() {
        #expect(SessionText.perSide("20 × 10") == String(localized: "\("20 × 10") por lado"))
        let spec = SetSpec(kind: .unilateral, weight: 20, reps: 10)
        #expect(!SessionText.compact(spec, bodyweight: false).contains("c/l"))
        #expect(SessionText.compact(spec, bodyweight: false).hasSuffix("×2"))
    }

    @Test("H3 + X2: deshacer espera a la siguiente acción o 10 s; con VoiceOver se queda")
    func undoWaits() throws {
        let (model, clock) = try pushAtFirstWorkSet()
        model.primaryAction()
        clock.advance(8); model.tick()
        #expect(model.undo != nil, "Antes eran 5 s")
        clock.advance(3); model.tick()
        #expect(model.undo == nil)

        let (spoken, spokenClock) = try pushAtFirstWorkSet()
        spoken.isVoiceOverRunning = { true }
        spoken.primaryAction()
        spokenClock.advance(60); spoken.tick()
        #expect(spoken.undo != nil, "Con VoiceOver el aviso se queda hasta que se cierre")
        spoken.toggle(.reps)
        #expect(spoken.undo == nil, "La siguiente acción lo quita")
    }

    @Test("X1 + H4: saltar una serie pendiente desde la app, con deshacer")
    func skipSet() throws {
        let (model, _) = try pushAtFirstWorkSet()
        let current = try #require(model.current)
        let later = SetRef(slot: current.slot, index: current.index + 1)
        #expect(model.nextSkippable(in: current.slot) == current)
        model.skip(later)
        #expect(model.session.status(of: later) == .skipped)
        guard case .skipped(let ref, _) = model.undo?.kind else { Issue.record("Falta el aviso de deshacer"); return }
        #expect(ref == later)
        model.performUndo()
        #expect(model.session.status(of: later) == .pending)
        model.skip(current)
        #expect(model.session.status(of: current) == .skipped)
        #expect(model.current != current)
    }

    @Test("X3: deslizar sube o baja las reps de una en una; mantener el peso abre el teclado")
    func adjustWithoutOpening() throws {
        let (model, _) = try pushAtFirstWorkSet()
        let reps = model.draftReps
        model.stepReps(by: 1)
        model.stepReps(by: 1)
        model.stepReps(by: -1)
        #expect(model.draftReps == reps + 1)
        model.openKeypad()
        #expect(model.editor == .keypad)
    }

    @Test("X6: al volver en menos de 2 horas, se abre la sesión con 'Seguimos'")
    func resumeOpensSession() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        for _ in 0..<3 { mark(model, clock: clock) }
        let app = AppModel(clock: FixedClock(now: clock.now.addingTimeInterval(30 * 60)))
        app.restoreOpenSession(context: context)
        let restored = try #require(app.session)
        #expect(app.isSessionPresented)
        let line = try #require(restored.resumeLine)
        #expect(line.hasPrefix(String(localized: "Seguimos · \("x"), serie \(1)").prefix(9)))
    }

    @Test("M4, M6, H18, H19: los valores de la auditoría")
    func values() {
        #expect(SessionScreen.finZoom < 1 && SessionScreen.sessionZoom > 1)
        #expect(FinView.recordsStart == 0.5 && FinView.recordsStagger == 0.06 && FinView.recordRise == 8)
        #expect(RestBreath.framesPerSecond == 15 && RestBreath.ring == 10 && RestBreath.ring + RestBreath.breathWidth == 12)
        #expect(SessionView.recordHapticDelay == .milliseconds(150))
        #expect(Figures.of("face-pull") != nil && Figures.of("hammer-curl") != nil)
        #expect(PlateExercise.partnerFigure == 0.5)
    }
}
