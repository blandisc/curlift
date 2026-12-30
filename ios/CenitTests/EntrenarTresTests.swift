import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

@MainActor
private func hoy(_ context: ModelContext, offset: Int = 0) throws -> HoyData {
    HoyData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
            workouts: try context.fetch(FetchDescriptor<Workout>()), weekOffset: offset,
            swaps: try context.fetch(FetchDescriptor<DaySwap>(sortBy: [SortDescriptor(\.createdAt)])).map(\.value))
}

/// Entrenar en dos pestañas (antes tres; Progreso vive dentro de Entrenar).
@MainActor
@Suite("Entrenar en dos pestañas")
struct EntrenarTresTests {
    @Test func nextRoutineDayWraps() {
        #expect(RoutinesData.nextWeekday([1, 3], from: 7) == 1)
        #expect(RoutinesData.nextWeekday([1, 3], from: 3) == 3)
        #expect(RoutinesData.nextWeekday([], from: 2) == nil)
    }

    @Test("Ver todas empuja Rutinas y programas dentro de la pila de Entrenar")
    func seeAllOpensRoutines() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.tab = .biblioteca
        HoyActions(app: app, context: context).allRoutines()
        #expect(app.tab == .entrenar)
        #expect(app.entrenarRoute == .routines)
        #expect(AppTab.allCases.count == 2)
    }

    // MARK: Equilibrio

    @Test("El equilibrio cuenta las series que el plan de la semana le da a cada músculo; Rápido sin día no suma")
    func planBalance() throws {
        let context = try makeContext()
        let data = try hoy(context)
        let balance = data.balance(goal: 10)
        let routines = try context.fetch(FetchDescriptor<Routine>())
        // A mano: cada rutina del plan, tantas veces como días tiene esta semana.
        var expected: [MuscleRegion: Int] = [:]
        for (_, key) in data.plan {
            guard let routine = routines.first(where: { $0.key == key }) else { continue }
            for item in routine.sortedItems {
                // En medias series: 2 al principal y 1 a los que ayudan.
                guard let exercise = item.exercise, let main = exercise.muscle.region else { continue }
                expected[main, default: 0] += item.workingSetCount * 2
                for helper in Set(exercise.secondaryMuscles.compactMap(\.region)).subtracting([main]) { expected[helper, default: 0] += item.workingSetCount }
            }
        }
        for region in MuscleRegion.allCases { #expect(balance.count(region) == expected[region, default: 0], "\(region)") }
        #expect(!data.plan.values.contains(Seed.quickKey))
        #expect(balance.shortMuscles == MuscleRegion.allCases.filter { expected[$0, default: 0] < 20 })
    }

    // MARK: Asignar un descanso

    @Test("Tocar un descanso: solo hoy o lo que viene; ni días hechos, ni con rutina, ni semanas pasadas")
    func canAssignRules() throws {
        let context = try makeContext()
        let data = try hoy(context)
        #expect(data.days[4].kind == .rest && data.canAssign(4), "El viernes")
        #expect(data.canAssign(6), "El domingo")
        #expect(!data.canAssign(3), "Hoy tiene Empuje B")
        #expect(!data.canAssign(0), "El lunes está hecho")
        #expect(!(try hoy(context, offset: -1)).canAssign(4), "La semana pasada")
        #expect(try hoy(context, offset: 1).canAssign(4), "El viernes que viene")
    }

    @Test("Asignar una rutina al viernes vale solo esa semana; Entrenar y Progreso la respetan")
    func assignOnlyThisWeek() throws {
        let context = try makeContext()
        let before = try hoy(context)
        let options = before.assignmentOptions(goal: 10)
        #expect(options.count == (try context.fetchCount(FetchDescriptor<Routine>())))
        let first = try #require(options.first)
        // Cada una dice solo sus minutos.
        #expect(first.hint == "\(first.routine.estimatedMinutes) min")
        DaySwap.assign(weekStart: before.weekStart, weekday: 5, routineKey: first.routine.key, in: context)
        let stored = try #require(try context.fetch(FetchDescriptor<DaySwap>()).first)
        #expect(stored.isAssignment && stored.fromWeekday == 0 && stored.toWeekday == 5)

        let after = try hoy(context)
        #expect(after.days[4].kind == .planned && after.days[4].routineKey == first.routine.key)
        #expect(!after.canAssign(4))
        let next = try hoy(context, offset: 1)
        #expect(next.days[4].kind == .rest, "La semana que viene sigue en descanso")

        // Progreso (Esta semana) dice lo mismo.
        let week = TrainingWeekData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>()),
                                    workouts: try context.fetch(FetchDescriptor<Workout>()), goals: .init(),
                                    swaps: try context.fetch(FetchDescriptor<DaySwap>()).map(\.value))
        #expect(week.weekPlan[5]?.map(\.key) == [first.routine.key])
        #expect(week.progress(.workouts).pendingWeekdays.contains(5))
        // Mover después ese día también funciona (los cambios se aplican en orden).
        DaySwap.record(weekStart: before.weekStart, from: 5, to: 7, in: context)
        let moved = try hoy(context)
        #expect(moved.days[4].kind == .rest && moved.days[6].routineKey == first.routine.key)
    }

    // MARK: El orden de las rutinas

    @Test("Ordenar arrastrando guarda el lugar de cada rutina; las nuevas van al final")
    func routineOrder() throws {
        let context = try makeContext()
        let stored = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        #expect(Routine.ordered(stored).map(\.key) == stored.map(\.key), "Sin acomodar: por fecha de creación")
        let reversed = Array(stored.reversed())
        Routine.saveOrder(reversed, context: context)
        let reloaded = try context.fetch(FetchDescriptor<Routine>())
        #expect(Routine.ordered(reloaded).map(\.key) == reversed.map(\.key))
        #expect(reloaded.allSatisfy { $0.sortOrder > 0 })
        let fresh = Routine(key: "nueva", name: "Nueva", nameEN: "New", type: .full, estimatedMinutes: 30)
        context.insert(fresh)
        #expect(Routine.ordered(try context.fetch(FetchDescriptor<Routine>())).last?.key == "nueva")
    }

    @Test("Rutinas y programas: el resumen y lo que dice cada rutina sin día")
    func routinesData() throws {
        let context = try makeContext()
        let routines = Routine.ordered(try context.fetch(FetchDescriptor<Routine>()))
        let data = RoutinesData(routines: routines)
        #expect(data.summary == "\(routines.count) rutinas · \(data.trainingDays) días a la semana")
        let quick = try #require(routines.first { $0.key == Seed.quickKey })
        #expect(data.meta(quick) == "\(quick.estimatedMinutes) min · cuando quieras")
        let push = try #require(routines.first { $0.key == Seed.pushKey })
        #expect(data.meta(push) == "\(push.estimatedMinutes) min")
        // La primera palabra completa (QA: "Pie", "Tir" no se entendían).
        #expect(RoutineDetailData.shortName("Pierna") == "Pierna" && RoutineDetailData.shortName("Tirón A") == "Tirón"
                && RoutineDetailData.shortName("Full body") == "Full")
    }

    // MARK: Tu programa

    @Test("La fila Tu programa: semana 6 de 12, la escalera y la descarga; sin programa, no sale")
    func programTile() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        #expect(HoyProgress.programTile(nil, workouts: workouts, now: canvasToday) == nil)
        ProgramDemo.prepare(context: context, today: canvasToday)
        let enrolled = try #require(ProgramStore.active(in: context))
        let tile = try #require(HoyProgress.programTile(enrolled, workouts: try context.fetch(FetchDescriptor<Workout>()), now: canvasToday))
        #expect(tile.week == 6 && tile.weeks == 12)
        #expect(tile.steps.count == 12)
        #expect(tile.steps.prefix(5).allSatisfy { $0.state == .done })
        #expect(tile.steps[5].state == .current)
        #expect(tile.steps[7].state == .deload)
        #expect(tile.note == "Descarga en la 8")
        #expect(tile.detail == "Semana 6 de 12 · Descarga en la 8")
    }

    @Test("Tu programa: la frase de la escalera y la fecha de fin")
    func programSentence() throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        let enrolled = try #require(ProgramStore.active(in: context))
        let data = ProgramData(program: try #require(enrolled.program), mode: .active(enrolled), now: canvasToday,
                               routines: try context.fetch(FetchDescriptor<Routine>()),
                               workouts: try context.fetch(FetchDescriptor<Workout>()), exercises: try context.fetch(FetchDescriptor<Exercise>()))
        let end = try #require(data.endDate)
        #expect(WeekPlan.mondayBasedWeekday(end) == 7, "El domingo de la última semana")
        #expect(data.ladderSentence(long: false).hasPrefix("La carga sube salvo en las semanas de descarga: 8."))
        #expect(data.ladderSentence(long: true).contains("La 8 es de descarga: menos peso para llegar fresco."))
        let sample = ProgramData(program: RetiredPrograms.wendler, mode: .preview, now: canvasToday,
                                 routines: [], workouts: [], exercises: [])
        let weeks = ["4", "8", "12"].formatted(.list(type: .and))
        #expect(sample.ladderSentence(long: true).contains("descarga: \(weeks). La 4 es de descarga"))
        #expect(data.stageKicker.hasPrefix("Tu programa · "))
        // Cómo sube: el camino sale de la proyección del programa (sin proyección, la sección no muestra barra).
        for row in data.ruleRows { if let path = row.path { #expect(path.end > path.start && (0...1).contains(path.fraction)) } }
    }
}
