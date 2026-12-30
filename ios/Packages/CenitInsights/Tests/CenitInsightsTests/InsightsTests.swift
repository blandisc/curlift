import Foundation
import Testing
@testable import CenitCore
@testable import CenitInsights

private let es = InsightContext.spanish
private let en = InsightContext.english
private let day = Date(timeIntervalSince1970: 1_792_670_460)

private func proposal(_ change: ProgressionChange, from previous: Double, to weight: Double, reps: Int,
                      _ trigger: ProgressionTrigger, input: [SetPerformance] = [], rule: ProgressionRule? = nil,
                      week: ProgramWeekKind? = nil) -> ProgressionProposal {
    ProgressionProposal(change: change, previousWeight: previous, weight: weight, reps: reps,
                        reason: ProgressionReason(rule: rule, trigger: trigger, input: input, unroundedWeight: weight,
                                                  equipment: .free, weekKind: week))
}

/// Press inclinado del diseño: la vez pasada 3 × 10 con 32, sube 2 kg.
private let incline = ProgressionInsightInput(
    exercise: "Press inclinado", lastTime: SetPerformance(weight: 32, reps: 10),
    proposal: proposal(.increase, from: 32, to: 34, reps: 10, .allSetsHitTarget(reps: 10),
                       input: Array(repeating: SetPerformance(weight: 32, reps: 10), count: 3),
                       rule: .linear(increment: 2)))

/// Todos los disparadores con su cambio, para revisar que cada uno tenga texto en los dos idiomas.
private let allProgressions: [ProgressionInsightInput] = {
    let sets = Array(repeating: SetPerformance(weight: 100, reps: 6), count: 3)
    let cases: [ProgressionProposal] = [
        proposal(.increase, from: 100, to: 102.5, reps: 6, .allSetsHitTarget(reps: 6), input: sets),
        proposal(.increase, from: 100, to: 102.5, reps: 6, .allSetsHitTarget(reps: 6)),
        proposal(.increase, from: 30, to: 32, reps: 8, .topOfRangeReached(maxReps: 12), input: sets),
        proposal(.increase, from: 80, to: 85, reps: 5, .percentOfTrainingMax(trainingMax: 100, percent: 0.85, weekInCycle: 1, estimated: true)),
        proposal(.increase, from: 80, to: 85, reps: 5, .reserveTable(oneRepMax: 110, reps: 5, targetRIR: 2, percent: 0.8, loggedRIR: 3.5), input: sets),
        proposal(.increase, from: 10, to: 12.5, reps: 8, .reserveStep(loggedRIR: 3, targetRIR: 2), input: sets),
        proposal(.increase, from: 10, to: 12.5, reps: 8, .noHistory),
        proposal(.hold, from: 100, to: 100, reps: 6, .missedTarget(consecutiveMisses: 1), input: sets),
        proposal(.hold, from: 100, to: 100, reps: 6, .missedTarget(consecutiveMisses: 2), input: sets),
        proposal(.hold, from: 50, to: 50, reps: 10, .equipmentLimit),
        proposal(.hold, from: 50, to: 50, reps: 10, .noEffortData),
        proposal(.hold, from: 80, to: 80, reps: 5, .reserveTable(oneRepMax: 100, reps: 5, targetRIR: 2, percent: 0.8, loggedRIR: 2)),
        proposal(.hold, from: 80, to: 80, reps: 5, .reserveStep(loggedRIR: 2, targetRIR: 2)),
        proposal(.hold, from: 80, to: 80, reps: 5, .effortAsExpected(expectedRPE: 8, loggedRPE: 8)),
        proposal(.hold, from: 80, to: 80, reps: 5, .effortAboveExpected(expectedRPE: 8, loggedRPE: 9)),
        proposal(.hold, from: 80, to: 80, reps: 5, .noHistory),
        proposal(.hold, from: 80, to: 80, reps: 5, .trainingMaxCycle(previous: 100, amrapReps: 3, minimum: 1)),
        proposal(.decrease, from: 100, to: 90, reps: 6, .deloadAfterMisses(consecutiveMisses: 3, fraction: 0.1)),
        proposal(.decrease, from: 100, to: 95, reps: 6, .effortAboveExpected(expectedRPE: 8, loggedRPE: 10)),
        proposal(.decrease, from: 100, to: 95, reps: 6, .reserveStep(loggedRIR: 0, targetRIR: 2)),
        proposal(.decrease, from: 100, to: 95, reps: 6, .noHistory),
        proposal(.addReps, from: 30, to: 30, reps: 9, .belowTopOfRange(lowestReps: 8, maxReps: 12)),
        proposal(.addReps, from: 30, to: 30, reps: 9, .noHistory),
        proposal(.addReps, from: 12, to: 12, reps: 9, .notReady(weight: 14), input: sets),
        proposal(.hold, from: 100, to: 100, reps: 6, .notReady(weight: 102.5), input: sets),
        proposal(.hold, from: 100, to: 100, reps: 6, .confirmBeforeRetry(weight: 102.5), input: sets),
        proposal(.decrease, from: 100, to: 97.5, reps: 6, .fellShort(missingReps: 2), input: sets),
        proposal(.decrease, from: 100, to: 92.5, reps: 6, .comeback(days: 38, fraction: 0.075), input: sets),
        proposal(.hold, from: 80, to: 80, reps: 5, .reserveTable(oneRepMax: 100, reps: 5, targetRIR: 2, percent: 0.8, loggedRIR: 1)),
        proposal(.hold, from: 30, to: 30, reps: 9, .belowTopOfRange(lowestReps: 9, maxReps: 12)),
        proposal(.hold, from: 60, to: 60, reps: 5, .missedTarget(consecutiveMisses: 1), week: .deload),
        proposal(.hold, from: 60, to: 60, reps: 5, .missedTarget(consecutiveMisses: 1), week: .test),
    ]
    return cases.map { ProgressionInsightInput(exercise: "Press banca", lastTime: SetPerformance(weight: $0.previousWeight, reps: 6), proposal: $0) }
}()

