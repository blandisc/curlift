import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitCore
import CenitDesign
import CenitInsights
@testable import Cenit

// Pendientes v1: Tus récords, Peso corporal, Sesión libre, Cómo sube y Compartir como imagen.

/// Progreso con la sesión de hoy terminada (Empuje B, 100 × 6 y 34 × 10), como `-cenitScreen records`.
@MainActor
private func progresoContext() throws -> (ModelContext, AppModel) {
    let context = try makeContext()
    let app = AppModel(clock: FixedClock(now: canvasToday))
    DemoScreen.records.prepare(app: app, context: context, today: canvasToday)
    return (context, app)
}

@MainActor
private func finishedWorkouts(_ context: ModelContext) throws -> [Workout] {
    try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }, sortBy: [SortDescriptor(\.startedAt)]))
}

/// Termina la serie que toca (y su descanso).
@MainActor
private func completeCurrent(_ model: SessionModel) {
    model.complete()
    if model.isResting { model.endRest(ready: false) }
}

// MARK: - Tus récords

@MainActor
@Suite("Pendientes: Tus récords")
struct RecordsTests {
    @Test("Todos: de lo más nuevo a lo más viejo, uno por ejercicio en cada sesión; los de hoy primero, en su orden")
    func all() throws {
        // En kilos aunque la región use libras: aquí se comprueban las cifras (las libras, en `PoundsTests`).
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) { try checkAll() }
    }

    private func checkAll() throws {
        let (context, app) = try progresoContext()
        let data = RecordsData(workouts: try finishedWorkouts(context), period: .threeMonths, now: app.now)
        let rows = data.rows(.all)
        #expect(rows.count >= 2)
        #expect(rows.map(\.date) == rows.map(\.date).sorted(by: >))
        #expect(data.name(of: rows[0].exerciseID) == inRunLanguage("Press banca", en: "Bench press"))
        #expect(data.value(rows[0]) == "100 kg · 6 reps")
        #expect(data.detail(rows[0]) == inRunLanguage("Hoy · antes", en: "Today · before") + " 97.5\u{00A0}kg\u{00A0}·\u{00A0}6\u{00A0}reps")
        #expect(data.name(of: rows[1].exerciseID) == inRunLanguage("Press inclinado", en: "Incline press"))
        #expect(data.value(rows[1]) == "2× 34 kg · 10 reps")
        #expect(rows[0].kind == .empuje)
        #expect(data.subtitle.hasPrefix(inRunLanguage("\(rows.count) récords en 3 meses", en: "\(rows.count) records in 3 months")))
        #expect(data.subtitle.hasSuffix(inRunLanguage("el último, hoy", en: "the latest, today")))
    }

    @Test("Este mes: solo lo de octubre")
    func thisMonth() throws {
        let (context, app) = try progresoContext()
        let data = RecordsData(workouts: try finishedWorkouts(context), period: .threeMonths, now: app.now)
        let month = try #require(WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 10, day: 1)))
        let rows = data.rows(.thisMonth)
        #expect(!rows.isEmpty)
        #expect(rows.allSatisfy { $0.date >= month })
        #expect(rows.count == data.all.filter { $0.date >= month }.count)
    }

    @Test("Por ejercicio: un encabezado por ejercicio y sus récords, sin perder ninguno")
    func byExercise() throws {
        let (context, app) = try progresoContext()
        let data = RecordsData(workouts: try finishedWorkouts(context), period: .threeMonths, now: app.now)
        let groups = data.groups
        #expect(Set(groups.map(\.exerciseID)).count == groups.count)
        #expect(groups.reduce(0) { $0 + $1.records.count } == data.all.count)
        #expect(groups.first?.name == inRunLanguage("Press banca", en: "Bench press"))
        for group in groups { #expect(group.records.allSatisfy { $0.exerciseID == group.exerciseID }) }
    }

    @Test("Desde la Ficha: solo ese ejercicio")
    func oneExercise() throws {
        let (context, app) = try progresoContext()
        let data = RecordsData(workouts: try finishedWorkouts(context), period: .all, now: app.now, exerciseKey: "bench-press")
        #expect(!data.all.isEmpty)
        #expect(data.all.allSatisfy { $0.exerciseID == "bench-press" })
    }
}

// MARK: - Peso corporal

@MainActor
@Suite("Pendientes: Peso corporal")
struct BodyWeightTests {
    let now = canvasToday

