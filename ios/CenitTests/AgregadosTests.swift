import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitCore
import CenitDesign
import CenitMotion
@testable import Cenit

// Agregados v1: quién contó la serie, la frase del Fin y el aviso de que subió el Training Max.

// MARK: - 1. Quién contó la serie

@MainActor
@Suite("Agregados · quién contó la serie")
struct WatchOriginTests {
    struct Harness {
        let clock: TestClock
        let model: SessionModel
    }

    func harness() throws -> Harness {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        return Harness(clock: clock, model: model)
    }

    /// El reloj marca la serie que toca con `reps` (confiado).
    @discardableResult
    func watchLogs(_ h: Harness, reps: Int) throws -> SetRef {
        let ref = try #require(h.model.current)
        let end = h.clock.now.addingTimeInterval(-4)
        let report = WatchSetReport(ref: ref, start: end.addingTimeInterval(-30), end: end, estimatedReps: reps, confidence: 0.8,
                                    repConfidence: 0.8, mobility: .moving)
        #expect(h.model.completeFromWatch(report) == ref)
        return ref
    }

    @Test("El aviso dice \"Tu reloj contó la serie N · peso × reps\" con Corregir; el botón dice Deshacer")
    func notice() throws {
        let h = try harness()
        let manual = try #require(h.model.current)
        h.model.complete()
        #expect(h.model.watchNotice == nil, "Una serie del botón sigue con Deshacer")
        #expect(h.model.unreviewedWatchSet(manual) == nil)
        h.model.endRest(ready: false)
        let ref = try watchLogs(h, reps: 9)
        #expect(h.model.watchNotice == ref)
        let log = try #require(h.model.unreviewedWatchSet(ref))
        let text = SessionText.watchCounted(set: ref.index + 1, performance: log.performance, bodyweight: false)
        #expect(text == "Tu reloj contó la serie \(ref.index + 1) · \(MassText.number(log.performance.weight))\u{00A0}×\u{00A0}9")
    }

    @Test("El relojito bajo el punto: solo mientras no se revise, y VoiceOver lo dice")
    func glyphAndVoiceOver() throws {
        let h = try harness()
        let ref = try watchLogs(h, reps: 9)
        let log = try #require(h.model.unreviewedWatchSet(ref))
        #expect(log.source == .watchAutomatic)
        let weight = MassText.number(log.performance.weight)
        #expect(SessionText.watchDotAccessibility(set: 2, performance: SetPerformance(weight: 34, reps: 9), bodyweight: false)
            == "Serie 2, 34 kilos por 9, la contó tu reloj, sin revisar")
        #expect(SessionText.watchDotAccessibility(set: ref.index + 1, performance: log.performance, bodyweight: false)
            .contains("\(weight) kilos por 9, la contó tu reloj, sin revisar"))
    }

    @Test("Está bien: pasa a watchConfirmed, el relojito y el aviso se van")
    func confirm() throws {
        let h = try harness()
        let ref = try watchLogs(h, reps: 9)
        let log = try #require(h.model.session.log(ref))
        // "Está bien" guarda lo que contó el reloj (EditDoneSetSheet → editDoneSet con los valores de entrada).
        h.model.editDoneSet(ref, weight: log.performance.weight, reps: log.performance.reps, effort: nil)
        #expect(h.model.session.log(ref)?.source == .watchConfirmed)
        #expect(h.model.unreviewedWatchSet(ref) == nil)
        #expect(h.model.watchNotice == nil)
        #expect(h.model.undo == nil)
    }

    @Test("Eran N±1: lo más probable con las reps planeadas; pasa a watchCorrected")
    func alternative() throws {
        let h = try harness()
        let planned = try #require(h.model.current.flatMap { h.model.session.spec($0)?.reps })
        let ref = try watchLogs(h, reps: planned - 1)
        #expect(h.model.watchAlternativeReps(ref) == planned, "Contó una menos que lo planeado: \"Eran \(planned)\"")
        let weight = try #require(h.model.session.log(ref)?.performance.weight)
        h.model.editDoneSet(ref, weight: weight, reps: planned, effort: nil)
        #expect(h.model.session.log(ref)?.source == .watchCorrected)
        #expect(h.model.session.log(ref)?.performance.reps == planned)
        #expect(h.model.watchAlternativeReps(ref) == nil, "Ya revisada, no hay atajo")
        #expect(SessionText.watchAlternative(10) == "Eran 10")
        #expect(SessionText.watchReview(reps: 9) == "La contó tu reloj: 9 reps · revísala")
    }

    @Test("Si contó justo lo planeado, el atajo ofrece una menos")
    func alternativeAtPlan() throws {
        let h = try harness()
        let planned = try #require(h.model.current.flatMap { h.model.session.spec($0)?.reps })
        let ref = try watchLogs(h, reps: planned)
        #expect(h.model.watchAlternativeReps(ref) == planned - 1)
    }

    @Test("Sin tocar nada queda watchAutomatic, también al terminar")
    func untouched() throws {
        let h = try harness()
        let ref = try watchLogs(h, reps: 9)
        h.model.isVoiceOverRunning = { false }
        h.clock.advance(SessionModel.undoSeconds + 1)
        h.model.tick()
        #expect(h.model.watchNotice == nil, "El aviso se va solo pasados los \(Int(SessionModel.undoSeconds)) s")
        #expect(h.model.session.log(ref)?.source == .watchAutomatic)
        #expect(h.model.unreviewedWatchSet(ref) != nil, "El relojito sigue hasta que se revise")
        h.model.finish()
        #expect(h.model.session.log(ref)?.source == .watchAutomatic)
    }

    @Test("La demo agregado-origen: serie 2 del press inclinado por el reloj, 34 × 9, con el aviso")
    func demo() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.agregadoOrigenHoja.prepare(app: app, context: context, today: canvasToday)
        let model = try #require(app.session)
        let ref = SetRef(slot: "incline-db-press", index: 1)
        #expect(model.unreviewedWatchSet(ref)?.performance == SetPerformance(weight: 34, reps: 9))
        #expect(model.watchNotice == ref)
        #expect(model.watchAlternativeReps(ref) == 10)
        #expect(model.destination == .editDoneSet(ref))
    }
}