private func summary(records: [RecordHighlight] = [], endedEarly: Bool = false, volume: Double = 8400) -> WorkoutSummary {
    WorkoutSummary(routineName: "Empuje B", startedAt: day, endedAt: day.addingTimeInterval(3360), duration: 3360,
                   workingSetsDone: endedEarly ? 14 : 19, workingSetsPlanned: 19, volume: volume, records: [], highlights: records,
                   exercises: [], endedEarly: endedEarly, countsAsCompleted: true, effort: nil, health: nil)
}

private let bench = RecordHighlight(exerciseID: "bench", name: "Press banca", kinds: [.heaviestWeight],
                                    performance: SetPerformance(weight: 100, reps: 6), previous: SetPerformance(weight: 97.5, reps: 6))
private let inclineRecord = RecordHighlight(exerciseID: "incline", name: "Press inclinado", kinds: [.heaviestWeight],
                                            performance: SetPerformance(weight: 34, reps: 10), previous: SetPerformance(weight: 32, reps: 10))

private let stalled = StagnationInsightInput(
    exercise: "press banca",
    stagnation: Stagnation(sessions: 3, lastImprovement: day, best: SetPerformance(weight: 100, reps: 6), oneRepMax: 120,
                           lastTop: SetPerformance(weight: 100, reps: 5)))

private let replace = AlternativesInsightInput(
    original: "Press inclinado", originalKind: .dumbbells, reason: .busy,
    candidates: [AlternativeCandidate(key: "incline-machine", name: "Press inclinado en máquina", kind: .machine, sessions: 4),
                 AlternativeCandidate(key: "incline-bar", name: "Press inclinado con barra", kind: .barbell, sessions: 2),
                 AlternativeCandidate(key: "cable-fly", name: "Aperturas en polea", kind: .cable),
                 AlternativeCandidate(key: "pushup", name: "Lagartijas", kind: .bodyweight)])

