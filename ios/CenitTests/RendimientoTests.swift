import Testing
import Foundation
import SwiftData
import SwiftUI
import UIKit
import CenitCore
import CenitDesign
@testable import Cenit

/// Rendimiento con mucho historial: dos años de entrenamientos (≈ 400 sesiones, ≈ 8 000 series) y el tiempo de abrir
/// Entrenar, recorrer Cómo vas, abrir el Historial, una ficha, el editor de rutina, empezar una sesión y marcar una serie.
/// `TEST_RUNNER_CENIT_RENDIMIENTO=1` imprime la tabla completa (para comparar antes y después).
@MainActor
@Suite("Rendimiento con dos años de historial", .serialized)
struct RendimientoTests {
    /// Sesiones del historial largo (con la de esta semana).
    static let sessions = 480
    /// Abrir Entrenar no puede tardar más que esto, ni con cinco años de historial (con cinco tardaba 3.4 s).
    static let openHoyBudget: Duration = .milliseconds(1500)
    /// Lo más que la pantalla puede quedarse detenida mientras aparece Cómo vas (con cinco años eran 1.8 s).
    static let pauseBudget: Duration = .milliseconds(500)

    /// Dos años antes de hoy, repartidos con el plan de la semana (`ProgresoDemo.seedOlderHistory`).
    static func history(years: Int = 2) throws -> ModelContext {
        let context = try makeContext()
        let first = WeekPlan.calendar.dateComponents([.year, .month, .day],
                                                     from: WeekPlan.calendar.date(byAdding: .year, value: -years, to: canvasToday)!)
        ProgresoDemo.seedOlderHistory(context: context, today: canvasToday, firstDay: first, totalSessions: sessions * years / 2)
        return context
    }

    static func ms(_ duration: Duration) -> Double {
        Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15
    }

    /// Lo que tarda `body` (en el hilo principal).
    static func time(_ body: () throws -> Void) rethrows -> Duration {
        let clock = ContinuousClock()
        let start = clock.now
        try body()
        return clock.now - start
    }

    /// Una vista en una ventana de 402 × 874 (iPhone 17 Pro), dibujada una vez.
    @MainActor
    final class Hosted {
        let window: UIWindow
        let host: UIViewController

        init<V: View>(_ view: V) throws {
            let host = UIHostingController(rootView: view)
            host.traitOverrides.horizontalSizeClass = .compact
            let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            window = UIWindow(windowScene: scene)
            window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
            window.rootViewController = host
            window.isHidden = false
            host.view.frame = window.bounds
            self.host = host
        }

        func layout() { host.view.setNeedsLayout(); host.view.layoutIfNeeded() }

        var scrollView: UIScrollView? { Self.first(in: host.view) }

        private static func first(in view: UIView) -> UIScrollView? {
            if let scroll = view as? UIScrollView, scroll.contentSize.height > scroll.bounds.height { return scroll }
            for sub in view.subviews { if let found = first(in: sub) { return found } }
            return nil
        }

        deinit { MainActor.assumeIsolated { window.isHidden = true } }
    }

    /// Espera a que el historial esté leído y dibuja; un latido cada 5 ms mide cuánto se detuvo el hilo principal.
    static func waitForHistory(_ count: Int, draw: () -> Void) async
        -> (total: Duration, longestPause: Duration, reading: Duration, appearing: Duration) {
        let clock = ContinuousClock()
        let start = clock.now, shown = HoyView.historyShown
        var last = start, longest = Duration.zero
        func beat() async {
            try? await Task.sleep(for: .milliseconds(5))
            longest = max(longest, clock.now - last)
            last = clock.now
        }
        while WorkoutDigest.cachedCount < count, clock.now - start < .seconds(20) { await beat() }
        let reading = longest
        longest = .zero
        // Hasta que Cómo vas aparece de verdad: calcularlo por tramos también cuenta.
        while HoyView.historyShown == shown, clock.now - start < .seconds(20) { await beat() }
        for _ in 0..<4 { await beat() }
        draw()
        let total = clock.now - start
        await beat()
        return (total, max(reading, longest), reading, longest)
    }

    struct Row { var name: String; var duration: Duration }

