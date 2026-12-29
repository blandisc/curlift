import Testing
import Foundation
import SwiftUI
import SwiftData
import UIKit
import CenitCore
import CenitDesign
@testable import Cenit

/// La sesión de hoy del diseño (Empuje B de 9:41 a 10:37, 100 × 6 y 34 × 10), guardada como al terminar.
@MainActor
private func finishTodayPush(_ context: ModelContext) throws -> Workout {
    let app = AppModel(clock: FixedClock(now: canvasToday))
    DemoScreen.fin.prepare(app: app, context: context, today: canvasToday)
    let start = canvasToday
    let workouts = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.startedAt == start }))
    return try #require(workouts.first { $0.endedAt != nil })
}

@MainActor
private func finished(_ context: ModelContext) throws -> [Workout] {
    try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt != nil }, sortBy: [SortDescriptor(\.startedAt)]))
}

@MainActor
private func lastWeekPush(_ context: ModelContext) throws -> Workout {
    let key = Seed.pushKey
    let start = canvasToday
    let pushes = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.routineKey == key && $0.startedAt < start },
                                                            sortBy: [SortDescriptor(\.startedAt)]))
    return try #require(pushes.last)
}

@MainActor
@Suite("Progreso: los cálculos con lo guardado")
struct ProgresoDataTests {
    @Test("Tu fuerza sube con el historial sembrado y suma press banca, sentadilla, peso muerto y dominadas")
    func strength() throws {
        let context = try makeContext()
        _ = try finishTodayPush(context)
        let data = ProgresoData(now: canvasToday.addingTimeInterval(56 * 60), period: .month, workouts: try finished(context), goal: 10)
        #expect(data.strength.lifts == ["bench-press", "squat", "deadlift", "pull-up"])
        let change = try #require(data.strength.change)
        #expect(change > 0)
        #expect(data.strengthNumber.hasPrefix("+"))
        #expect(data.strengthSentence.contains("press banca"))
        #expect(data.curveLabels.last == String(localized: "hoy"))
        #expect(data.strengthAccessibility.hasPrefix("Tu fuerza subió"))
    }

    @Test("Los básicos y su promedio parten del mismo día, aunque la sentadilla tenga una semana más de historial")
    func liftsStartTogether() throws {
        let context = try makeContext()
        let library = try context.fetch(FetchDescriptor<Exercise>())
        func workout(_ key: String, daysAgo: Int, _ weight: Double) throws -> Workout {
            let exercise = try #require(library.first { $0.key == key })
            let start = canvasToday.addingTimeInterval(-Double(daysAgo) * 86_400)
            let workout = Workout(startedAt: start, routineName: "Prueba", routineKey: "prueba", type: .pierna)
            workout.endedAt = start.addingTimeInterval(3_600)
            context.insert(workout)
            let log = SetLog(ref: SetRef(slot: key, index: 0), exerciseID: key, kind: .normal, side: .both,
                             performance: SetPerformance(weight: weight, reps: 5), completedAt: start)
            let set = WorkoutSet(order: 0, exercise: exercise, log: log, target: nil)
            context.insert(set)
            set.workout = workout
            return workout
        }
        // La sentadilla empieza una semana antes y sube en esa semana: contada desde ahí, su cambio sale más grande.
        let workouts = try [workout("squat", daysAgo: 42, 100), workout("squat", daysAgo: 35, 110), workout("bench-press", daysAgo: 35, 80),
                            workout("squat", daysAgo: 3, 121), workout("bench-press", daysAgo: 3, 88)]
        try context.save()
        let data = ProgresoData(now: canvasToday, period: .threeMonths, workouts: workouts, goal: 10)
        let strands = StrandsMemo().strands(data: data, workouts: workouts, now: canvasToday)
        #expect(strands.count == 2)
        for strand in strands {
            #expect(strand.points.map(\.date) == data.strength.points.map(\.date))
            #expect(abs(strand.change - 0.1) < 0.005)
        }
    }