@Suite("Plantillas en español e inglés")
struct TemplateTests {
    let templates = TemplateInsights()

    @Test("Explicar una subida: el ejemplo del traspaso")
    func explainsIncrease() {
        #expect(templates.progressionText(incline, context: es) == "Hiciste 3 × 10 con 32 kg: toca subir 2 kg.")
        #expect(templates.progressionText(incline, context: en) == "You did 3 × 10 at 32 kg: time to add 2 kg.")
    }

    @Test("En libras dice libras")
    func pounds() {
        let lb = InsightContext(locale: Locale(identifier: "en_US"), unit: .pounds)
        let input = ProgressionInsightInput(exercise: "Bench", lastTime: nil,
                                            proposal: proposal(.increase, from: 61.23496995, to: 63.5029318, reps: 5,
                                                               .allSetsHitTarget(reps: 5),
                                                               input: [SetPerformance(weight: 61.23496995, reps: 5)]))
        #expect(templates.progressionText(input, context: lb) == "You did 1 × 5 at 135 lb: time to add 5 lb.")
    }

    @Test("Cada disparador tiene texto en los dos idiomas, distinto y sin huecos")
    func everyTriggerInBothLanguages() {
        for input in allProgressions {
            let spanish = templates.progressionText(input, context: es)
            let english = templates.progressionText(input, context: en)
            #expect(!spanish.isEmpty && !english.isEmpty)
            #expect(spanish != english, "\(input.proposal.reason.trigger)")
            #expect(spanish.hasSuffix(".") && english.hasSuffix("."))
            #expect(!spanish.contains("  ") && !english.contains("  "))
        }
        let deload = allProgressions[allProgressions.count - 2]
        #expect(templates.progressionText(deload, context: es).hasPrefix("Semana de descarga."))
        #expect(templates.progressionText(deload, context: en).hasPrefix("Deload week."))
    }