    /// Mide cada paso con el historial de dos años.
    static func measure(years: Int = 2) async throws -> (rows: [Row], workouts: Int, sets: Int) {
        let context = try history(years: years)
        // Como en tu iPhone: el historial ya estaba guardado. Sin esto, el primer guardado de la app cargaba con todo.
        try context.save()
        WorkoutDigest.reset()
        let workouts = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }))
        let sets = workouts.reduce(0) { $0 + ($1.sets?.count ?? 0) }
        let seeded = try Self.residentMiB()
        if years == 5 {
            let earliest = try #require(workouts.map(\.startedAt).min())
            #expect(canvasToday.timeIntervalSince(earliest) > 4.9 * 365 * 86400)
        }
        let app = AppModel(clock: FixedClock(now: canvasToday))
        func root<V: View>(_ view: V) -> some View { view.environment(app).modelContainer(context.container) }
        var rows: [Row] = []

        // Abrir Entrenar (Hoy, Cómo vas y Tus rutinas): el primer dibujo.
        var hoy: Hosted?
        rows.append(Row(name: "Abrir Entrenar", duration: try time {
            hoy = try Hosted(root(HoyView()))
            hoy?.layout()
        }))
        if ProcessInfo.processInfo.environment["CENIT_RENDIMIENTO"] != nil {
            let drawn = try Self.residentMiB()
            print("MEMORIA · \(years) años · antes \(seeded) · dibujado \(drawn) · incremento \(drawn - seeded) MiB")
        }
        // El historial se lee en segundo plano: cuánto falta para ver Cómo vas y cuál fue la pausa más larga de la pantalla.
        let wait = await Self.waitForHistory(workouts.count) { hoy?.layout() }
        rows.append(Row(name: "Cómo vas a la vista (después de abrir)", duration: wait.total))
        rows.append(Row(name: "Pausa más larga mientras tanto", duration: wait.longestPause))
        rows.append(Row(name: "· Pausa al leer", duration: wait.reading))
        rows.append(Row(name: "· Pausa al aparecer Cómo vas", duration: wait.appearing))
        #expect(WorkoutDigest.cachedCount >= workouts.count, "El historial no se terminó de leer")
        // Otro dibujo sin cambios (la pantalla se redibuja al tocar, al abrir una hoja, al cambiar el minuto).
        rows.append(Row(name: "Redibujar Entrenar (el minuto cambia)", duration: time {
            app.setClock(FixedClock(now: canvasToday.addingTimeInterval(60)))
            hoy?.layout()
        }))
        // Recorrer Cómo vas: diez pantallas hacia abajo.
        rows.append(Row(name: "Recorrer Cómo vas (10 pasos)", duration: try time {
            let hoy = try #require(hoy)
            let scroll = try #require(hoy.scrollView)
            let step = scroll.bounds.height * 0.6
            for i in 1...10 {
                scroll.contentOffset.y = min(CGFloat(i) * step, max(0, scroll.contentSize.height - scroll.bounds.height))
                hoy.layout()
            }
        }))

        rows.append(Row(name: "Abrir Historial", duration: try time {
            let hosted = try Hosted(root(NavigationStack { HistorialView(onBack: {}, onOpen: { _ in }) }))
            hosted.layout()
        }))
        rows.append(Row(name: "Abrir la ficha del press banca", duration: try time {
            let hosted = try Hosted(root(NavigationStack { FichaView(key: "bench-press", origin: .library(.chest)) }))
            hosted.layout()
        }))
        rows.append(Row(name: "Abrir el editor de Empuje B", duration: try time {
            let hosted = try Hosted(root(RoutineEditorView(target: .edit(Seed.pushKey))))
            hosted.layout()
        }))

        // Lo sembrado se guarda antes: si no, la primera serie cargaba con guardar todo el historial inventado.
        rows.append(Row(name: "Guardar lo sembrado", duration: try time { try context.save() }))
        hoy?.layout()

        // Empezar Empuje B (historial, plan y récords) y marcar una serie, con Entrenar abierto detrás.
        let routine = try pushRoutine(context)
        let clock = FixedClock(now: canvasToday)
        var model: SessionModel?
        rows.append(Row(name: "Empezar Empuje B", duration: time {
            model = DemoScreen.push(routine: routine, context: context, start: canvasToday, clock: clock, rest: .defaultRecovery)
        }))
        let session = try #require(model)
        rows.append(Row(name: "Marcar una serie (con Entrenar detrás)", duration: try time {
            session.complete(at: canvasToday.addingTimeInterval(120))
            try context.save()
            hoy?.layout()
        }))
        for n in 2...3 {
            rows.append(Row(name: "Marcar la serie \(n)", duration: try time {
                session.complete(at: canvasToday.addingTimeInterval(Double(n) * 120))
                try context.save()
                hoy?.layout()
            }))
        }
        rows += try computations(context)
        return (rows, workouts.count, sets)
    }

    /// Lo que Entrenar calcula en su `body`, por separado (para saber qué cuesta).
    static func computations(_ context: ModelContext) throws -> [Row] {
        let all = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        var rows: [Row] = []
        var data: HoyData?
        rows.append(Row(name: "· HoyData", duration: time { data = HoyData(now: canvasToday, routines: routines, workouts: all) }))
        rows.append(Row(name: "· TrainingWeekData", duration: time {
            _ = TrainingWeekData(now: canvasToday, routines: routines, workouts: all, goals: .init())
        }))
        rows.append(Row(name: "· HoyProgress", duration: time {
            _ = HoyProgress(now: canvasToday, routines: routines, workouts: all, goal: 4)
        }))
        let finished = all.filter { $0.endedAt != nil }
        rows.append(Row(name: "· logged (todas)", duration: time { _ = finished.map(ProgresoData.logged) }))
        rows.append(Row(name: "· logged (otra vez)", duration: time { _ = finished.map(ProgresoData.logged) }))
        let library = try context.fetch(FetchDescriptor<Exercise>())
        rows.append(Row(name: "· Historial, leer todo", duration: time {
            _ = HistorialData.Base(workouts: finished, routines: routines, exercises: library)
        }))
        let base = HistorialData.Base(workouts: finished, routines: routines, exercises: library)
        rows.append(Row(name: "· Historial, una letra en el buscador", duration: time {
            _ = HistorialData(base: base, query: "sent", now: canvasToday)
        }))
        rows.append(Row(name: "· ProgresoData 3 meses", duration: time {
            _ = ProgresoData(now: canvasToday, period: .threeMonths, workouts: finished, goal: 10)
        }))
        let logged = ProgresoData.logged(finished)
        let start = ProgressPeriod.threeMonths.start(endingAt: canvasToday, firstDate: finished.first?.startedAt,
                                                     calendar: WeekPlan.calendar)
        rows.append(Row(name: "· · StrengthTrend", duration: time {
            _ = StrengthTrend(workouts: logged, lifts: ProgresoData.strengthLifts, start: start, end: canvasToday,
                              step: ProgressPeriod.threeMonths.sampleStep, calendar: WeekPlan.calendar,
                              bodyLoad: ProgresoData.strengthBodyLoad)
        }))
        rows.append(Row(name: "· · RecordTimeline", duration: time { _ = RecordTimeline(workouts: logged).recent(since: start, limit: 3) }))
        rows.append(Row(name: "· · liftChanges", duration: time {
            _ = StrengthTrend.liftChanges(workouts: logged, lifts: ProgresoData.strengthLifts, start: start, end: canvasToday)
        }))
        rows.append(Row(name: "· · WeeklySetTotals ×2", duration: time {
            _ = WeeklySetTotals(workouts: logged, weeks: 12, today: canvasToday, calendar: WeekPlan.calendar)
            _ = WeeklySetTotals(workouts: logged, weeks: 24, today: canvasToday, calendar: WeekPlan.calendar)
        }))
        rows.append(Row(name: "· · ExerciseHistoryIndex", duration: time { _ = ExerciseHistoryIndex(workouts: finished) }))
        rows.append(Row(name: "· streaks", duration: time {
            _ = HoyProgress.streaks(now: canvasToday, routines: routines, workouts: finished, goal: 4)
        }))
        if ProcessInfo.processInfo.environment["CENIT_RENDIMIENTO"] != nil {
            rows.append(Row(name: "· orden anterior (control)", duration: time {
                _ = finished.map { ($0.sets ?? []).sorted { $0.order < $1.order }.count }
            }))
        }
        rows.append(Row(name: "· sortedSets (todas)", duration: time { _ = finished.map { $0.sortedSets.count } }))
        rows.append(Row(name: "· session JSON (todas)", duration: time { _ = finished.map { $0.session != nil } }))
        var history: TrainingHistory?
        rows.append(Row(name: "· TrainingHistory fetch", duration: time { history = TrainingHistory(context: context, before: canvasToday) }))
        if let history {
            rows.append(Row(name: "· outcomes press banca", duration: time { _ = history.outcomes(of: "bench-press") }))
            rows.append(Row(name: "· recordBook", duration: time { _ = history.recordBook() }))
        }
        rows.append(Row(name: "· Consejo del día", duration: time {
            _ = HoyNudge.current(now: canvasToday, routines: routines, workouts: all, goals: .init(), hasProgram: false, dismissed: [])
        }))
        if let data, let today = data.days.first(where: { $0.kind == .today }) {
            rows.append(Row(name: "· Récord posible", duration: time { _ = HoyReachableRecord.pick(data: data, day: today, now: canvasToday) }))
        }
        rows.append(Row(name: "· TrainingHistory + Planner (Empuje B)", duration: try time {
            let history = TrainingHistory(context: context, before: canvasToday)
            _ = Planner.plan(for: try pushRoutine(context), history: history, now: canvasToday)
            _ = history.recordBook()
        }))
        return rows
    }

    /// Memoria residente del proceso del simulador, incluida la infraestructura de la prueba.
    static func residentMiB() throws -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let capacity = Int(count)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        try #require(result == KERN_SUCCESS)
        return Double(info.resident_size) / 1_048_576
    }

    @Test("El orden de las series sigue siendo estable al empatar o corregir posiciones")
    func stableOrder() throws {
        let empty = Workout(startedAt: canvasToday, routineName: "Prueba", routineKey: "test", type: .empuje)
        empty.sets = nil
        #expect(empty.sortedSets.isEmpty)
        empty.sets = []
        #expect(empty.sortedSets.isEmpty)
        let single = WorkoutSet()
        empty.sets = [single]
        #expect(empty.sortedSets.first === single)
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let workout = try #require(workouts.first { ($0.sets?.count ?? 0) >= 4 })
        let sets = try #require(workout.sets)
        for (i, set) in sets.enumerated() { set.order = (sets.count - i) % 3 }
        let expected = sets.sorted { $0.order < $1.order }
        #expect(workout.sortedSets.map(\.persistentModelID) == expected.map(\.persistentModelID))
        sets[0].order = -1
        #expect(workout.sortedSets.first === sets[0])
    }

    #if DEBUG
    @Test("Abrir y cerrar no redibuja Inicio ni vuelve a calcular las marcas")
    func sheetsLeaveHomeAlone() async throws {
        let context = try makeContext(), app = AppModel(clock: FixedClock(now: canvasToday))
        let stage = HoyStage()
        let hosted = try Hosted(HoyView().overlay { HoyStageLayer(stage: stage) }
            .environment(\.hoyStage, stage).environment(app).modelContainer(context.container))
        hosted.layout()
        try await Task.sleep(for: .seconds(1))
        hosted.layout()
        let root = HoyView.deckRootPasses, marks = HoyDayLabels.markPasses
        let board = HoyBoard()
        board.tiles["sem"] = .init(rect: CGRect(x: 16, y: 320, width: 160, height: 120), radius: 16)
        stage.open(.week, from: board, tile: "sem")
        for _ in 0..<90 where stage.top?.isResting != true { await HoyFrame.next(); hosted.layout() }
        #expect(stage.top?.isResting == true)
        stage.close()
        for _ in 0..<90 where !stage.panes.isEmpty { await HoyFrame.next(); hosted.layout() }
        #expect(stage.panes.isEmpty)
        #expect(HoyView.deckRootPasses == root)
        #expect(HoyDayLabels.markPasses == marks)
    }

    @Test("Soltar no redibuja Inicio. Al llegar cambia una vez el día de la raíz y la tarjeta no se mueve de nuevo")
    func rootWaitsForDeck() async throws {
        let context = try makeContext(), app = AppModel(clock: FixedClock(now: canvasToday))
        var deck: HoyDeckMotion?, target = 0, select: ((Int) -> Void)?
        var home = HoyView()
        home.inspectDeck = { motion, index, show in
            deck = motion
            target = index
            select = show
        }
        defer { select = nil }
        let hosted = try Hosted(home.environment(app).modelContainer(context.container))
        hosted.layout()
        try await Task.sleep(for: .seconds(1))
        hosted.layout()
        let motion = try #require(deck), show = try #require(select)
        let start = HoyView.deckRootPasses
        let ticket = motion.interrupt()
        motion.destination = target
        await HoyFrame.drawn()
        hosted.layout()
        #expect(HoyView.deckRootPasses == start)
        motion.land(ticket, select: show)
        var swing: CGFloat = 0
        for _ in 0..<12 {
            await HoyFrame.drawn()
            hosted.layout()
            swing = max(swing, abs(motion.shown.drag))
        }
        #expect(HoyView.deckRootPasses == start + 1)
        #expect(swing < 0.05, "La tarjeta ya había llegado: no brinca ni se desliza otra vez")
    }
    #endif

    @Test("Con un historial largo, el primer dibujo de Entrenar no lee ninguna sesión: se leen en segundo plano")
    func firstDrawDoesNotWait() async throws {
        WorkoutDigest.reset()
        defer { WorkoutDigest.reset() }
        let context = try Self.history()
        try context.save()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let hosted = try Hosted(HoyView().environment(app).modelContainer(context.container))
        hosted.layout()
        #expect(WorkoutDigest.cachedCount == 0)
        let finished = try context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }))
        #expect(finished > WorkoutDigest.warmThreshold)
        _ = await Self.waitForHistory(finished) { hosted.layout() }
        #expect(WorkoutDigest.cachedCount >= finished)
    }

    @Test("Lo leído en segundo plano es igual a lo leído al dibujar, y lo corregido mientras tanto no se queda con lo de antes")
    func warmMatchesDirect() async throws {
        WorkoutDigest.reset()
        defer { WorkoutDigest.reset() }
        let context = try Self.history()
        try context.save()
        let workouts = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil },
                                                                  sortBy: [SortDescriptor(\.startedAt)]))
        #expect(WorkoutDigest.needsWarming(workouts))
        let direct = WorkoutDigest.values(of: workouts)
        WorkoutDigest.reset()
        await WorkoutDigest.warm(context.container)
        #expect(!WorkoutDigest.isWarming && !WorkoutDigest.needsWarming(workouts))
        #expect(WorkoutDigest.cachedCount == workouts.count)
        let warmed = WorkoutDigest.values(of: workouts)
        for (a, b) in zip(direct, warmed) {
            #expect(a.id == b.id && a.startedAt == b.startedAt && a.endedAt == b.endedAt && a.duration == b.duration
                    && a.type == b.type && a.sets == b.sets)
        }
        func fresh() -> WorkoutDigest.Timeline { WorkoutDigest.Timeline(workouts: WorkoutDigest.logged(workouts)) }
        #expect(!fresh().entries.isEmpty)
        #expect(WorkoutDigest.timeline(of: workouts).entries == fresh().entries)

        // Una serie corregida y guardada a media lectura.
        WorkoutDigest.reset()
        let reading = Task { await WorkoutDigest.warm(context.container) }
        while !WorkoutDigest.isWarming { await Task.yield() }
        let workout = try #require(workouts.last), set = try #require(workout.sortedSets.first)
        set.reps += 7
        try context.save()
        await reading.value
        #expect(WorkoutDigest.value(of: workout).sets.first?.performance.reps == set.reps)
        #expect(WorkoutDigest.timeline(of: workouts).entries == fresh().entries)

        // Una marca nueva, guardada y sin guardar: los récords ya calculados no se quedan con lo de antes.
        for saves in [true, false] {
            set.weight += 100
            if saves { try context.save() }
            #expect(WorkoutDigest.timeline(of: workouts).entries == fresh().entries)
        }
    }

    @Test("Cinco años de historial con medición de memoria", .enabled(if: ProcessInfo.processInfo.environment["CENIT_RENDIMIENTO"] != nil))
    func fiveYears() async throws {
        WorkoutDigest.reset()
        defer { WorkoutDigest.reset() }
        let initial = try Self.residentMiB()
        let result = try await Self.measure(years: 5)
        #expect(result.workouts >= 1_100)
        #expect(result.sets >= 17_000)
        print("CINCO · \(result.workouts) sesiones · \(result.sets) series · memoria inicial \(initial) MiB")
        for row in result.rows { print(String(format: "CINCO · %@ · %.1f ms", row.name, Self.ms(row.duration))) }
        let open = try #require(result.rows.first { $0.name == "Abrir Entrenar" })
        let pause = try #require(result.rows.first { $0.name == "Pausa más larga mientras tanto" })
        #expect(pause.duration < Self.pauseBudget, "Al aparecer Cómo vas la pantalla se detuvo \(Self.ms(pause.duration)) ms")
        #expect(open.duration < Self.openHoyBudget, "Abrir Entrenar con cinco años tardó \(Self.ms(open.duration)) ms")
    }

    @Test("Dos años de historial: ≈ 400 sesiones y ≈ 8 000 series; abrir Entrenar no pasa del umbral")
    func openHoyWithTwoYears() async throws {
        WorkoutDigest.reset()
        defer { WorkoutDigest.reset() }
        let result = try await Self.measure()
        #expect(result.workouts >= 450)
        #expect(result.sets >= 7_000)
        if ProcessInfo.processInfo.environment["CENIT_RENDIMIENTO"] != nil {
            print("RENDIMIENTO · \(result.workouts) sesiones · \(result.sets) series")
            for row in result.rows { print(String(format: "RENDIMIENTO · %@ · %.1f ms", row.name, Self.ms(row.duration))) }
        }
        let open = try #require(result.rows.first { $0.name == "Abrir Entrenar" })
        #expect(open.duration < Self.openHoyBudget, "Abrir Entrenar tardó \(Self.ms(open.duration)) ms")
    }
}