    @Test("Récords recientes: el de hoy primero (el último de la sesión: press inclinado 34 × 10)")
    func recentRecords() throws {
        let context = try makeContext()
        _ = try finishTodayPush(context)
        let data = ProgresoData(now: canvasToday.addingTimeInterval(56 * 60), period: .threeMonths, workouts: try finished(context), goal: 10)
        let first = try #require(data.records.first)
        #expect(data.name(of: first.exerciseID) == "Press inclinado")
        #expect(data.value(first) == "2× 34 kg · 10 reps")
        #expect(data.when(first.date) == String(localized: "hoy", comment: "Récord de hoy"))
        #expect(first.kind == .empuje)
        #expect(data.records.count <= ProgresoData.recentCount)
    }

    @Test("Series por semana: seis músculos, promedio del periodo, con la raya en el mínimo de las metas")
    func weeklySets() throws {
        let context = try makeContext()
        let workouts = try finished(context)
        let data = ProgresoData(now: canvasToday, period: .month, workouts: workouts, goal: 10)
        #expect(data.weeklyRows.map(\.id) == MuscleRegion.allCases.map(\.rawValue))
        // A mano: series de trabajo de pecho en el último mes ÷ semanas.
        let start = ProgressPeriod.month.start(endingAt: canvasToday, firstDate: workouts.first?.startedAt, calendar: WeekPlan.calendar)
        let chest = workouts.filter { $0.startedAt >= start }.flatMap(\.sortedSets)
            .filter { $0.kind.isWorking && $0.exercise?.muscle.region == .chest }.count
        let weeks = canvasToday.timeIntervalSince(start) / (7 * 24 * 3600)
        let row = try #require(data.weekly.rows.first { $0.muscle == .chest })
        #expect(abs(row.perWeek - Double(chest) / weeks) < 1e-9)
        #expect(data.weeklyScale >= 20)
        #expect(data.weeklyRows.first { $0.id == "core" }?.type == .full)
    }

    @Test("La cabecera dice desde cuándo y cuántas sesiones")
    func header() throws {
        let context = try makeContext()
        let workouts = try finished(context)
        let data = ProgresoData(now: canvasToday, period: .all, workouts: workouts, goal: 10)
        #expect(data.sessionCount == workouts.count)
        #expect(data.headerLine.contains("\(workouts.count) sesiones"))
    }

    @Test("La demo del canvas: 214 sesiones desde marzo de 2024")
    func demoHistory() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.progreso.prepare(app: app, context: context, today: canvasToday)
        // Tu progreso vive en Entrenar.
        #expect(app.tab == .entrenar)
        let workouts = try finished(context)
        #expect(workouts.count == ProgresoDemo.totalSessions)
        let data = ProgresoData(now: app.now, period: .threeMonths, workouts: workouts, goal: 10)
        #expect(data.headerLine == "Desde marzo de 2024 · 214 sesiones")
        #expect(data.records.first.map { data.name(of: $0.exerciseID) } == "Press inclinado")
    }
}