    @Test("Mantener y doble progresión")
    func holdAndAddReps() {
        let hold = allProgressions[8]
        #expect(templates.progressionText(hold, context: es)
            == "Van 2 sesiones sin completar las series de 6 con 100 kg: repite el peso hasta lograrlo.")
        let reps = allProgressions[21]
        #expect(templates.progressionText(reps, context: en)
            == "Your weakest set was 8 reps: at 30 kg aim for 9; once every set hits 12, add weight.")
    }

    @Test("El resumen del Fin: récords y la vez pasada")
    func workoutSummaries() {
        let previous = PreviousWorkout(date: day.addingTimeInterval(-7 * 86_400), duration: 3300, workingSetsDone: 19, volume: 7900)
        let two = WorkoutInsightInput(summary: summary(records: [bench, inclineRecord]), previous: previous)
        #expect(templates.workoutSummaryText(two, context: es)
            == "Rompiste 2 récords: press banca y press inclinado. Levantaste 6% más que la vez pasada.")
        #expect(templates.workoutSummaryText(two, context: en)
            == "You set 2 records: press banca and press inclinado. You lifted 6% more than last time.")
        let one = WorkoutInsightInput(summary: summary(records: [bench]))
        #expect(templates.workoutSummaryText(one, context: es) == "Récord en press banca: 100 × 6. Levantaste 8.4 t en total.")
        let early = WorkoutInsightInput(summary: summary(endedEarly: true), previous: previous)
        #expect(templates.workoutSummaryText(early, context: es).hasPrefix("Hiciste 14 de 19 series: lo hecho cuenta."))
        #expect(templates.workoutSummaryText(early, context: en).hasPrefix("You did 14 of 19 sets: what you did counts."))
        let same = WorkoutInsightInput(summary: summary(volume: 7950), previous: previous)
        #expect(templates.workoutSummaryText(same, context: en) == "You did all 19 sets in 56 min. You lifted the same as last time: 8.0 t.")
        let less = WorkoutInsightInput(summary: summary(volume: 7000), previous: previous)
        #expect(templates.workoutSummaryText(less, context: es) == "Hiciste las 19 series en 56 min. Levantaste 11% menos que la vez pasada.")
    }

    @Test("La sugerencia del estancamiento")
    func stagnation() {
        #expect(templates.stagnationText(stalled, context: es)
            == "Press banca lleva 3 sesiones sin pasar de 100 × 6. Prueba una semana un poco más ligera o cambia de variante.")
        #expect(templates.stagnationText(stalled, context: en)
            == "Press banca hasn't gone past 100 × 6 in 3 sessions. Try a slightly lighter week or switch variations.")
    }

    @Test("Notas rápidas según lo que pasó en la serie")
    func quickNotes() {
        // Sin datos: las tres de siempre (las del diseño).
        let none = NotesInsightInput(exercise: "Press banca")
        #expect(templates.quickNotesList(none, context: es) == ["Me molestó el hombro", "La máquina estaba ocupada", "Muy fácil, subir la próxima"])
        #expect(templates.quickNotesList(none, context: en) == ["My shoulder bothered me", "The machine was taken", "Too easy, go up next time"])
        let short = NotesInsightInput(exercise: "Sentadilla", kind: .barbell, joint: .knee,
                                      lastSet: NoteSetFacts(weight: 110, reps: 4, targetReps: 5, rpe: 9))
        #expect(templates.quickNotesList(short, context: es) == ["Me faltaron reps", "Me molestó la rodilla", "El rack estaba ocupado"])
        #expect(templates.quickNotesList(short, context: en) == ["Came up short on reps", "My knee bothered me", "The rack was taken"])
        let easy = NotesInsightInput(exercise: "Jalón", kind: .cable, lastSet: NoteSetFacts(weight: 50, reps: 12, targetReps: 10))
        #expect(templates.quickNotesList(easy, context: es) == ["Muy fácil, subir la próxima", "La polea estaba ocupada", "Me molestó el hombro"])
        let limit = NotesInsightInput(exercise: "Remo", kind: .machine, lastSet: NoteSetFacts(weight: 60, reps: 10, targetReps: 10, rpe: 10))
        #expect(templates.quickNotesList(limit, context: en).first == "Hit my limit")
        // Sin repetir: "La máquina estaba ocupada" no sale dos veces.
        #expect(Set(templates.quickNotesList(limit, context: es)).count == 3)
    }

    @Test("Sustitutos: el orden determinista")
    func alternatives() {
        #expect(templates.alternativeKeys(replace) == ["incline-machine", "incline-bar", "cable-fly"])
    }

    @Test("Los datos que ve el modelo, en los dos idiomas")
    func factsInBothLanguages() {
        for (spanish, english) in [(InsightFacts.progression(incline, es), InsightFacts.progression(incline, en)),
                                   (InsightFacts.workoutSummary(WorkoutInsightInput(summary: summary(records: [bench])), es),
                                    InsightFacts.workoutSummary(WorkoutInsightInput(summary: summary(records: [bench])), en)),
                                   (InsightFacts.stagnation(stalled, es), InsightFacts.stagnation(stalled, en)),
                                   (InsightFacts.alternatives(replace, es), InsightFacts.alternatives(replace, en)),
                                   (InsightFacts.notes(NotesInsightInput(exercise: "Remo"), es), InsightFacts.notes(NotesInsightInput(exercise: "Remo"), en))] {
            #expect(spanish.count == english.count)
            #expect(spanish != english)
        }
        for kind in InsightKind.allCases {
            #expect(InsightInstructions.text(kind, .es) != InsightInstructions.text(kind, .en))
            #expect(InsightInstructions.text(kind, .es).contains("español"))
            #expect(InsightInstructions.text(kind, .en).contains("English"))
        }
        #expect(InsightLanguage(locale: Locale(identifier: "en_GB")) == .en)
        #expect(InsightLanguage(locale: Locale(identifier: "es_ES")) == .es)
        #expect(InsightLanguage(locale: Locale(identifier: "fr_FR")) == .es)
    }

    @Test("Cómo sube: la frase de cada regla, en los dos idiomas, como el canvas")
    func ruleExplanations() {
        let t = TemplateInsights()
        let double = RuleInsightInput(rule: .doubleProgression(minReps: 8, maxReps: 10, increment: 2), equipment: .dumbbells, step: 2)
        #expect(t.ruleText(double, context: es) == "Cuando hagas 10 en todas las series y te sobren reps, sube 2 kg y vuelve a 8. Con mancuernas de 2 en 2.")
        #expect(t.ruleText(double, context: en) == "When you hit 10 on every set with reps to spare, add 2 kg and go back to 8. With dumbbells, 2 at a time.")
        let rules: [ProgressionRule?] = [nil, .linear(increment: 2.5), .doubleProgression(minReps: 8, maxReps: 12, increment: 2.5),
                                         .percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 2.5),
                                         .reserve(reps: 8, targetRIR: 2, increment: 2.5)]
        for rule in rules {
            let input = RuleInsightInput(rule: rule, equipment: .barbell, step: 2.5, trainingMax: 100)
            let spanish = t.ruleText(input, context: es), english = t.ruleText(input, context: en)
            #expect(!spanish.isEmpty && !english.isEmpty && spanish != english)
        }
        let tm = t.ruleText(RuleInsightInput(rule: .percentOfTrainingMax(weeks: PercentWeek.wendler, cycleIncrement: 2.5), trainingMax: 100),
                            context: es)
        #expect(tm.contains("100") && tm.contains("85") && tm.contains("90") && tm.contains("95") && tm.contains("descarga"))
        // Sin regla no se habla del equipo.
        #expect(!t.ruleText(RuleInsightInput(rule: nil, equipment: .barbell, step: 2.5), context: es).contains("barra"))
    }
}

