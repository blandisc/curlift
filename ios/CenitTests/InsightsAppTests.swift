import Testing
import Foundation
import SwiftData
@testable import CenitCore
import CenitInsights
@testable import Cenit

/// Marca series (saltando descansos) hasta llegar a un ejercicio.
@MainActor
private func advance(_ model: SessionModel, to exerciseID: String, clock: TestClock) {
    var guardCount = 0
    while model.currentExercise?.exerciseID != exerciseID, guardCount < 60 {
        if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
        clock.advance(30)
        guardCount += 1
    }
}

/// Cuatro sesiones más de press banca, cada semana después de hoy: la primera sube (100 × 6) y las otras tres se quedan.
@MainActor
private func stallBench(_ context: ModelContext) throws -> Date {
    let key = "bench-press"
    let bench = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first)
    var last = canvasToday
    for week in 1...4 {
        let date = canvasToday.addingTimeInterval(Double(week) * 7 * 86_400)
        let workout = Workout(startedAt: date, routineName: "Empuje B", routineKey: Seed.pushKey, type: .empuje)
        workout.endedAt = date.addingTimeInterval(3600)
        context.insert(workout)
        for index in 0..<3 {
            let log = SetLog(ref: SetRef(slot: key, index: index), exerciseID: key, kind: .normal, side: .both,
                             performance: SetPerformance(weight: 110, reps: 6), completedAt: date.addingTimeInterval(Double(index) * 180))
            let set = WorkoutSet(order: index, exercise: bench, log: log, target: nil)
            context.insert(set)
            set.workout = workout
        }
        last = date
    }
    try context.save()
    return last.addingTimeInterval(7200)
}

@MainActor
@Suite("Textos de ayuda en la app")
struct InsightsAppTests {
    private func session(_ context: ModelContext, clock: TestClock, writer: (any InsightsProvider)? = nil) throws -> SessionModel {
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        model.insights = Insights(writer: writer, context: .spanish)
        return model
    }

    // MARK: "sube 2 kg"

