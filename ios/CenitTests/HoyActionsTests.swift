import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

@MainActor
private func routines(_ context: ModelContext) throws -> [Routine] {
    try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
}

/// A dónde lleva cada toque de Hoy.
@MainActor
@Suite("Hoy: los toques que navegan")
struct HoyActionsTests {
    @Test("Descartar una sugerencia se aplica a su rutina y fecha")
    func returnSuggestionIdentifiesItsRoutineAndDay() {
        let day = HoyData.Day(date: canvasToday, kind: .missed, routineKey: "hero-b")
        var nextDay = day
        nextDay.date = WeekPlan.calendar.date(byAdding: .day, value: 1, to: day.date) ?? day.date
        var anotherRoutine = day
        anotherRoutine.routineKey = "hero-c"
        #expect(day.returnSuggestionID != nextDay.returnSuggestionID)
        #expect(day.returnSuggestionID != anotherRoutine.returnSuggestionID)
    }

    @Test("Rápido y Full body empiezan esas rutinas; con una sesión abierta, preguntan antes como Empezar")
    func quickStartRoutines() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let actions = HoyActions(app: app, context: context)
        let all = try routines(context)
        #expect(actions.quickStart(.rapido, routines: all) == .started)
        #expect(app.isSessionPresented && app.session?.routineKey == Seed.quickKey)
        // Ya hay sesión: Full body no abre otra; pregunta qué hacer con la abierta (corrida).
        app.minimize()
        #expect(actions.quickStart(.full, routines: all) == .started)
        #expect(app.session?.routineKey == Seed.quickKey)
        #expect(app.startConflict != nil)
        app.startConflict = nil
        app.close()
        #expect(actions.quickStart(.full, routines: all) == .started)
        #expect(app.session?.routineKey == Seed.fullKey)
    }

    @Test("Con Apple Watch, «Empezar» arranca con el reloj; solo «Solo en el iPhone» lo deja fuera y se conserva al retomar")
    func startsWithTheWatch() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.canChooseStartDevice = { true }
        let all = try routines(context)

        #expect(HoyActions(app: app, context: context).quickStart(.rapido, routines: all) == .started)
        #expect(app.session?.routineKey == Seed.quickKey && app.session?.recordsOnlyInCenit == false)
        app.session?.discard()
        app.startFree(context: context)
        #expect(app.session?.isFree == true && app.session?.recordsOnlyInCenit == false)
        app.session?.discard()

        let quick = try #require(all.first { $0.key == Seed.quickKey })
        app.start(quick, context: context, phoneOnly: true)
        #expect(app.session?.recordsOnlyInCenit == true)
        let routineKey = Seed.quickKey
        let open = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil && $0.routineKey == routineKey })
        let saved = try #require(context.fetch(open).first)
        #expect(try #require(SessionModel(resuming: saved, context: context, clock: app.clock)).recordsOnlyInCenit)
    }

    /// Hoy, la tarjeta, Libre, Repetir, el programa y el detalle empiezan con el reloj: ninguna puerta pide el iPhone solo,
    /// salvo el botón que lo dice.
    @Test("Ninguna puerta de «Empezar» deja fuera al reloj")
    func noDoorSkipsTheWatch() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Cenit")
        let files = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        var asks: [String] = []
        for case let file as URL in files where file.pathExtension == "swift" {
            for line in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            where line.range(of: #"phoneOnly: (?!phoneOnly\b|conflict\.phoneOnly\b|Bool\b)"#, options: .regularExpression) != nil {
                asks.append("\(file.lastPathComponent): \(line.trimmingCharacters(in: .whitespaces))")
            }
        }
        // Los dos «Solo en el iPhone», el de «Cambiar» y el del menú de la rutina.
        let start = "app.start(routine, context: context, phoneOnly: true)"
        #expect(asks.sorted() == ["InicioArriba.swift: case .phoneOnly: if let routine { \(start) }", "RoutineDetailView.swift: \(start)"])
    }

    @Test("Sin la rutina del ejemplo, la más nueva de ese tipo; sin ninguna, la plantilla")
    func quickStartFallbacks() throws {
        let context = try makeContext()
        let mine = Routine(key: "mi-rapida", name: "Mi rápida", nameEN: "My quick", type: .rapido, estimatedMinutes: 15)
        mine.createdAt = .distantFuture
        context.insert(mine)
        let others = try routines(context).filter { $0.key != Seed.quickKey }
        #expect(HoyActions.routine(for: .rapido, in: others)?.key == "mi-rapida")
        #expect(HoyActions.routine(for: .full, in: others)?.key == Seed.fullKey)
        // Una instalación nueva sin rutinas: Rápido guarda su plantilla (sin días ni pesos) y empieza.
        let fresh = try makeFreshContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        #expect(HoyActions(app: app, context: fresh).quickStart(.rapido, routines: []) == .started)
        let quick = try #require(try routines(fresh).first { $0.key == Seed.quickKey })
        #expect(app.session?.routineKey == Seed.quickKey)
        #expect(quick.trainingType == .rapido && quick.weekdays.isEmpty && quick.estimatedMinutes == 20)
        #expect(quick.sortedItems.map { $0.exercise?.key } == ["goblet-squat", "db-bench-press", "db-row", "plank"])
        // Full body: la sugerida del Primer día, sin días.
        app.close()
        #expect(HoyActions(app: app, context: fresh).quickStart(.full, routines: []) == .started)
        #expect(app.session?.routineKey == StarterRoutine.key)
        #expect(try routines(fresh).first { $0.key == StarterRoutine.key }?.weekdays.isEmpty == true)
    }

    @Test("Full body prefiere la sembrada, luego la tuya más nueva, y solo al final la del programa")
    func quickStartSkipsProgramRoutines() throws {
        let context = try makeContext()
        ProgramStore.start(RetiredPrograms.fiveByFive, context: context, now: canvasToday)
        let keys = HoyActions.programRoutineKeys(in: context)
        let programA = try #require(try routines(context).first { $0.name == "5 × 5 · A" })
        programA.createdAt = .distantFuture
        #expect(keys.contains(programA.key))
        // Con la sembrada, la sembrada aunque la del programa sea más nueva.
        #expect(HoyActions.routine(for: .full, in: try routines(context), programKeys: keys)?.key == Seed.fullKey)
        // Sin la sembrada: la tuya más nueva, no "5 × 5 · A".
        let mine = Routine(key: "mi-full", name: "Mi full", nameEN: "My full", type: .full, estimatedMinutes: 40)
        context.insert(mine)
        let squat = try #require(try context.fetch(FetchDescriptor<Exercise>()).first)
        let item = RoutineExercise(order: 0, exercise: squat)
        context.insert(item)
        item.routine = mine
        // Con una serie: una rutina sin series no se empieza (QA).
        let set = RoutineSet(order: 0, spec: .work(60, reps: 5))
        context.insert(set)
        item.sets = [set]
        let withoutSeed = try routines(context).filter { $0.key != Seed.fullKey }
        #expect(HoyActions.routine(for: .full, in: withoutSeed, programKeys: keys)?.key == "mi-full")
        // Al tocar el círculo pasa lo mismo.
        let app = AppModel(clock: FixedClock(now: canvasToday))
        #expect(HoyActions(app: app, context: context).quickStart(.full, routines: withoutSeed) == .started)
        #expect(app.session?.routineKey == "mi-full")
        // Solo con las del programa, la del programa.
        let onlyProgram = withoutSeed.filter { $0.trainingType != .full || keys.contains($0.key) }
        #expect(HoyActions.routine(for: .full, in: onlyProgram, programKeys: keys).map { keys.contains($0.key) } == true)
        // Rápido igual: la tuya aunque haya una rápida de programa más nueva.
        let quickProgram = Routine(key: "prog-rapida", name: "Rápida", nameEN: "Quick", type: .rapido, estimatedMinutes: 20)
        quickProgram.createdAt = .distantFuture
        let others = try routines(context).filter { $0.key != Seed.quickKey } + [quickProgram]
        let mineQuick = Routine(key: "mi-rapida", name: "Mi rápida", nameEN: "My quick", type: .rapido, estimatedMinutes: 15)
        #expect(HoyActions.routine(for: .rapido, in: others + [mineQuick], programKeys: keys.union(["prog-rapida"]))?.key
            == "mi-rapida")
    }

    @Test("Libre no tiene sesión vacía todavía; Reloj despierta el reloj o dice cómo")
    func freeAndWatch() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let actions = HoyActions(app: app, context: context)
        #expect(actions.quickStart(.libre, routines: []) == .freeSession)
        #expect(actions.quickStart(.reloj, routines: [], openWatch: { true }) == .watchOpened)
        #expect(actions.quickStart(.reloj, routines: [], openWatch: { false }) == .watchHelp)
        // En las pruebas no hay reloj: el de verdad dice que no y Hoy explica cómo.
        #expect(WatchLink.shared.openWatchApp() == false)
        #expect(app.session == nil)
    }

    @Test("Ver todas, las tarjetas, Explorar, Ver rutina y Ver resumen")
    func navigation() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let actions = HoyActions(app: app, context: context)
        // "Ver todas" empuja Rutinas y programas en la pila de Entrenar.
        app.tab = .biblioteca
        actions.allRoutines()
        #expect(app.tab == .entrenar && app.entrenarRoute == .routines)
        app.tab = .biblioteca
        actions.openRoutine(Seed.pullKey)
        #expect(app.tab == .entrenar && app.entrenarRoute == .routine(Seed.pullKey))
        actions.explore()
        #expect(app.entrenarRoute == .explore)

        // El lunes está hecho (Pierna): "Ver resumen" empuja su Sesión pasada en Entrenar.
        let data = HoyData(now: canvasToday, routines: try routines(context), workouts: try context.fetch(FetchDescriptor<Workout>()))
        let monday = data.days[0]
        #expect(monday.kind == .done)
        let id = try #require(monday.workoutID)
        let workout = try #require(context.model(for: id) as? Workout)
        #expect(workout.routineKey == Seed.legsKey)
        actions.openSummary(id)
        #expect(app.tab == .entrenar && app.entrenarRoute == .session(id))
        // Lo que toca después no trae entrenamiento.
        #expect(data.days[5].kind == .planned && data.days[5].workoutID == nil)
    }
}

@MainActor
@Suite("Hoy: el reloj empieza cuando Hoy lo pidió")
struct WatchPendingStartTests {
    @Test("Con el inicio pendiente, el estado que pide el reloj abre la rutina de hoy una sola vez")
    func pendingStart() throws {
        let context = try makeContext()
        let push = try pushRoutine(context)
        var pending = true
        var started = 0
        let model = SessionModel(routine: push, context: context, clock: FixedClock(now: canvasToday))
        let receiver = WatchSetReceiver(session: { nil }, startToday: { _ in started += 1; return model })
        receiver.consumePendingStart = { defer { pending = false }; return pending }
        #expect(receiver.handle(.stateRequested()) == .started)
        #expect(receiver.handle(.stateRequested()) == .ignored, "Se consume una vez")
        #expect(started == 1)
    }
}