    @Test("Con datos: el último peso, cuánto cambió junto a tu fuerza, la curva y las últimas lecturas")
    func withData() throws {
        let data = BodyWeightData(readings: SimulatedHealth.bodyMassSample(endingAt: now), period: .threeMonths, now: now,
                                  strengthChange: 0.12)
        #expect(!data.isEmpty)
        #expect(data.latest?.kilograms == 78.4)
        #expect(abs((data.change ?? 0) + 1.2) < 1e-9)
        #expect(data.sentence.contains("en 3 meses, mientras tu fuerza subió 12"))
        #expect(data.sentence.contains("1.2 kg"))
        #expect(data.curveValues.count == 14)
        #expect(data.curveLabels() == ["ago", "sep", "oct", "hoy"], "\(data.curveLabels())")
        #expect(data.recent.map { data.dayLabel($0.date) } == ["Hoy", "Lunes 19", "Martes 13"])
        #expect(data.curveAccessibility.contains("78.4 kg"))
        // Sin datos de fuerza, solo el cambio.
        let alone = BodyWeightData(readings: SimulatedHealth.bodyMassSample(endingAt: now), period: .threeMonths, now: now, strengthChange: nil)
        #expect(!alone.sentence.contains("fuerza"))
    }

    @Test("De Salud: las lecturas del almacén; sin permiso, vacío (el estado de conectar)")
    func fromHealth() async throws {
        let store = FakeHealthStore()
        store.bodyMassSamples = SimulatedHealth.bodyMassSample(endingAt: now)
        let readings = await HealthKitHealthSource(store: store).bodyMassHistory(from: .distantPast, to: now)
        #expect(readings.count == 14)
        #expect(readings.last?.kilograms == 78.4)

        let denied = FakeHealthStore.denied()
        denied.bodyMassSamples = SimulatedHealth.bodyMassSample(endingAt: now)
        let none = await HealthKitHealthSource(store: denied).bodyMassHistory(from: .distantPast, to: now)
        #expect(none.isEmpty)
        #expect(BodyWeightData(readings: none, period: .threeMonths, now: now, strengthChange: 0.1).isEmpty)
    }
}

// MARK: - Sesión libre

@MainActor
@Suite("Pendientes: Sesión libre")
struct FreeSessionTests {
    @Test("Empieza vacía, se agrega desde Los que más haces, se hacen las series y se guarda como rutina")
    func addSetsAndSave() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(freeWith: context, clock: clock, heartRate: SimulatedHeartRate(), health: SimulatedHealth())
        #expect(model.isFree)
        #expect(model.session.exercises.isEmpty)
        #expect(model.current == nil)
        let frequent = model.frequentExercises()
        #expect(frequent.count == FreeSessionPlate.frequentCount)
        let first = try #require(frequent.first)
        #expect(frequent.allSatisfy { $0.sessions <= first.sessions })

        // Al agregar, la sesión sigue normal: tres series con el peso de la última vez.
        let slot = try #require(model.addExercise(key: first.key))
        #expect(model.current?.slot == slot)
        #expect(!model.frequentExercises().contains { $0.key == first.key })
        for _ in 0..<3 { clock.advance(60); completeCurrent(model) }
        #expect(model.current == nil)
        #expect(model.progress.done == 3)