// MARK: - 2. La frase del Fin

@MainActor
@Suite("Agregados · la frase del Fin", .serialized)
struct FinInsightTests {
    @Test("La demo sin récords conserva el historial y limpia las estrellas y los puntos al regenerarse")
    func noRecordDemo() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.finSinRecords.prepare(app: app, context: context, today: canvasToday)
        let model = try #require(app.session)
        let records = model.session.records
        #expect(!records.isEmpty)
        for effort in [EffortLevel?.none, .hard] {
            if let effort { model.setSessionEffort(effort) }
            let summary = try #require(model.summary)
            #expect(summary.highlights.isEmpty && summary.records.isEmpty)
            #expect(!summary.exercises.contains { $0.hasRecord })
            #expect(!summary.exercises.flatMap(\.sets).contains { $0.isRecord })
            #expect(model.session.records == records)
        }
        let bench = try #require(model.summary?.exercises.first)
        let titles = bench.sets.map { PastSetsSheet.setTitle($0, in: bench) }
        #expect(titles == ["Calentamiento 1", "Calentamiento 2", "Serie 1", "Serie 2", "Serie 3", "Serie 4"])
    }

    @Test("Sigue respeta la primera serie pendiente del bloque incluso si saltaste la primera")
    func nextSlot() {
        let exercises = ["a", "b", "c"].map { key in
            SessionExercise(exerciseID: key, name: key, sets: [.work(20, reps: 10)], supersetGroup: key == "a" ? nil : 1)
        }
        var session = WorkoutSession(routineName: "Test", exercises: exercises, startedAt: canvasToday)
        #expect(SessionList.nextSlot(in: session, current: ["a"]) == "b")
        session.skipExercise("b")
        #expect(SessionList.nextSlot(in: session, current: ["a"]) == "c")
        session.skipExercise("c")
        #expect(SessionList.nextSlot(in: session, current: ["a"]) == nil)
        #expect(SessionText.keepingUnits("2× 34 kg · 10 reps") == "2× 34 kg · 10 reps")
        #expect(SessionText.keepingUnits("135 lb · 40 s") == "135 lb · 40 s")
    }

    /// La altura de la vista a 358 pt de ancho (390 menos los márgenes) con la letra dada.
    func height<V: View>(_ view: V, typeSize: UIContentSizeCategory) -> CGFloat {
        let size = DynamicTypeSize(typeSize) ?? .large
        let host = UIHostingController(rootView: view.frame(width: 358, alignment: .leading).environment(\.dynamicTypeSize, size))
        host.traitOverrides.preferredContentSizeCategory = typeSize
        return host.sizeThatFits(in: CGSize(width: 358, height: CGFloat.greatestFiniteMagnitude)).height
    }

    @Test("Se lee completa también con letra normal (H2: lo que se escribe se lee completo)")
    func fullWithRegularType() {
        let long = String(repeating: "Rompiste 2 récords: press banca y press inclinado. ", count: 6)
        let shown = height(FinInsight(text: long), typeSize: .large)
        let full = height(Text(long).cenitFont(.body).fixedSize(horizontal: false, vertical: true), typeSize: .large)
        #expect(abs(shown - full) < 1, "Sin límite de líneas")
    }

    @Test("Con letra de accesibilidad se lee completa")
    func noLimitWithAccessibilityType() {
        let long = String(repeating: "Rompiste 2 récords: press banca y press inclinado. ", count: 6)
        let shown = height(FinInsight(text: long), typeSize: .accessibilityExtraLarge)
        let full = height(Text(long).cenitFont(.body).fixedSize(horizontal: false, vertical: true), typeSize: .accessibilityExtraLarge)
        #expect(abs(shown - full) < 1, "Sin límite de líneas")
    }

    @Test("El Fin arma la frase con la plantilla al terminar (y la demo la muestra)")
    func template() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.agregadoFin.prepare(app: app, context: context, today: canvasToday)
        let model = try #require(app.session)
        let text = try #require(model.summaryInsight?.text)
        #expect(text.hasPrefix("Rompiste 2 récords"))
    }

    @Test("La Sesión pasada usa la vez anterior de la misma rutina para la frase")
    func pastSession() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])).filter { $0.endedAt != nil }
        let pushes = workouts.filter { $0.routineKey == Seed.pushKey }
        let last = try #require(pushes.last)
        let previous = try #require(PastSession.previous(of: last, all: workouts))
        #expect(previous.date == pushes.dropLast().last?.startedAt)
        #expect(PastSession.previous(of: try #require(pushes.first), all: workouts) == nil)
    }
}