@MainActor
@Suite("Historial agrupado")
struct HistorialDataTests {
    @Test("Historial conserva las marcas al buscar y las renueva al cambiar una serie sin añadir sesiones")
    func recordsAfterEdit() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        let before = WorkoutDigest.timeline(of: workouts).recordCounts
        #expect(!before.isEmpty)
        #expect(WorkoutDigest.timeline(of: workouts).recordCounts == before)
        let all = HistorialData(workouts: workouts, routines: [], query: "", now: canvasToday)
        let name = try #require(all.items.first?.name)
        let filtered = HistorialData(workouts: workouts, routines: [], query: name, now: canvasToday)
        #expect(!filtered.items.isEmpty)
        #expect(filtered.items.count < all.items.count)
        for item in filtered.items {
            #expect(item.records == before[item.id, default: 0])
        }
        for workout in workouts {
            for set in workout.sortedSets { set.reps = 0 }
        }
        try context.save()
        let edited = ProgresoData.logged(workouts)
        let after = WorkoutDigest.timeline(of: workouts).recordCounts
        #expect(after != before)
        #expect(after == RecordTimeline(workouts: edited).recordCounts)
        #expect(WorkoutDigest.timeline(of: []).entries.isEmpty)
    }

    @Test("Por mes, lo más nuevo primero, con sus récords y los totales")
    func groups() throws {
        let context = try makeContext()
        let today = try finishTodayPush(context)
        let workouts = try finished(context)
        let data = HistorialData(workouts: workouts, routines: try context.fetch(FetchDescriptor<Routine>()), query: "", now: canvasToday)
        let first = try #require(data.groups.first)
        #expect(data.monthName(first.start) == "Octubre")
        #expect(first.items.first?.id == today.persistentModelID)
        #expect(first.items.first?.records == 2)
        #expect(first.items.first?.meta == "56 min · 19 series")
        #expect(data.groups.flatMap(\.items).count == workouts.count)
        let dates = data.groups.flatMap(\.items).map(\.date)
        #expect(dates == dates.sorted(by: >))
        #expect(data.totals.hasPrefix("\(workouts.count) sesiones"))
        // De otro año, con el año.
        let lastYear = try #require(WeekPlan.calendar.date(from: DateComponents(year: 2025, month: 9, day: 1)))
        #expect(data.monthName(lastYear) == "Septiembre de 2025")
    }

    @Test("El nombre de un ejercicio encuentra sus sesiones y conserva sus récords")
    func exerciseSearch() throws {
        let context = try makeContext()
        let workouts = try finished(context)
        let exercise = try #require(workouts.first?.sets?.first?.exercise)
        let all = HistorialData(workouts: workouts, routines: [], query: "", now: canvasToday)
        let results = HistorialData(workouts: workouts, routines: [], query: exercise.name,
                                    now: canvasToday, exercises: [exercise])
        let matching = Set(workouts.filter { workout in
            workout.sets?.contains { $0.exercise?.key == exercise.key } == true
        }.map(\.persistentModelID))
        let expected = all.items.filter { matching.contains($0.id) || $0.name.localizedStandardContains(exercise.name) }
        #expect(!matching.isEmpty)
        #expect(results.items.map(\.id) == expected.map(\.id))
        #expect(results.items.map(\.records) == expected.map(\.records))
        #expect(results.totals == all.totals)
    }

    @Test("Buscar filtra por rutina; los totales siguen siendo de todo")
    func search() throws {
        let context = try makeContext()
        let workouts = try finished(context)
        let data = HistorialData(workouts: workouts, routines: try context.fetch(FetchDescriptor<Routine>()), query: "pier", now: canvasToday)
        #expect(!data.items.isEmpty)
        #expect(data.items.allSatisfy { $0.name == "Pierna" })
        #expect(data.totals.hasPrefix("\(workouts.count) sesiones"))
    }
}

@MainActor
@Suite("Sesión pasada")
struct PastSessionAppTests {
    @Test func repeatUsesPastExercisesAfterTheTemplateChanges() throws {
        let context = try makeContext()
        let past = try lastWeekPush(context)
        let old = PastSession.session(of: past)
        let template = try pushRoutine(context)
        let original = try #require(template.sortedItems.first)
        let replacement = try #require(template.sortedItems.last?.exercise)
        template.name = "Rutina renombrada"
        original.exercise = replacement
        try context.save()
        let repeated = SessionModel(repeating: past, context: context, clock: FixedClock(now: canvasToday))
        #expect(repeated.session.exercises.map(\.exerciseID) == old.exercises.map(\.exerciseID))
        // El título sigue el nombre vigente de la rutina, igual que en Historial.
        #expect(repeated.session.routineName == template.localizedName)
        let sets = try #require(repeated.session.exercises.first?.sets)
        #expect(sets.filter(\.kind.isWorking).map(\.weight) == [97.5, 97.5, 97.5, 97.5])
        #expect(repeated.session.exercises.first?.exerciseID != replacement.key)
    }

    @Test("El resumen de una sesión sembrada se arma con sus series, sin datos de pulso")
    func seededSummary() throws {
        let context = try makeContext()
        let workout = try lastWeekPush(context)
        #expect(workout.session == nil)
        let summary = PastSession.summary(of: workout, all: try finished(context), routines: try context.fetch(FetchDescriptor<Routine>()))
        #expect(summary.routineName == "Empuje B")
        #expect(summary.workingSetsDone == 19)
        #expect(!summary.endedEarly)
        #expect(summary.health?.averageHeartRate == nil)
        #expect(FinView.figure(nil, mode: .past) == "–")
    }