@MainActor
@Suite("Insights: el modelo ayuda, no decide")
struct InsightsFacadeTests {
    @Test("Sin modelo: la plantilla, al instante y sin caché")
    func templateOnly() async {
        let insights = Insights(writer: nil, context: es)
        let text = await insights.progression(incline)
        #expect(text == InsightText("Hiciste 3 × 10 con 32 kg: toca subir 2 kg.", source: .template))
        #expect(insights.writerCalls == 0)
    }

    @Test("El texto del modelo reemplaza la plantilla si respeta los números")
    func modelText() async {
        let writer = ScriptedInsights(progression: "Las 3 series de 10 con 32 kg salieron completas, así que hoy subes 2 kg: 34 kg.")
        let insights = Insights(writer: writer, context: es)
        #expect(insights.progressionTemplate(incline).source == .template)
        let text = await insights.progression(incline)
        #expect(text.source == .scripted)
        #expect(text.text.hasPrefix("Las 3 series"))
    }

    @Test("El modelo no cambia pesos: un número que no está en los datos se descarta")
    func modelCannotChangeWeights() async {
        let writer = ScriptedInsights(progression: "Hoy sube 3 kg, a 35 kg.", summary: "Levantaste 9.9 t, récord absoluto.",
                                      stagnation: "Baja a 80 kg la próxima.")
        let insights = Insights(writer: writer, context: es)
        #expect(await insights.progression(incline).source == .template)
        #expect(await insights.workoutSummary(WorkoutInsightInput(summary: summary())).source == .template)
        #expect(await insights.stagnation(stalled).source == .template)
        // El peso lo decidió CenitCore y la entrada no cambia: la propuesta sigue en 34.
        #expect(incline.proposal.weight == 34)
    }

    @Test("Un texto vacío o demasiado largo cae a la plantilla")
    func emptyOrLong() async {
        let insights = Insights(writer: ScriptedInsights(progression: "   ", stagnation: String(repeating: "a", count: 400)), context: en)
        #expect(await insights.progression(incline).text == "You did 3 × 10 at 32 kg: time to add 2 kg.")
        #expect(await insights.stagnation(stalled).source == .template)
    }