// MARK: - 3. Subió tu Training Max

@MainActor
@Suite("Agregados · subió tu Training Max")
struct TrainingMaxNoticeTests {
    func update(_ key: String = "bench-press", from previous: Double, to tm: Double, reps: Int, minimum: Int = 5,
                date: Date?) -> TrainingMaxUpdate {
        let rule = ProgressionRule.percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 5, minimumAMRAPReps: minimum)
        return TrainingMaxUpdate(cycle: 1, exerciseKey: key, previous: previous, trainingMax: tm,
                                 reason: ProgressionReason(rule: rule, trigger: .trainingMaxCycle(previous: previous, amrapReps: reps, minimum: minimum),
                                                           input: [], unroundedWeight: tm, equipment: .free),
                                 date: date)
    }

    @Test("Subió: \"subió hoy\" en el color del tipo; otro día de la semana, \"subió esta semana\"; después, nada")
    func rose() throws {
        let up = update(from: 140, to: 145, reps: 9, date: canvasToday)
        let today = try #require(ProgramData.trainingMaxText(up, now: canvasToday.addingTimeInterval(3600)))
        #expect(String(today.characters) == "Training Max 145 kg · subió hoy")
        let bold = today.runs.filter { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true }
            .map { String(today[$0.range].characters) }.joined()
        #expect(bold == "145 kg · subió hoy", "Lo marcado (en el color del tipo) es el Training Max nuevo")
        let saturday = canvasToday.addingTimeInterval(2 * 86_400)
        #expect(ProgramData.trainingMaxText(up, now: saturday).map { String($0.characters) }
            == "Training Max 145 kg · subió esta semana")
        #expect(ProgramData.trainingMaxText(up, now: canvasToday.addingTimeInterval(7 * 86_400)) == nil)
    }

    @Test("Se quedó: \"se queda: la AMRAP pedía X y salieron Y\"")
    func held() {
        let stay = update("squat", from: 130, to: 130, reps: 4, date: canvasToday)
        #expect(ProgramData.trainingMaxText(stay, now: canvasToday).map { String($0.characters) }
            == "Training Max 130 kg · se queda: la AMRAP pedía 5 y salieron 4")
    }

    @Test("En el Fin solo van los que subieron, con su AMRAP y \"140 → 145\"")
    func finRows() throws {
        let rows = FinTrainingMax.rows([update(from: 140, to: 145, reps: 9, date: canvasToday),
                                        update("squat", from: 130, to: 130, reps: 4, date: canvasToday)]) { key in
            key == "bench-press" ? "Press banca" : nil
        }
        let row = try #require(rows.first)
        #expect(rows.count == 1)
        #expect(FinText.trainingMaxDetail(row) == "Press banca · cerraste el ciclo con 9 reps en la AMRAP")
        #expect(FinText.trainingMaxChange(row.update) == "140 → 145")
    }

    @Test("La Sesión pasada encuentra los cambios por la fecha de su fin")
    func pastSession() throws {
        let context = try makeContext()
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>()).first { $0.endedAt != nil })
        let end = try #require(workout.endedAt)
        let enrolled = ProgramStore.start(RetiredPrograms.wendler, context: context, now: workout.startedAt)
        enrolled.trainingMaxLog = [update(from: 140, to: 145, reps: 9, date: end),
                                   update("squat", from: 130, to: 135, reps: 7, date: end.addingTimeInterval(86_400))]
        let found = PastSession.trainingMaxUpdates(of: workout, programs: [enrolled])
        #expect(found.map(\.exerciseKey) == ["bench-press"])
    }

    @Test("Las demos agregado-tm y agregado-tm-programa traen sus datos")
    func demos() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.agregadoTM.prepare(app: app, context: context, today: canvasToday)
        let model = try #require(app.session)
        #expect(model.trainingMaxUpdates.map(\.trainingMax) == [145])
        let other = try makeContext()
        DemoScreen.agregadoTMPrograma.prepare(app: AppModel(clock: FixedClock(now: canvasToday)), context: other, today: canvasToday)
        let enrolled = try #require(ProgramStore.active(in: other))
        #expect(enrolled.trainingMaxLog.map(\.change) == [.hold, .increase])
        #expect(enrolled.trainingMaxLog.compactMap { $0.recency(now: canvasToday, calendar: WeekPlan.calendar) } == [.thisWeek, .today])
    }
}