        model.finish()
        let routine = try #require(model.saveAsRoutine(named: "Mi sesión libre"))
        #expect(routine.name == "Mi sesión libre")
        #expect(routine.sortedItems.count == 1)
        let item = try #require(routine.sortedItems.first)
        #expect(item.exercise?.key == first.key)
        #expect(item.specs.count == 3)
        #expect(item.specs.map(\.weight) == model.session.logs.map(\.performance.weight), "\(item.specs) vs \(model.session.logs.map(\.performance))")
        // La sesión queda como la vez pasada de la rutina nueva; una segunda vez no guarda otra.
        let workout = try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                                             sortBy: [SortDescriptor(\.startedAt)])).last)
        #expect(workout.routineKey == routine.key)
        #expect(model.savedRoutineName == "Mi sesión libre")
        #expect(model.saveAsRoutine(named: "Otra") == nil)
        let plan = Planner.plan(for: routine, history: TrainingHistory(context: context, before: canvasToday.addingTimeInterval(86_400)), now: canvasToday)
        #expect(plan.exercises.count == 1)
    }

    @Test("Sin nada hecho no hay rutina que guardar; el nombre propuesto lleva el día")
    func nothingDone() throws {
        let context = try makeContext()
        let model = SessionModel(freeWith: context, clock: TestClock(canvasToday), heartRate: SimulatedHeartRate(), health: SimulatedHealth())
        model.finish()
        #expect(model.saveAsRoutine(named: "Nada") == nil)
        #expect(FreeSessionRoutine.suggestedName(for: canvasToday) == "Rutina del jueves 22")
    }

    @Test("El tipo de la rutina sale del músculo con más series")
    func typeFromMuscles() throws {
        let context = try makeContext()
        let clock = TestClock(canvasToday)
        let model = SessionModel(freeWith: context, clock: clock, heartRate: SimulatedHeartRate(), health: SimulatedHealth())
        model.addExercise(key: "squat")
        for _ in 0..<3 { clock.advance(60); completeCurrent(model) }
        model.finish()
        let routine = try #require(model.saveAsRoutine(named: ""))
        #expect(routine.trainingType == .pierna)
        #expect(routine.name == FreeSessionRoutine.suggestedName(for: canvasToday))
    }
}

// MARK: - Cómo sube

@MainActor
@Suite("Pendientes: Cómo sube")
struct ProgressionChoiceTests {
    /// Elige una regla para el press inclinado de Empuje B en el editor, guarda y devuelve la rutina.
    private func choose(_ kind: ProgressionChoice.Kind, _ edit: (inout ProgressionChoice) -> Void = { _ in },
                        context: ModelContext) throws -> (Routine, ProgressionChoice) {
        let routine = try pushRoutine(context)
        var draft = RoutineDraft(routine: routine)
        let index = try #require(draft.items.firstIndex { $0.exerciseKey == "incline-db-press" })
        var choice = ProgressionChoice(item: draft.items[index], fallback: nil, estimatedTrainingMax: 40)
        choice.kind = kind
        edit(&choice)
        choice.apply(to: &draft.items[index])
        draft.save(into: routine, context: context, now: canvasToday)
        return (routine, choice)
    }

    private func incline(_ routine: Routine) throws -> RoutineExercise {
        try #require(routine.sortedItems.first { $0.exercise?.key == "incline-db-press" })
    }