    @Test("Tocar sube 2 kg: la explicación sale del reason de Progression")
    func explainsTheIncrease() async throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try session(context, clock: clock)
        let input = try #require(model.progressionInsight(for: "incline-db-press"))
        #expect(input.proposal.weight == 34 && input.proposal.delta == 2)
        #expect(model.insights.progressionTemplate(input).text == "Hiciste 3 × 10 con 32 kg: toca subir 2 kg.")
        #expect(await model.insights.progression(input).source == .template)
        // Lo que cambia sale de lo marcado en la pista, y el renglón entero abre por qué.
        let info = try #require(model.info["incline-db-press"])
        #expect(SessionText.change(in: SessionText.hint(info)) == "Sube 2 kg")
        #expect(SessionText.trend(info) == .up)
        #expect(SessionText.lastDone(info)?.contains("32") == true)
        #expect(SessionText.trend(info, draft: (32, 10)) == .same)
        #expect(SessionText.trend(info, draft: (30, 10)) == .down)
        #expect(SessionText.trend(info, draft: (32, 11)) == .up)
        #expect(SessionText.lastDone(nil) == nil)
        // La hoja dibuja la subida: de tus últimas sesiones a lo que toca hoy.
        let climb = try #require(Climb(model: model, slot: "incline-db-press"))
        #expect(climb.steps.count <= Climb.past + 1)
        #expect(climb.steps.suffix(2).map(\.value) == [32, 34])
        #expect(climb.heights.last == 1)
        // Si el peso no cambia, sube en reps.
        let reps = Climb(done: [], last: SetPerformance(weight: 20, reps: 9), today: SetPerformance(weight: 20, reps: 10),
                         bodyweight: false, trend: .up)
        #expect(reps.steps.map(\.value) == [9, 10])
        // Al deslizar se leen las series de ese día; hoy no tiene, porque aún no pasa.
        let same = Climb(done: [(canvasToday, [SetPerformance(weight: 30, reps: 10), SetPerformance(weight: 30, reps: 8)])],
                         last: SetPerformance(weight: 30, reps: 10), today: SetPerformance(weight: 32, reps: 10), bodyweight: false, trend: .up)
        let detail = try #require(same.steps.first?.detail)
        #expect(detail.contains("30") && detail.contains("10") && detail.contains("8"))
        #expect(same.steps.last?.detail == nil)
        #expect(SessionDestination.why(slot: "incline-db-press").id == "why-incline-db-press")
    }

    @Test("«Sube 2 kg» abre su estudio, y lo que ningún estudio fija se dice aparte")
    func theIncreaseOpensItsStudy() throws {
        let model = try session(try makeContext(), clock: TestClock(canvasToday))
        let input = try #require(model.progressionInsight(for: "incline-db-press"))
        let evidence = try #require(ProgressionEvidence(input.proposal, isBodyweight: false))
        #expect(evidence.claim?.sources.map(\.pubMedID) == ["19204579"])
        #expect(evidence.claim?.sources.first?.url?.host() == "pubmed.ncbi.nlm.nih.gov")
        // De 32 a 34 es 6 %: cabe en lo que sugería la guía.
        #expect(ProgressionEvidence.step(input.proposal, isBodyweight: false) == 0.06)
        #expect(!evidence.ownRule.contains("%"))

        func proposal(_ change: ProgressionChange, _ trigger: ProgressionTrigger, from: Double, to: Double, bar: Double? = nil) -> ProgressionProposal {
            let equipment: LoadEquipment = bar.map { .barbell(bar: $0, plates: []) } ?? .free
            return ProgressionProposal(change: change, previousWeight: from, weight: to, reps: 8,
                                       reason: ProgressionReason(rule: .doubleProgression(minReps: 8, maxReps: 12, increment: 2), trigger: trigger,
                                                                 input: [], unroundedWeight: to, equipment: equipment))
        }
        // De 8 a 10 es 25 %: se dice. Con barra cuenta la barra, y sobre tu peso no se calcula.
        let big = proposal(.increase, .topOfRangeReached(maxReps: 12), from: 8, to: 10)
        #expect(ProgressionEvidence.step(big, isBodyweight: false) == 0.25)
        #expect(try #require(ProgressionEvidence(big, isBodyweight: false)).ownRule.contains("25"))
        #expect(ProgressionEvidence.step(big, isBodyweight: true) == nil)
        #expect(ProgressionEvidence.step(proposal(.increase, .topOfRangeReached(maxReps: 12), from: 30, to: 32.5, bar: 20), isBodyweight: false) == 0.05)
        // Sumar reps y volver de una pausa tienen el suyo; bajar no tiene, y no se inventa.
        let more = ProgressionEvidence(proposal(.addReps, .belowTopOfRange(lowestReps: 9, maxReps: 12), from: 20, to: 20), isBodyweight: false)
        #expect(more?.claim?.sources.map(\.pubMedID) == ["36199287"])
        let back = ProgressionEvidence(proposal(.decrease, .comeback(days: 40, fraction: 0.08), from: 50, to: 45), isBodyweight: false)
        #expect(back?.claim?.sources.map(\.pubMedID) == ["39364857"])
        let down = ProgressionEvidence(proposal(.decrease, .fellShort(missingReps: 2), from: 50, to: 47.5), isBodyweight: false)
        #expect(down != nil && down?.claim == nil)
        #expect(ProgressionEvidence(proposal(.hold, .noEffortData, from: 50, to: 50), isBodyweight: false) == nil)
    }

    @Test("Con el modelo: su texto, si respeta los números; nunca cambia el peso de la sesión")
    func modelExplainsButDoesNotDecide() async throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let honest = ScriptedInsights(progression: "La vez pasada completaste 3 × 10 con 32 kg, así que hoy subes 2 kg y vas con 34 kg.")
        let model = try session(context, clock: clock, writer: honest)
        let input = try #require(model.progressionInsight(for: "incline-db-press"))
        let text = await model.insights.progression(input)
        #expect(text.source == .scripted)
        let liar = try session(try makeContext(), clock: TestClock(canvasToday),
                               writer: ScriptedInsights(progression: "Hoy toca 40 kg en el press inclinado."))
        let lied = await liar.insights.progression(try #require(liar.progressionInsight(for: "incline-db-press")))
        #expect(lied.source == .template)
        // El peso de la placa sale de Progression, no del texto.
        advance(liar, to: "incline-db-press", clock: clock)
        #expect(liar.draftWeight == 34)
    }

    @Test("La primera vez no hay nada que explicar")
    func firstTimeHasNoWhy() throws {
        let context = try makeContext()
        let model = try session(context, clock: TestClock(canvasToday))
        let machine = try #require(model.alternatives(for: "incline-db-press", reason: .busy).first)
        let slot = try #require(model.replace("incline-db-press", with: machine, scope: .today, reason: .busy))
        if model.info[machine.key]?.lastTime == nil { #expect(model.progressionInsight(for: slot) == nil) }
    }

    // MARK: Notas rápidas

    @Test("Notas rápidas según la serie: las de siempre al empezar y lo que pasó después")
    func quickNotesFollowTheSet() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = try session(context, clock: clock)
        let before = model.notesInsight(for: "incline-db-press")
        #expect(before.lastSet == nil)
        #expect(before.kind == .dumbbells && before.joint == .shoulder)
        #expect(model.insights.quickNotesTemplate(before) == ["Me molestó el hombro", "No estaba mi par de mancuernas", "La máquina estaba ocupada"])
        advance(model, to: "incline-db-press", clock: clock)
        if model.isResting { model.endRest(ready: false) }
        model.setReps(8)
        model.primaryAction()
        let after = model.notesInsight(for: "incline-db-press")
        #expect(after.lastSet?.reps == 8 && after.lastSet?.targetReps == 10)
        #expect(model.insights.quickNotesTemplate(after).first == "Me faltaron reps")
    }

    // MARK: Reemplazar

    @Test("Sustitutos con el modelo: solo de la biblioteca y con el peso de Substitute.suggest")
    func alternativesFromTheLibraryOnly() async throws {
        let context = try makeContext()
        let writer = ScriptedInsights(alternatives: ["press-inventado", "incline-barbell-press", "incline-machine-press"])
        let model = try session(context, clock: TestClock(canvasToday), writer: writer)
        let deterministic = model.alternatives(for: "incline-db-press", reason: .busy)
        let refined = try #require(await model.refinedAlternatives(for: "incline-db-press", reason: .busy))
        #expect(refined.map(\.key).prefix(2) == ["incline-barbell-press", "incline-machine-press"])
        let library = Set(model.catalog().map(\.key))
        #expect(refined.allSatisfy { library.contains($0.key) })
        #expect(!refined.contains { $0.key == "incline-db-press" })
        // El mismo peso que la lista determinista: lo decide Substitute.suggest, no el modelo.
        for alternative in refined {
            if let same = deterministic.first(where: { $0.key == alternative.key }) { #expect(same.suggestion == alternative.suggestion) }
        }
        // Desde el 10 dic se anotan solo los discos. De 34 × 1.85 = 62.9 kg se restan 20 de barra y se redondea a 42.5.
        let barbell = try #require(refined.first { $0.key == "incline-barbell-press" })
        #expect(barbell.suggestion.source == .curatedRatio(ratio: 1.85))
        #expect(barbell.suggestion.weight == 42.5)
        // Sin modelo: nada que refinar (se queda la lista determinista).
        let plain = try session(try makeContext(), clock: TestClock(canvasToday))
        #expect(await plain.refinedAlternatives(for: "incline-db-press", reason: .busy) == nil)
    }

    // MARK: Fin

    @Test("La frase del Fin: la plantilla al terminar y el modelo después")
    func workoutSummaryInsight() async throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let writer = ScriptedInsights(summary: "Buen trabajo con Empuje B.")
        writer.delay = .milliseconds(30)
        let model = try session(context, clock: clock, writer: writer)
        advance(model, to: "lateral-raise", clock: clock)
        model.finish()
        // Press banca y press inclinado ya rompieron récord: la plantilla lo dice al instante.
        #expect(model.summaryInsight == InsightText("Rompiste 2 récords: press banca y press inclinado. Hiciste 7 de 19 series.",
                                                    source: .template))
        await model.insightTask?.value
        #expect(model.summaryInsight == InsightText("Buen trabajo con Empuje B.", source: .scripted))
        let summary = try #require(model.summary)
        let phrase = WorkoutMessage.comparison(model.summaryComparison, previous: model.previousVolume, current: summary.volume)
        let shared = WorkoutMessage(summary, comparison: phrase).text
        #expect(!shared.contains("Buen trabajo con Empuje B."))
        #expect(shared.hasSuffix("Hecho con Curlift"))
    }

    // MARK: Estancamiento

    @Test("Progreso y la Ficha: la sugerencia cuando una marca lleva 3 sesiones sin subir")
    func stagnationInProgresoAndFicha() async throws {
        let context = try makeContext()
        let before = ProgresoData(now: canvasToday, period: .threeMonths, workouts: try context.fetch(FetchDescriptor<Workout>()), goal: 10)
        let now = try stallBench(context)
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let data = ProgresoData(now: now, period: .threeMonths, workouts: workouts, goal: 10)
        let input = try #require(data.stagnation)
        #expect(input.exercise == "Press banca")
        #expect(input.stagnation.sessions == 3)
        #expect(input.stagnation.best == SetPerformance(weight: 110, reps: 6))
        #expect(before.stagnation?.exercise != "Press banca" || before.stagnation == nil)
        let insights = Insights(writer: nil, context: .spanish)
        #expect(insights.stagnationTemplate(input).text
            == "Press banca lleva 3 sesiones sin pasar de 110 × 6. Prueba una semana un poco más ligera o cambia de variante.")
        let key = "bench-press"
        let bench = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == key })).first)
        let ficha = FichaData(exercise: bench, workouts: workouts, now: now)
        #expect(ficha.stagnation?.stagnation.sessions == 3)
        // Seis semanas después ya no cuenta: se dejó de hacer.
        let later = ProgresoData(now: now.addingTimeInterval(60 * 86_400), period: .year, workouts: workouts, goal: 10)
        #expect(later.stagnation == nil)
    }

    // MARK: Inglés

    @Test("Las claves nuevas tienen inglés")
    func newKeysHaveEnglish() throws {
        let path = try #require(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let english = try #require(Bundle(path: path))
        #expect(english.localizedString(forKey: "Entendido", value: "∅", table: nil) == "Got it")
        #expect(english.localizedString(forKey: "Por qué", value: "∅", table: nil) == "Why")
    }
}

