import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitActivity
@testable import Cenit

/// Corre `body` con libras elegidas y un gimnasio en libras propios de la prueba (las demás corren en paralelo en kilos).
/// El ejemplo se siembra adentro: con libras, `Seed` lo siembra de 5 en 5 lb (34 kg → 75 lb).
@MainActor
private func inPounds<T>(_ body: () throws -> T) rethrows -> T {
    try WeightDisplay.$scope.withValue(WeightDisplay.Box(.pounds)) {
        try ActiveGym.$scope.withValue(ActiveGym.Box(.standardPounds)) { try body() }
    }
}

private let lb = WeightUnit.pounds

/// Kilos guardados → libras, a centésimas (para comparar sin ruido).
private func pounds(_ kilograms: Double) -> Double { (lb.value(kilograms) * 100).rounded() / 100 }

/// Ningún texto en libras dice "kg" ni trae decimales raros de una conversión (61.2, 70.5…).
private func expectPounds(_ text: String, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(!text.contains("kg"), "Dice kg: \(text)", sourceLocation: sourceLocation)
    #expect(text.range(of: #"\d+\.\d{2,}"#, options: .regularExpression) == nil, "Decimales raros: \(text)",
            sourceLocation: sourceLocation)
}

@MainActor
@Suite("Libras en la app")
struct PoundsAppTests {
    @Test("135 lb → guardar → 135 lb, también al volver a leer el almacén")
    func roundTrip() throws {
        try inPounds {
            let context = try makeContext()
            let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
            model.toggle(.keypad)
            for digit in [1, 3, 5] { model.key(.digit(digit), decimalSeparator: ".") }
            #expect(abs(model.draftWeight - 61.23496995) < 1e-9, "Se guarda en kilos, sin redondear")
            #expect(SessionText.weight(model.draftWeight, bodyweight: false) == "135")
            // ± el paso de la barra en libras (5 lb) no se desvía.
            model.nudgeWeight(by: LoadKind.barbell.step)
            #expect(SessionText.weight(model.draftWeight, bodyweight: false) == "140")
            model.nudgeWeight(by: -LoadKind.barbell.step)
            #expect(model.draftWeight == lb.kilograms(135))
            #expect(model.rulerValues(step: LoadKind.barbell.step).map(pounds).contains(135))
            model.primaryAction()
            let ref = SetRef(slot: "bench-press", index: 0)
            #expect(model.session.log(ref)?.performance.weight == lb.kilograms(135))
            // Lo guardado en SwiftData, leído de nuevo.
            let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })).first)
            #expect(workout.weightUnit == .pounds)
            let set = try #require(workout.sortedSets.first { $0.slot == "bench-press" && $0.setIndex == 0 })
            #expect(set.weight == lb.kilograms(135))
            #expect(SessionText.mass(set.weight, bodyweight: false) == "135 lb")
            // Volver a kilos solo cambia lo que se muestra.
            #expect(MassText.string(set.weight, unit: .kilograms) == "61.2 kg")
        }
    }

    @Test("El redondeo de la app es a discos de libras: barra de 45, discos de 45 a 2.5, mancuernas de 5 en 5")
    func plateRounding() throws {
        try inPounds {
            #expect(pounds(LoadKind.barbell.equipment.rounded(61)) == 135)
            #expect(pounds(LoadKind.barbell.step) == 5)
            #expect(pounds(LoadKind.dumbbells.step) == 5)
            #expect(pounds(LoadKind.machine.step) == 5)
            #expect(pounds(LoadKind.dumbbells.equipment.rounded(lb.kilograms(52))) == 50)
            #expect(pounds(LoadKind.bodyweight.equipment.rounded(lb.kilograms(22))) == 20)

            // Un gimnasio nuevo con libras elegidas define sus discos en libras.
            let container = try CenitSchema.makeContainer(inMemory: true)
            let context = ModelContext(container)
            let gym = GymStore.create(name: "Garage", context: context)
            #expect(gym.unit == .pounds)
            #expect(gym.plates.map(\.weight) == [45, 35, 25, 10, 5, 2.5])
            #expect(gym.bars.first?.weight == 45)
            #expect(gym.dumbbellStep == 5)
            #expect(GymText.machines(gym) == "De 5 en 5 lb")
            #expect(PlateMath.perSide(total: lb.kilograms(225), bar: gym.setup.bar, plates: gym.setup.plates, unit: gym.unit) == [45, 45])
            // Sin el par de 2.5 lb, 137.5 no se arma y el paso de la barra es de 10 lb. El peso son los discos, sin la barra
            // (93faf300): de 130 y 140 en discos, lo más cercano es 140.
            var plates = gym.plates
            plates[plates.count - 1].isAvailable = false
            gym.plates = plates
            #expect(pounds(gym.setup.step(for: .barbell)) == 10)
            #expect(pounds(gym.setup.equipment(for: .barbell).rounded(lb.kilograms(137.5))) == 140)

            // "Discos en": cambiar la unidad pone lo estándar de esa unidad (no convierte los discos).
            gym.apply(.standard(for: .kilograms))
            #expect(gym.unit == .kilograms)
            #expect(gym.plates.map(\.weight) == [25, 20, 15, 10, 5, 2.5, 1.25])
            #expect(gym.setup.equipment(for: .barbell).rounded(61) == 60)
        }
    }

    @Test("La sesión completa en libras: marcar, sube 5 lb, récords y el Fin")
    func fullSession() throws {
        try inPounds {
            let context = try makeContext()
            let routine = try pushRoutine(context)
            let plan = Planner.plan(for: routine, history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
            // La vez pasada 70 × 10 en el press inclinado; hoy 75: "sube 5 lb".
            let incline = try #require(plan.info["incline-db-press"])
            #expect(incline.lastTime.map { pounds($0.weight) } == 70)
            #expect(incline.proposal.map { pounds($0.weight) } == 75)
            let hint = String(SessionText.hint(incline).characters)
            #expect(hint.contains("2× 70 lb · 10 reps"))
            #expect(hint.contains("sube 5 lb"))
            expectPounds(hint)
            #expect(plan.info["bench-press"]?.proposal.map { pounds($0.weight) } == 220)

            let clock = TestClock(canvasToday)
            let model = SessionModel(routine: routine, context: context, clock: clock)
            #expect(model.activityState(now: clock.now).weightUnit == .pounds)
            var guardCount = 0
            var texts: [String] = []
            while !model.isFinished, guardCount < 100 {
                if model.isResting { model.endRest(ready: false) } else {
                    texts.append(SessionText.primary(model: model))
                    if let info = model.currentExercise.flatMap(model.info(for:)) { texts.append(String(SessionText.hint(info).characters)) }
                    if let spec = model.currentSpec, let ex = model.currentExercise {
                        texts.append(SessionText.bigWeight(spec, weight: model.draftWeight, bodyweight: model.info(for: ex)?.isBodyweight ?? false))
                    }
                    texts.append(SessionText.next(model.nextStep))
                    model.primaryAction()
                }
                clock.advance(90)
                guardCount += 1
            }
            texts.forEach { expectPounds($0) }
            #expect(texts.contains(String(localized: "Hecha · \("220 lb · 6 reps")")))

            // Récords: 220 × 6 (antes 215 × 6) y 75 × 10 (antes 70 × 10), como el diseño en kilos.
            let summary = try #require(model.summary)
            #expect(summary.workingSetsDone == 19)
            #expect(summary.highlights.map(\.exerciseID) == ["bench-press", "incline-db-press"])
            let bench = try #require(summary.highlights.first)
            #expect(FinText.performance(bench.performance, bodyweight: false) == "220 lb · 6 reps")
            #expect(FinText.performance(bench.previous, bodyweight: false) == "215 lb · 6 reps")
            for exercise in summary.exercises { expectPounds(FinText.best(exercise, bodyweight: exercise.exerciseID == "dips")) }
            #expect(MassText.volume(summary.tonnes * 1000).hasSuffix("lb"))
            // El drop del tríceps: 55 → 35 lb.
            let drop = try #require(model.session.logs.first { $0.kind == .drop })
            #expect(drop.dropSegments.map { pounds($0.weight) } == [35])
            model.save()
            let saved = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                                                     sortBy: [SortDescriptor(\.startedAt, order: .reverse)])).first)
            #expect(saved.weightUnit == .pounds)
            expectPounds(PastSession.shareText(summary, bodyweightIDs: ["dips"]))
        }
    }

    @Test("Progreso y la Ficha en libras")
    func progressAndFicha() throws {
        try inPounds {
            let context = try makeContext()
            LibraryCatalog.ensure(in: context)
            let app = AppModel(clock: FixedClock(now: canvasToday))
            DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
            let finished = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                                      sortBy: [SortDescriptor(\.startedAt)]))
            let progress = ProgresoData(now: canvasToday.addingTimeInterval(56 * 60), period: .threeMonths, workouts: finished, goal: 10)
            let first = try #require(progress.records.first)
            #expect(progress.value(first) == "2× 75 lb · 10 reps")
            for record in progress.records { expectPounds(progress.value(record)) }

            let incline = try #require(LibraryActions.exercise("incline-db-press", in: context))
            let ficha = FichaData(exercise: incline, workouts: finished, now: canvasToday.addingTimeInterval(56 * 60))
            // El 1RM se redondea en libras (no 92.6 lb).
            let oneRepMax = try #require(ficha.oneRepMax)
            #expect(pounds(oneRepMax) == pounds(oneRepMax).rounded())
            #expect(ficha.recordLine?.contains("75 × 10") == true)
            let evolution = ficha.evolution(.threeMonths)
            #expect(evolution.points.last.map { pounds($0.value) } == 75)
            let texts = [ficha.change(evolution, range: .threeMonths), ficha.evolutionNote(evolution), ficha.shareText,
                         ficha.bestVolume?.value ?? ""] + ficha.historyRows.map(\.summary)
            for text in texts { expectPounds(text) }
            #expect(ficha.change(evolution, range: .threeMonths).contains("lb"))
            #expect(ficha.evolutionNote(evolution).hasSuffix("lb en el mismo periodo.") || ficha.evolutionNote(evolution).hasSuffix("lb."))
            #expect(MassText.string(lb.kilograms(172.5)) == "172.5 lb")
        }
    }

    @Test("La Live Activity recibe la unidad y los pesos en kilos")
    func activityState() throws {
        try inPounds {
            let context = try makeContext()
            let clock = TestClock(canvasToday)
            let model = SessionModel(routine: try pushRoutine(context), context: context, clock: clock)
            while model.currentExercise?.exerciseID != "incline-db-press" || model.isResting {
                if model.isResting { model.endRest(ready: false) } else { model.primaryAction() }
            }
            let state = model.activityState(now: clock.now)
            #expect(state.weightUnit == .pounds)
            #expect(model.activityAttributes.weightUnit == .pounds)
            #expect(pounds(state.load.weight) == 75)
            #expect(state.lastTime.map { pounds($0.weight) } == 70)
            #expect(state.delta.map { if case .weight(let kg) = $0 { pounds(kg) } else { 0 } } == 5)
        }
    }

    @Test("En kilos nada cambia: 100 × 6, sube 2 kg")
    func kilogramsUnchanged() throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) {
            try ActiveGym.$scope.withValue(ActiveGym.Box()) {
                let context = try makeContext()
                let plan = Planner.plan(for: try pushRoutine(context), history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
                let incline = try #require(plan.info["incline-db-press"])
                #expect(String(SessionText.hint(incline).characters).contains("sube 2 kg"))
                #expect(SessionText.mass(10, bodyweight: true) == "+10 kg")
                #expect(MassText.increment(2.5) == "+2.5 kg")
            }
        }
    }

    @Test("Las reglas en kilos se leen en libras de 2.5 en 2.5")
    func increments() {
        WeightDisplay.$scope.withValue(WeightDisplay.Box(.pounds)) {
            #expect(MassText.increment(2.5) == "+5 lb")
            #expect(MassText.increment(5) == "+10 lb")
            #expect(MassText.increment(lb.kilograms(5)) == "+5 lb")
            #expect(ImportText.ruleName(.linear(increment: 2.5)) == String(localized: "Lineal · \("+5 lb")"))
            #expect(MassText.volume(1000) == "2,205 lb")
            #expect(SessionText.mass(lb.kilograms(25), bodyweight: true) == "+25 lb")
        }
    }

    /// Las claves nuevas del peso (con la unidad formateada, sin "kg" fijo) tienen inglés en el catálogo.
    @Test("Ninguna clave nueva sin inglés, y ninguna con kg fijo")
    func catalogKeys() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Cenit/Resources/Localizable.xcstrings")
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let strings = try #require(json["strings"] as? [String: [String: Any]])
        let keys = ["%@ en 3 meses", "%@ en 6 meses", "%@ desde el principio", "Sigue el drop a %@, sin descanso",
                    "%@ · tu 1RM estimado", "pico %lld · %@ levantadas", "Lineal · %@", "Doble progresión · %@",
                    "Porcentajes · %@ por ciclo", "Lineal · %@ si te sobran reps", "%@ extra", "%@ hoy", "%@ → %@",
                    "%@: de %@ a %@ en %lld semanas, %@. Estimado con tus números.", "Discos en",
                    "Al cambiar, se usa el equipo estándar de la nueva unidad.",
                    "Peso de tu mejor serie en cada sesión. La fuerza estimada (1RM) es de %@.",
                    "Peso de tu mejor serie en cada sesión. La fuerza estimada (1RM) va de %@ a %@ en el mismo periodo."]
        for key in keys {
            let en = ((strings[key]?["localizations"] as? [String: Any])?["en"] as? [String: Any])?["stringUnit"] as? [String: Any]
            #expect((en?["value"] as? String)?.isEmpty == false, "Sin inglés: \(key)")
        }
        let fixed = strings.keys.filter { $0.range(of: #"(^|[^a-z])kg([^a-z]|$)"#, options: .regularExpression) != nil }
            // La equivalencia que se enseña al elegir la unidad: ahí el ejemplo sí nombra las dos.
            .filter { !$0.hasPrefix("10 kg equivalen a unas 22 lb") }
            // El nombre de la opción al importar un archivo que no dice su unidad (al lado de «Libras (lb)»).
            .filter { $0 != "Kilogramos (kg)" }
        #expect(fixed.isEmpty, "Claves con kg fijo: \(fixed.sorted())")
    }
}