    @Test("Cada regla se guarda en progressionData y el motor la usa", arguments: [ProgressionChoice.Kind.double, .linear, .percent, .reserve])
    func rule(_ kind: ProgressionChoice.Kind) throws {
        let context = try makeContext()
        let (routine, choice) = try choose(kind, { if $0.kind == .double { $0.range = 8...12 } }, context: context)
        let item = try incline(routine)
        #expect(!item.isManualProgression)
        #expect(item.progression == choice.rule)
        let plan = Planner.plan(for: routine, history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
        let proposal = try #require(plan.info["incline-db-press"]?.proposal)
        #expect(proposal.reason.rule == choice.rule)
        switch kind {
        case .double:
            #expect(item.repRange == 8...12)
        case .percent:
            #expect(item.trainingMax == 40)
            guard case .percentOfTrainingMax(let tm, _, _, let estimated) = proposal.reason.trigger else {
                Issue.record("Sin el disparador del 5/3/1"); return
            }
            #expect(tm == 40 && !estimated)
            let sets = try #require(plan.exercises.first { $0.exerciseID == "incline-db-press" }?.sets)
            #expect(sets.contains { $0.kind == .amrap })
        default: break
        }
    }

    @Test("Tú decides quita la regla: sin propuesta y la pista solo dice la vez pasada")
    func manual() throws {
        let context = try makeContext()
        let (routine, choice) = try choose(.manual, context: context)
        #expect(choice.rule == nil)
        let item = try incline(routine)
        #expect(item.isManualProgression)
        #expect(item.progression == nil)
        let info = try #require(Planner.plan(for: routine, history: TrainingHistory(context: context, before: canvasToday), now: canvasToday).info["incline-db-press"])
        #expect(info.proposal == nil)
        #expect(info.lastTime != nil)
        #expect(RoutineDraft.progressionName(nil, loadKind: .dumbbells, manual: true) == "Tú decides")
        // Volver a abrir la hoja la muestra elegida.
        let draft = RoutineDraft(routine: routine)
        let reopened = try #require(draft.items.first { $0.exerciseKey == "incline-db-press" })
        #expect(ProgressionChoice(item: reopened, fallback: nil, estimatedTrainingMax: nil).kind == .manual)
    }

    @Test("El rango sube y baja por pasos, y la frase sale de la plantilla de CenitInsights")
    func rangeAndSentence() throws {
        let context = try makeContext()
        let routine = try pushRoutine(context)
        let draft = RoutineDraft(routine: routine)
        let item = try #require(draft.items.first { $0.exerciseKey == "incline-db-press" })
        var choice = ProgressionChoice(item: item, fallback: nil, estimatedTrainingMax: nil)
        choice.kind = .double
        #expect(choice.range == 8...10)
        choice.moveRange(by: 1)
        #expect(choice.range == 8...12)
        choice.moveRange(by: -2)
        #expect(choice.range == 6...8)
        choice.range = 8...10
        let text = Insights(writer: nil, context: .spanish).ruleTemplate(
            RuleInsightInput(rule: choice.rule, equipment: item.loadKind.insightEquipment, step: item.loadKind.step)).text
        #expect(text == "Cuando hagas 10 en todas las series y te sobren reps, sube 2 kg y vuelve a 8. Con mancuernas de 2 en 2.")
    }
}

// MARK: - Compartir como imagen

@MainActor
@Suite("Pendientes: Compartir como imagen")
struct ShareImageTests {
    @Test(arguments: [40.0, 375.0])
    func smallSharedVolume(_ kilos: Double) throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) {
            let context = try makeContext()
            let app = AppModel(clock: FixedClock(now: canvasToday))
            DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
            var summary = try #require(app.session?.summary)
            summary.volume = kilos
            let message = WorkoutMessage(summary)
            let image = FinText.shareCard(summary)
            #expect(message.volume == MassText.whole(kilos))
            #expect(message.text.contains(message.volume))
            #expect(image.figures[1].value == MassText.wholeNumber(kilos))
            #expect(image.figures[1].unit == "kg")
        }
    }

    @Test func comparisonRequiresPreviousVolume() {
        #expect(WorkoutMessage.comparison("Total", previous: nil, current: 100) == nil)
        #expect(WorkoutMessage.comparison("Total", previous: 0, current: 100) == nil)
        #expect(WorkoutMessage.comparison("Cambio", previous: 90, current: 100) == "Cambio")
    }

    @Test func noHealthOrRecords() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
        var summary = try #require(app.session?.summary)
        summary.health = nil
        summary.highlights = []
        let content = FinText.shareCard(summary)
        #expect(content.records.isEmpty && content.figures.count == 3)
        #expect(!content.accessibilityLabel.contains("lpm"))
        let cover = ShareSessionSheet.cover(name: content.title, type: .empuje, key: Seed.pushKey)
        let image = try #require(WorkoutShareCard.renderImage(content, type: .empuje, artwork: Image(cover)))
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            let png = try #require(image.pngData())
            try png.write(to: URL(fileURLWithPath: dir).appending(path: "sin-marcas.png"))
        }
    }

    @Test func voiceOverReadsOnlyVisibleRecords() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
        var summary = try #require(app.session?.summary)
        summary.routineName = "Fuerza de tren superior y estabilidad de hombros con mancuernas"
        let first = try #require(summary.highlights.first)
        summary.highlights = (1...4).map { index in
            var record = first
            record.name = "Ejercicio \(index) · Press inclinado con mancuernas en banco ajustable"
            return record
        }
        let card = FinText.shareCard(summary)
        let image = try #require(WorkoutShareCard.renderImage(card, type: .empuje, artwork: Image(RoutineArt.hero(.empuje))))
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            let png = try #require(image.pngData())
            try png.write(to: URL(fileURLWithPath: dir).appending(path: "marcas-largas.png"))
        }
        #expect(card.headline == "Hecho · 3 de 4 récords")
        #expect(card.accessibilityLabel.contains("Ejercicio 3"))
        #expect(!card.accessibilityLabel.contains("Ejercicio 4"))
        summary.endedEarly = true
        #expect(FinText.shareCard(summary).headline == "Terminaste antes · 3 de 4 récords")
    }

    @Test func pairedRecordsMatchTheImageTextAndWorkout() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
        var summary = try #require(app.session?.summary)
        summary.health = nil
        let pair = try #require(summary.highlights.first { $0.exerciseID == "incline-db-press" })
        let ids: Set<String> = [pair.exerciseID]
        let content = FinText.shareCard(summary, pairIDs: ids)
        let mark = SessionText.load(weight: pair.performance.weight, reps: pair.performance.reps, pair: true, bodyweight: false)
        #expect(content.records.contains { $0.value == mark })
        #expect(content.figures.count == 3)
        #expect(FinText.shareText(summary, pairIDs: ids).contains(mark))
        #expect(PastSession.shareText(summary, bodyweightIDs: [], pairIDs: ids).contains(mark))
        #expect(FinRecordRow.mark(pair, bodyweight: false, pair: true) == mark)
    }

    @Test("La tarjeta dice la fecha, la rutina, los récords y cuatro cifras; la imagen mide 1080 × 1350")
    func card() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
        let summary = try #require(app.session?.summary)
        let content = FinText.shareCard(summary)
        #expect(content.date == "Jueves 22 de octubre")
        #expect(content.title == "Empuje B")
        #expect(content.headline == "Hecho · 2 récords")
        #expect(content.figures.map(\.label) == ["duración", "levantadas", "series", "pulso promedio"])
        #expect(content.figures[0].value == "56")
        for figure in content.figures {
            #expect(content.accessibilityLabel.contains(figure.label))
            #expect(content.accessibilityLabel.contains(figure.value))
            if let unit = figure.unit { #expect(content.accessibilityLabel.contains(unit)) }
        }
        for record in content.records {
            #expect(content.accessibilityLabel.contains(record.name))
            #expect(content.accessibilityLabel.contains(record.value))
        }
        #expect(content.records.map(\.name) == ["Press banca", "Press inclinado"])
        #expect(content.records.map(\.value) == ["100 kg · 6 reps", "34 kg · 10 reps"], "Un récord se escribe igual en Fin, en la imagen y en Tu semana")
        let cover = ShareSessionSheet.cover(name: content.title, type: .empuje, key: Seed.pushKey)
        let image = try #require(WorkoutShareCard.renderImage(content, type: .empuje, artwork: Image(cover)))
        #expect(image.size.width * image.scale == 1080)
        #expect(image.size.height * image.scale == 1350)
        let png = try #require(image.pngData())
        #expect(!WorkoutShareImage(png: png).png.isEmpty)
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"] {
            let folder = URL(fileURLWithPath: dir)
            try png.write(to: folder.appending(path: "compartir-normal.png"))
            for type in [TrainingType.empuje, .tiron, .pierna] {
                let export = try #require(WorkoutShareCard.renderImage(content, type: type, artwork: Image(RoutineArt.hero(type))))
                let data = try #require(export.pngData())
                try data.write(to: folder.appending(path: "compartir-\(type.rawValue).png"))
            }
        }
    }
}