    @Test("Repetir crea la sesión con la misma rutina, los mismos ejercicios y los pesos de esa vez")
    func repeatSession() throws {
        let context = try makeContext()
        let past = try lastWeekPush(context)
        let clock = FixedClock(now: canvasToday)
        let model = SessionModel(repeating: past, context: context, clock: clock)
        let session = model.session
        #expect(session.routineID == Seed.pushKey)
        #expect(session.routineName == "Empuje B")
        #expect(session.logs.isEmpty)
        #expect(session.startedAt == canvasToday)
        #expect(session.exercises.map(\.exerciseID) == ["bench-press", "incline-db-press", "lateral-raise", "face-pull", "dips", "triceps-pushdown"])
        // Los pesos y reps de esa vez (las elevaciones laterales, 15, 15 y 13).
        let bench = try #require(session.exercises.first)
        #expect(bench.sets.filter(\.kind.isWorking).map(\.weight) == [97.5, 97.5, 97.5, 97.5])
        let lateral = try #require(session.exercises.first { $0.exerciseID == "lateral-raise" })
        #expect(lateral.sets.map(\.reps) == [15, 15, 13])
        // Se guarda como un entrenamiento nuevo, abierto, de esa rutina.
        let start = canvasToday
        let open = try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil && $0.startedAt == start }))
        #expect(open.count == 1)
        #expect(open.first?.routineKey == Seed.pushKey)
        #expect(open.first?.session?.exercises.count == 6)
    }

    @Test("Repetir desde la app abre la sesión (y no empieza otra si ya hay una)")
    func repeatFromApp() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let past = try lastWeekPush(context)
        app.repeatSession(past, context: context)
        let first = try #require(app.session)
        #expect(app.isSessionPresented)
        app.minimize()
        app.repeatSession(past, context: context)
        #expect(app.session === first)
        #expect(app.isSessionPresented)
    }

    @Test("Editar una serie pasada recalcula el récord (origen manual)")
    func editRecomputesRecords() throws {
        let context = try makeContext()
        let today = try finishTodayPush(context)
        let routines = try context.fetch(FetchDescriptor<Routine>())
        var summary = PastSession.summary(of: today, all: try finished(context), routines: routines)
        #expect(summary.highlights.map(\.name) == ["Press banca", "Press inclinado"])
        #expect(summary.highlights.first?.previous == SetPerformance(weight: 97.5, reps: 6))
        // La semana pasada, una serie de press banca pasa a 100 × 6: hoy ya no es récord (un empate no cuenta).
        let past = try lastWeekPush(context)
        let pastSession = PastSession.session(of: past)
        let bench = try #require(pastSession.exercises.first { $0.exerciseID == "bench-press" })
        let ref = SetRef(slot: bench.id, index: 2)
        PastSession.editSet(ref, of: past, weight: 100, reps: 6, effort: .hard, context: context)
        let edited = try #require(PastSession.workoutSet(for: ref, in: past))
        #expect(edited.performance == SetPerformance(weight: 100, reps: 6))
        #expect(edited.repSource == .manual)
        #expect(edited.rpe == EffortLevel.hard.rpe)
        summary = PastSession.summary(of: today, all: try finished(context), routines: routines)
        #expect(summary.highlights.map(\.name) == ["Press inclinado"])
        // Y en el Historial, la sesión de hoy queda con un récord.
        let data = HistorialData(workouts: try finished(context), routines: routines, query: "", now: canvasToday)
        #expect(data.groups.first?.items.first?.records == 1)
    }

    @Test("Editar una serie de la sesión guardada pasa por editLog con origen manual")
    func editStoredSession() throws {
        let context = try makeContext()
        let today = try finishTodayPush(context)
        let session = try #require(today.session)
        let ref = try #require(session.logs.first { $0.exerciseID == "incline-db-press" }?.ref)
        PastSession.editSet(ref, of: today, weight: 32, reps: 10, effort: nil, context: context)
        let updated = try #require(today.session?.log(ref))
        #expect(updated.performance == SetPerformance(weight: 32, reps: 10))
        #expect(updated.source == .manual)
        let summary = PastSession.summary(of: today, all: try finished(context), routines: try context.fetch(FetchDescriptor<Routine>()))
        // Las otras dos series siguen en 34 × 10: el récord se queda.
        #expect(summary.highlights.contains { $0.name == "Press inclinado" })
        #expect(summary.exercises.first { $0.exerciseID == "incline-db-press" }?.sets.first?.performance == SetPerformance(weight: 32, reps: 10))
    }

    @Test("Borrar una sesión la quita del historial y recalcula los récords de las siguientes")
    func deleteRecomputesRecords() throws {
        let context = try makeContext()
        let today = try finishTodayPush(context)
        let routines = try context.fetch(FetchDescriptor<Routine>())
        let before = try finished(context).count
        PastSession.delete(try lastWeekPush(context), context: context)
        #expect(try finished(context).count == before - 1)
        let summary = PastSession.summary(of: today, all: try finished(context), routines: routines)
        // Sin los 97.5 × 6 de la semana pasada, el "antes" del press banca es el de hace dos semanas (95 × 6).
        let bench = try #require(summary.highlights.first { $0.name == "Press banca" })
        #expect(bench.previous == SetPerformance(weight: 95, reps: 6))
    }

    @Test("Compartir: el resumen en texto con la rutina, las cifras y los récords")
    func shareText() throws {
        let context = try makeContext()
        let today = try finishTodayPush(context)
        let summary = PastSession.summary(of: today, all: try finished(context), routines: try context.fetch(FetchDescriptor<Routine>()))
        let text = PastSession.shareText(summary, bodyweightIDs: [])
        #expect(text.hasPrefix("Empuje B · jueves 22 de octubre"))
        #expect(text.contains("56 min · 19 series"))
        #expect(text.contains("Press banca 100 kg · 6 reps"))
        #expect(PastSession.dayLine(canvasToday) == "Jueves 22 de octubre")
    }
}