    @Test("Un modelo que falla (nil) deja la plantilla")
    func failingModel() async {
        let insights = Insights(writer: ScriptedInsights(), context: en)
        #expect(await insights.workoutSummary(WorkoutInsightInput(summary: summary(records: [bench]))).text
            == "New record on press banca: 100 × 6. You lifted 8.4 t in total.")
    }

    @Test("Caché por entrada: la segunda vez no llama al modelo; dos a la vez comparten la llamada")
    func cache() async {
        let writer = ScriptedInsights(progression: "Subes 2 kg porque hiciste 3 × 10 con 32 kg.")
        writer.delay = .milliseconds(50)
        let insights = Insights(writer: writer, context: es)
        async let a = insights.progression(incline)
        async let b = insights.progression(incline)
        let (first, second) = await (a, b)
        #expect(first == second)
        #expect(writer.calls == [.progression])
        _ = await insights.progression(incline)
        #expect(writer.calls == [.progression])
        #expect(insights.cachedProgression(incline) == first)
        // Otra entrada u otro idioma: otra llamada.
        insights.context = en
        _ = await insights.progression(incline)
        #expect(writer.calls == [.progression, .progression])
        #expect(insights.writerCalls == 2)
        insights.clearCache()
        #expect(insights.cachedProgression(incline) == nil)
    }

    @Test("Sustitutos: solo de la biblioteca, sin repetir, completados con el orden determinista")
    func alternativesOnlyFromLibrary() async {
        let writer = ScriptedInsights(alternatives: ["sentadilla-inventada", "cable-fly", "cable-fly", "pushup"])
        let insights = Insights(writer: writer, context: es)
        let keys = await insights.alternatives(replace)
        #expect(keys == ["cable-fly", "pushup", "incline-machine"])
        #expect(keys.allSatisfy { key in replace.candidates.contains { $0.key == key } })
        // Todo inventado: el orden determinista.
        let invented = Insights(writer: ScriptedInsights(alternatives: ["remo-imaginario"]), context: es)
        #expect(await invented.alternatives(replace) == ["incline-machine", "incline-bar", "cable-fly"])
    }

    @Test("Notas: cortas, sin números inventados y completadas con la plantilla")
    func notes() async {
        let input = NotesInsightInput(exercise: "Sentadilla", kind: .barbell, lastSet: NoteSetFacts(weight: 110, reps: 4, targetReps: 5))
        let writer = ScriptedInsights(notes: ["Me faltó una rep.", "Subir a 120 kg", "Una nota larguísima que no cabe en la fila de la hoja de notas"])
        let insights = Insights(writer: writer, context: es)
        #expect(await insights.quickNotes(input) == ["Me faltó una rep", "Me faltaron reps", "El rack estaba ocupado"])
    }

    @Test("Pre-calentar llega a quien redacta")
    func prewarm() async {
        let writer = ScriptedInsights()
        let insights = Insights(writer: writer, context: es)
        insights.prewarm([.progression, .quickNotes])
        for _ in 0..<100 where writer.prewarmed.count < 2 { try? await Task.sleep(for: .milliseconds(10)) }
        #expect(writer.prewarmed == [.progression, .quickNotes])
    }

    @Test("La revisión reconoce los números con coma o punto y con signo")
    func numberGuard() {
        #expect(InsightGuard.numbers(in: "Sube 2,5 kg a 97.5 kg (+10).") == ["2.5", "97.5", "10"])
        #expect(InsightGuard.sentence("Pasas a 97,5 kg.", allowedFrom: ["97.5 kg"]) == "Pasas a 97,5 kg.")
        #expect(InsightGuard.sentence("Pasas a 98 kg.", allowedFrom: ["97.5 kg"]) == nil)
        #expect(InsightGuard.sentence("“Bien hecho.”", allowedFrom: []) == "Bien hecho.")
    }
}