// MARK: - Tamaños

/// Las pantallas nuevas a 820 pt (tamaño regular), en oscuro y con letra AX3. Con `TEST_RUNNER_CENIT_CAPTURE_DIR` guarda
/// las imágenes.
@MainActor
@Suite("Pendientes: tamaños", .serialized)
struct PendientesLayoutTests {
    func render<V: View>(_ view: V, name: String, size: CGSize, regular: Bool = false, style: UIUserInterfaceStyle = .light,
                         typeSize: UIContentSizeCategory = .large) throws -> UIImage {
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.userInterfaceStyle = style
        host.traitOverrides.preferredContentSizeCategory = typeSize
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.isHidden = false
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        window.isHidden = true
        if let dir = ProcessInfo.processInfo.environment["CENIT_CAPTURE_DIR"], let data = image.pngData() {
            try data.write(to: URL(fileURLWithPath: dir).appending(path: "pend-\(name).png"))
        }
        return image
    }

    @Test func records() throws {
        let (context, app) = try progresoContext()
        let ax3 = UIContentSizeCategory.accessibilityExtraExtraExtraLarge
        let records = NavigationStack { RecordsView(onBack: {}, onOpen: { _ in }) }.environment(app).modelContainer(context.container)
        let wide = CGSize(width: 820, height: 1180)
        #expect(try render(records, name: "records-820", size: wide, regular: true).size == wide)
        // En el iPhone, «2× 34 kg · 10 reps» en un renglón.
        _ = try render(records, name: "records-402", size: CGSize(width: 402, height: 874))
        _ = try render(records, name: "records-ax3", size: CGSize(width: 402, height: 2400), typeSize: ax3)
    }