/// Progreso, el Historial y la sesión pasada a 820 pt (tamaño regular, lado a lado) y en AX3.
/// Con `TEST_RUNNER_CENIT_CAPTURE_DIR=/ruta` guarda las imágenes.
@MainActor
@Suite("Progreso en tamaño regular y AX3", .serialized)
struct ProgresoLayoutTests {
    func render<V: View>(_ view: V, name: String, size: CGSize, regular: Bool, style: UIUserInterfaceStyle = .light) throws -> UIImage {
        let host = UIHostingController(rootView: view)
        host.traitOverrides.horizontalSizeClass = regular ? .regular : .compact
        host.traitOverrides.userInterfaceStyle = style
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
            try data.write(to: URL(fileURLWithPath: dir).appending(path: "progreso-\(name).png"))
        }
        return image
    }

    @Test func screens() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        DemoScreen.progreso.prepare(app: app, context: context, today: canvasToday)
        let today = try #require(try finished(context).last)
        let wide = CGSize(width: 820, height: 1180)
        let tall = CGSize(width: 402, height: 2400)
        func root<V: View>(_ view: V) -> some View { view.environment(app).modelContainer(context.container) }
        #expect(try render(root(HoyView()), name: "inicio-820", size: wide, regular: true).size == wide)
        #expect(try render(root(HistorialView(onBack: {}, onOpen: { _ in })), name: "historial-820", size: wide, regular: true).size == wide)
        _ = try render(root(HistorialView(onBack: {}, onOpen: { _ in })), name: "historial-820-oscuro", size: wide, regular: true, style: .dark)
        _ = try render(root(HoyView().dynamicTypeSize(.accessibility3)), name: "inicio-ax3", size: tall, regular: false)
        _ = try render(root(HistorialView(onBack: {}, onOpen: { _ in }).dynamicTypeSize(.accessibility3)), name: "historial-ax3",
                       size: tall, regular: false)
        _ = try render(root(PastSessionView(workout: today).dynamicTypeSize(.accessibility3)), name: "sesion-pasada-ax3",
                       size: CGSize(width: 402, height: 2400), regular: false)
        _ = try render(root(PastSessionMenu(title: "Empuje B", date: "Jueves 22 de octubre", shareText: "", onAction: { _ in })
                            .dynamicTypeSize(.accessibility3).background(CenitColor.sheet)),
                       name: "menu-ax3", size: CGSize(width: 402, height: 1400), regular: false, style: .dark)
    }
}