/// El modelo de verdad en la Mac (`swift test`) o en el simulador: si el servicio no está, queda como no revisada.
@MainActor
@Suite("Foundation Models de verdad (paquete)", .serialized)
struct FoundationModelsPackageTests {
    @Test(.enabled(if: FoundationModelsInsights.isAvailable), .timeLimit(.minutes(3)))
    func realModel() async throws {
        let raw = FoundationModelsInsights()
        for context in [es, en] {
            let said = await raw.progression(incline, context: context)
            let error = await raw.lastError
            print("Foundation Models \(context.language.rawValue) (crudo):", said ?? "nil", error.map { "· " + $0.prefix(160) } ?? "")
            let insights = Insights(writer: raw, context: context)
            let texts = [await insights.progression(incline),
                         await insights.workoutSummary(WorkoutInsightInput(summary: summary(records: [bench, inclineRecord]))),
                         await insights.stagnation(stalled)]
            let keys = await insights.alternatives(replace)
            let notes = await insights.quickNotes(NotesInsightInput(exercise: "Sentadilla", kind: .barbell, joint: .knee,
                                                                    lastSet: NoteSetFacts(weight: 110, reps: 4, targetReps: 5)))
            for text in texts { print("Foundation Models \(context.language.rawValue):", text.text, "[\(text.source.rawValue)]") }
            print("Foundation Models \(context.language.rawValue) sustitutos:", keys, "notas:", notes)
            #expect(keys.allSatisfy { key in replace.candidates.contains { $0.key == key } })
            if texts.allSatisfy({ $0.source == .template }) {
                try Test.cancel("No revisada: este equipo no trae el modelo de Apple Intelligence. Se revisa en un iPhone.")
            }
        }
    }
}

@Suite("Por qué este peso: las frases del motor nuevo")
struct ReadinessSentencesTests {
    private func text(_ p: ProgressionProposal, _ c: InsightContext) -> String {
        TemplateInsights().progressionText(ProgressionInsightInput(exercise: "Press banca", lastTime: SetPerformance(weight: p.previousWeight, reps: 8), proposal: p), context: c)
    }

    @Test("Cada razón se dice en una frase, en los dos idiomas")
    func sentences() {
        let limit = proposal(.hold, from: 80, to: 80, reps: 8, .notReady(weight: 82.5))
        #expect(text(limit, es) == "Por tus últimas sesiones, 82.5 kg todavía saldría muy justo: repite 80 kg.")
        #expect(text(limit, en) == "Going by your recent sessions, 82.5 kg would still be too tight: repeat 80 kg.")
        let confirm = proposal(.hold, from: 80, to: 80, reps: 8, .confirmBeforeRetry(weight: 82.5))
        #expect(text(confirm, es) == "Hace poco no salieron todas las reps con 82.5 kg: repite 80 kg una sesión más antes de volver a intentarlo.")
        let early = proposal(.hold, from: 80, to: 80, reps: 8, .leftEarly(done: 2, planned: 4))
        #expect(text(early, es) == "La vez pasada hiciste 2 de 4 series: repite 80 kg.")
        #expect(text(early, en) == "Last time you did 2 of 4 sets: repeat 80 kg.")
        let short = proposal(.decrease, from: 82.5, to: 80, reps: 8, .fellShort(missingReps: 1.5))
        #expect(text(short, es) == "La vez pasada faltaron reps con 82.5 kg: baja a 80 kg y vuelve a subir desde ahí.")
        let back = proposal(.decrease, from: 80, to: 75, reps: 8, .comeback(days: 38, fraction: 0.07))
        #expect(text(back, es) == "Llevas 38 días sin hacerlo: regresa con 75 kg y retoma desde ahí.")
        let reserve = proposal(.increase, from: 80, to: 82.5, reps: 8, .reserveTable(oneRepMax: 100, reps: 8, targetRIR: 2, percent: 0.8, loggedRIR: 3.5))
        #expect(text(reserve, es) == "La vez pasada te quedaron 3.5 reps en reserva y la meta es 2: sube a 82.5 kg.")
    }
}