    @Test func freeSessionAndSheets() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let model = SessionModel(freeWith: context, clock: FixedClock(now: canvasToday), heartRate: SimulatedHeartRate(), health: SimulatedHealth())
        let ax3 = UIContentSizeCategory.accessibilityExtraExtraExtraLarge
        let session = SessionScreen(model: model, onMinimize: {}, onClose: {}).environment(app).modelContainer(context.container)
        _ = try render(session, name: "libre-820", size: CGSize(width: 820, height: 1180), regular: true)
        _ = try render(session, name: "libre-ax3", size: CGSize(width: 402, height: 2000), typeSize: ax3)

        let routine = try pushRoutine(context)
        let item = try #require(RoutineDraft(routine: routine).items.first { $0.exerciseKey == "incline-db-press" })
        let sheet = RoutineProgressionSheet(name: item.name, loadKind: item.loadKind,
                                     choice: ProgressionChoice(item: item, fallback: nil, estimatedTrainingMax: nil), onDone: { _ in })
            .environment(app).modelContainer(context.container)
        _ = try render(sheet, name: "sube-ax3", size: CGSize(width: 402, height: 2400), typeSize: ax3)
        _ = try render(sheet, name: "sube-820", size: CGSize(width: 820, height: 1180), regular: true)

        DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
        let summary = try #require(app.session?.summary)
        let share = ShareSessionSheet(summary: summary).trainingType(.empuje)
        _ = try render(share, name: "compartir-ax3", size: CGSize(width: 402, height: 874), typeSize: ax3)
        let payload = WorkoutMessage(summary, comparison: app.session?.summaryComparison, pairIDs: app.session?.pairIDs ?? [])
        let message = MessagePreview(payload: payload, artwork: Image(RoutineArt.hero(.empuje)))
            .padding(.horizontal, CenitSpacing.sheetMargin)
        _ = try render(message, name: "mensaje-ax3", size: CGSize(width: 360, height: 1800), typeSize: ax3)
        _ = try render(share, name: "compartir-820-oscuro", size: CGSize(width: 820, height: 1180), regular: true, style: .dark)
    }
}

/// La ficha Cuerpo del bento: la línea suave, la escala honesta, la meta y la frescura.
@MainActor
@Suite("Cuerpo: la ficha del bento")
struct BodyTileTests {
    let now = Date(timeIntervalSinceReferenceDate: 815_000_000)

    func readings(_ values: [Double], every days: Double = 7) -> [BodyMassReading] {
        values.enumerated().map { index, kg in
            BodyMassReading(date: now.addingTimeInterval(-Double(values.count - 1 - index) * days * 86_400), kilograms: kg)
        }
    }

    @Test("La escala cubre al menos 4 kg: 1.2 kg no parecen un desplome")
    func honestScale() {
        let trend = BodyTrend(readings: readings([79.6, 79.2, 78.9, 78.4]), goal: nil)
        #expect(trend.high - trend.low >= BodyTrend.minSpan - 0.0001)
        #expect(trend.level(79.6) < 1 && trend.level(78.4) > 0)
    }

    @Test("La línea suave promedia los pesajes de 7 días")
    func smoothing() {
        let trend = BodyTrend(readings: readings([80, 78, 80, 78], every: 2), goal: nil)
        #expect(trend.smooth.first == 80)
        #expect(abs(trend.smooth[3] - 79) < 0.0001)
    }

    @Test("Con meta: la raya entra en la escala y dice cuánto falta")
    func goal() {
        let trend = BodyTrend(readings: readings([79.6, 78.4]), goal: 70)
        #expect(trend.low <= 70)
        #expect(abs((trend.toGoal ?? 0) - 8.4) < 0.0001)
        #expect(BodyTrend(readings: readings([78.4]), goal: nil).toGoal == nil)
    }

    @Test("Más de 14 días sin pesarte: la ficha lo sabe")
    func stale() {
        let old = [BodyMassReading(date: now.addingTimeInterval(-20 * 86_400), kilograms: 78)]
        #expect((BodyTrend(readings: old, goal: nil).daysSinceLast(now: now) ?? 0) > BodyTrend.staleDays)
    }
}