/// Foundation Models de verdad, en el simulador con la categoría siri de simslim o en un iPhone.
@MainActor
@Suite("Foundation Models de verdad", .serialized)
struct InsightsFoundationModelsTests {
    private func real(_ context: InsightContext) -> Insights {
        Insights(writer: FoundationModelsInsights(), context: context)
    }

    /// Dice qué texto salió de la plantilla porque el modelo no contestó.
    private func missing(_ text: InsightText, _ what: String) -> [String] {
        print("Foundation Models (\(what)):", text.text, "[\(text.source.rawValue)]")
        return text.source == .template ? [what] : []
    }

    @Test(.enabled(if: FoundationModelsInsights.isAvailable), .timeLimit(.minutes(3)))
    func explainsSummarizesAndSuggestsOnDevice() async throws {
        var templates: [String] = []
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
        let input = try #require(model.progressionInsight(for: "incline-db-press"))
        // Lo que dice el modelo antes de la revisión (diagnóstico).
        let raw = FoundationModelsInsights()
        let said = await raw.progression(input, context: .spanish)
        print("Foundation Models (crudo):", said ?? "nil", "· error:", await raw.lastError ?? "ninguno")
        for language in [InsightContext.spanish, .english] {
            let insights = real(language)
            insights.prewarm([.progression])
            let why = await insights.progression(input)
            templates += missing(why, "por qué, \(language.language.rawValue)")
            // El modelo nunca cambia el peso: cualquier número del texto está en los datos.
            #expect(input.proposal.weight == 34)

            model.insights = insights
            let notes = await insights.quickNotes(model.notesInsight(for: "incline-db-press"))
            print("Foundation Models (notas, \(language.language.rawValue)):", notes)
            #expect(notes.count == 3)

            let alternatives = await model.refinedAlternatives(for: "incline-db-press", reason: .discomfort) ?? []
            print("Foundation Models (sustitutos, \(language.language.rawValue)):", alternatives.map(\.name))
            let library = Set(model.catalog().map(\.key))
            #expect(alternatives.allSatisfy { library.contains($0.key) })
        }
        let stalled = StagnationInsightInput(
            exercise: "Press banca",
            stagnation: try #require(StagnationRule.detect([100, 100, 100, 100].enumerated().map { index, weight in
                ExerciseSessionLog(date: canvasToday.addingTimeInterval(Double(index) * 7 * 86_400),
                                   sets: [EffortSet(weight: weight, reps: 6), EffortSet(weight: weight, reps: 6)])
            })))
        templates += missing(await real(.spanish).stagnation(stalled), "estancamiento")

        advance(model, to: "lateral-raise", clock: clock)
        model.insights = real(.spanish)
        model.finish()
        await model.insightTask?.value
        templates += missing(try #require(model.summaryInsight), "Fin")
        // El simulador no trae el modelo: lo que escribe no se revisó aquí (lo demás de la prueba, sí). En un iPhone es falla.
        guard !templates.isEmpty else { return }
        #if targetEnvironment(simulator)
        try Test.cancel("No revisada: este simulador no trae el modelo de Apple Intelligence. Se revisa en un iPhone.")
        #else
        Issue.record("El modelo no contestó: \(templates.joined(separator: ", "))")
        #endif
    }
}
