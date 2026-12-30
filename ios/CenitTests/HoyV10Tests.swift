import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

@MainActor
private func data(_ context: ModelContext, offset: Int = 0) throws -> HoyData {
    HoyData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
            workouts: try context.fetch(FetchDescriptor<Workout>()), weekOffset: offset,
            swaps: try context.fetch(FetchDescriptor<DaySwap>(sortBy: [SortDescriptor(\.createdAt)])).map(\.value))
}

/// Hoy v10: la semana en pistas, mover un día, la tarjeta y "Cómo vas".
@MainActor
@Suite("Hoy v10")
struct HoyV10Tests {
    @Test("La tarjeta de hoy dice los tres músculos principales de la rutina")
    func muscles() throws {
        let context = try makeContext()
        #expect(HoyData.muscles(of: try pushRoutine(context)) == "Pecho · hombro · tríceps")
    }

    @Test("Con rutinas sin día, hoy se elige; solo es descanso si tu semana lo pone")
    func routinesWithoutDays() throws {
        let context = try makeContext()
        #expect(!(try data(context)).choosesDaily, "Con días asignados, un día libre es descanso")
        for routine in try context.fetch(FetchDescriptor<Routine>()) { routine.weekdays = [] }
        let open = try data(context)
        #expect(open.days[open.todayIndex].routineKey == nil)
        #expect(open.choosesDaily, "Sin días no hay descanso planeado")
        #expect(HoyCard.openDay(choosesDaily: open.choosesDaily).title != String(localized: "Descanso"))
        for routine in try context.fetch(FetchDescriptor<Routine>()) { context.delete(routine) }
        #expect(!(try data(context)).choosesDaily, "Sin rutinas manda la invitación a crear la primera")
    }

    @Test("Deslizar: la semana pasada sale del historial y la que viene del plan")
    func otherWeeks() throws {
        let context = try makeContext()
        let past = try data(context, offset: -1)
        #expect(!past.isCurrentWeek)
        #expect(past.days.filter { $0.kind == .done }.count >= 4, "Lunes, martes, miércoles, jueves y sábado del historial")
        #expect(!past.days.contains { $0.kind == .planned || $0.kind == .today })
        let next = try data(context, offset: 1)
        #expect(next.days.allSatisfy { $0.kind == .planned || $0.kind == .rest })
        #expect(next.days[3].routineKey == Seed.pushKey, "El jueves que viene toca Empuje B")
        #expect(next.days.first.map { WeekPlan.calendar.isDate($0.date, inSameDayAs: next.weekStart) } == true)
        // Un día hecho trae lo que duró.
        #expect(past.days.first { $0.kind == .done }?.minutes != nil)
    }

    @Test("Mover hoy al viernes intercambia solo esa semana; nunca a un día que pasó")
    func moveDay() throws {
        let context = try makeContext()
        let before = try data(context)
        let today = before.todayIndex
        #expect(before.days[today].kind == .today && before.days[today].routineKey == Seed.pushKey)
        #expect(before.canMove(from: today, to: 4), "El viernes es descanso")
        #expect(!before.canMove(from: today, to: 0), "El lunes ya pasó")
        #expect(!before.canMove(from: 4, to: 5), "El viernes no tiene rutina")
        DaySwap.record(weekStart: before.weekStart, from: 4, to: 5, in: context)
        let after = try data(context)
        #expect(after.days[today].kind == .rest)
        #expect(after.days[4].kind == .planned && after.days[4].routineKey == Seed.pushKey)
        // La semana que viene sigue con su plan.
        #expect(try data(context, offset: 1).days[3].routineKey == Seed.pushKey)
        // Otro intercambio: viernes ↔ sábado (Tirón A).
        DaySwap.record(weekStart: before.weekStart, from: 5, to: 6, in: context)
        let twice = try data(context)
        #expect(twice.days[4].routineKey == Seed.pullKey && twice.days[5].routineKey == Seed.pushKey)
        // Ni fuera de esta semana.
        #expect(!(try data(context, offset: 1)).canMove(from: 3, to: 4))
    }

    @Test("El resumen de récords coincide con el historial completo aunque el último sea de otro mes")
    func compactRecordSummary() throws {
        let context = try makeContext()
        let all = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        for now in [canvasToday, canvasToday.addingTimeInterval(95 * 86400), canvasToday.addingTimeInterval(-365 * 86400)] {
            let finished = all.filter { $0.endedAt != nil && $0.startedAt <= now }
            let timeline = RecordTimeline(workouts: ProgresoData.logged(finished))
            let actual = ProgresoData(now: now, period: .threeMonths, workouts: all, goal: 10)
            #expect(actual.latestHighlight == timeline.highlights().first)
            #expect(actual.recordCount == timeline.highlights(since: actual.start).count)
        }
    }

    @Test("Récords: la tarjeta, su ficha y Tus récords dicen el mismo número, del mismo periodo, y un mes nunca tiene más")
    func oneRecordCount() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        for now in [canvasToday, canvasToday.addingTimeInterval(60 * 86400), canvasToday.addingTimeInterval(200 * 86400)] {
            let data = HoyProgress(now: now, routines: [], workouts: workouts, goal: nil).progreso
            let onTile = data.recordCount
            let all = RecordsData(workouts: workouts, period: .threeMonths, now: now)
            #expect(onTile == all.all.count)
            #expect(onTile >= all.rows(.thisMonth).count)
            #expect(data.recordsLine == (onTile > 0 ? String(localized: "\(onTile) récords en 3 meses") : nil))
            #expect((data.records.first ?? data.latestHighlight) != nil, "Con récords de antes, se sabe cuál fue el último")
        }
        // Hay más récords de los que caben en la lista: contar la lista sería el error de antes.
        let data = ProgresoData(now: canvasToday, period: .threeMonths, workouts: workouts, goal: 10)
        #expect(data.recordCount > ProgresoData.recentCount)
    }

    @Test("Racha: su hoja cuenta contra la misma meta con la que se gana la racha, y dice que habla de la meta")
    func streakGoalIsOne() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>())
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let week = TrainingWeekData(now: canvasToday, routines: routines, workouts: workouts, goals: .init())
        // Con meta propia y sin meta (entonces vale lo planeado): la hoja decía siempre 5.
        for goal in [3, 7, nil] as [Int?] {
            let progress = HoyProgress(now: canvasToday, routines: routines, workouts: workouts, goal: goal)
            let toward = progress.towardGoal(week)
            #expect(Int(toward.goal) == progress.streaks.goal)
            #expect(Int(toward.done) == progress.streaks.counts.last)
            let done = Int(toward.done), of = progress.streaks.goal
            #expect(HoyProgress.goalLine(toward) == inRunLanguage("\(done) de \(of) para tu meta de esta semana", en: "\(done) of \(of) toward your goal this week"))
        }
    }

    @Test("Tu fuerza y Peso: lo que dice la ficha es lo que dice su hoja al abrir")
    func sameNumberInside() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let data = ProgresoData(now: canvasToday, period: .threeMonths, workouts: workouts, goal: 10)
        // Con cinco semanas de historial, ni lo que se ve ni la voz dicen «en 3 meses».
        #expect(data.strengthSpan.hasPrefix(inRunLanguage("desde el", en: "since")))
        #expect(data.strengthAccessibility.hasSuffix(data.strengthSpan))
        let day: TimeInterval = 86_400
        for last in [78.0, 80.02, 82.4] {
            let readings = [BodyMassReading(date: canvasToday.addingTimeInterval(-day * 30), kilograms: 80),
                            BodyMassReading(date: canvasToday, kilograms: last)]
            let tile = BodyWeightSummary.make(health: readings, own: [], bodyFat: nil, now: canvasToday)
            let sheet = BodyWeightData(readings: readings, period: .threeMonths, now: canvasToday, strengthChange: 0.12)
            #expect(sheet.sentence.hasPrefix(try #require(tile.changeLine)))
        }
    }

    @Test("Series: la ficha y las columnas de su hoja cuentan las mismas series de esta semana, sin cardio, movilidad ni series sin ejercicio")
    func sameWeekSets() throws {
        let context = try makeContext()
        // Los datos de ejemplo no traen cardio: sale de la biblioteca.
        LibraryCatalog.ensure(in: context)
        let cardio = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.muscle == .cardio })
        let mobility = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { LibraryCatalog.mobilityKeys.contains($0.key) })
        let run = Workout(startedAt: canvasToday, routineName: "Prueba", routineKey: "prueba", type: .empuje)
        context.insert(run)
        let excluded: [Exercise?] = [cardio, mobility, nil]
        for (order, exercise) in excluded.enumerated() {
            let key = exercise?.key ?? "deleted"
            let log = SetLog(ref: SetRef(slot: key, index: 0), exerciseID: key, kind: .normal, side: .both,
                             performance: SetPerformance(weight: 0, reps: 1), completedAt: canvasToday)
            let set = WorkoutSet(order: order, exercise: exercise, log: log, target: nil)
            context.insert(set)
            set.workout = run
        }
        run.endedAt = canvasToday.addingTimeInterval(600)
        try context.save()
        let now = canvasToday.addingTimeInterval(3_600), workouts = try context.fetch(FetchDescriptor<Workout>())
        let series = TrainingWeekData(now: now, routines: [], workouts: workouts, goals: .init()).series(light: [])
        #expect(series.done > 0)
        let data = ProgresoData(now: now, period: .threeMonths, workouts: workouts, goal: 10)
        let columns = data.weeklyColumns
        #expect(columns.last?.value == Double(series.done))
        #expect(columns.last?.state == .current)
        #expect(columns.dropLast().allSatisfy { $0.state == .past })
        let ratio = WeekColumns.plotHeight(47, scale: 92) / WeekColumns.plotHeight(83, scale: 92)
        #expect(abs(ratio - 47.0 / 83) < 0.0001)
        #expect(WeekColumns.plotHeight(0, scale: 92) == 0)
    }

    @Test("Cómo vas: la racha de Constancia, Tu fuerza como índice y el último récord")
    func howYouDo() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let progress = HoyProgress(now: canvasToday, routines: routines, workouts: workouts, goal: 5)
        // Cinco semanas de historial con los cinco días del plan: cinco semanas seguidas (la en curso aún no cumple).
        #expect(progress.streaks.current == 5)
        #expect(progress.streaks.counts.count == HoyProgress.weeks)
        #expect(progress.goalLine == "tu meta: 5 por semana")
        // Con una meta que nadie cumple, no hay racha.
        let none = HoyProgress(now: canvasToday, routines: routines, workouts: workouts, goal: 9)
        #expect(none.streaks.current == 0)
        #expect(progress.strengthChange != nil)
        #expect(progress.strengthIndex.first == 100)
        #expect(progress.strengthSince.hasPrefix("desde "))
        #expect(progress.latestRecord != nil)
    }

    @Test("Sin historial, cada cuadrito queda vacío y lo dice")
    func emptyTiles() throws {
        let container = try CenitSchema.makeContainer(inMemory: true)
        let context = ModelContext(container)
        try Seed.run(in: context, now: canvasToday, history: false)
        let progress = HoyProgress(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>()), workouts: [], goal: nil)
        #expect(progress.streaks.current == 0)
        #expect(progress.strengthChange == nil && progress.strengthIndex.isEmpty)
        #expect(progress.latestRecord == nil && progress.progreso.recordCount == 0)
        #expect(progress.strengthCardAccessibility.contains("sin datos"))
        #expect(progress.progreso.recordsLine == nil)
    }

    @Test("El sol: uno solo, ámbar de amanecer, igual todos los días (v17)")
    func sunColors() {
        #expect(CenitColor.Sun.dawn.hex == 0xFFC98A && CenitColor.Sun.dawnDeep.hex == 0xC9771F)
        #expect(Set((1...7).map { CenitColor.sun(for: $0) }).count == 1)
        #expect(Set((1...7).map { CenitColor.sunDeep(for: $0) }).count == 1)
        #expect(CenitColor.Sun.core.hex == 0xFFF6EA)
        // Opción C: cae del cielo (arriba y a la derecha de la tilde) y llega en 2.6 s; las letras entran abiertas.
        #expect(CenitLogo.rise == 2.6 && CenitLogo.riseDelay == 0.35)
        let first = CenitLogo.state(after: 0)
        let start = first.offset
        #expect(start.x > 0.3 && start.y < -1)
        #expect(first.spread > 0.25)
        let arrived = CenitLogo.state(after: CenitLogo.rise)
        #expect(abs(arrived.offset.x) < 0.001 && abs(arrived.offset.y) < 0.001)
        // A un tercio todavía va arriba y a la derecha de la tilde.
        let early = CenitLogo.state(after: CenitLogo.rise * 0.3).offset
        #expect(early.y < -0.3 && early.x > 0)
        // Al llegar las letras ya están juntas.
        #expect(arrived.spread < 0.001)
        // Una sola curva de tiempo: empieza lenta, toma velocidad a la mitad y se asienta; sin saltos entre muestras.
        let path = stride(from: 0.0, through: CenitLogo.rise, by: CenitLogo.rise / 48).map { CenitLogo.state(after: $0).offset }
        let steps = zip(path, path.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        let fastest = steps.max() ?? 1
        #expect(steps[0] < 0.1 * fastest && steps[steps.count - 1] < 0.1 * fastest)
        #expect((steps.firstIndex(of: fastest) ?? 0) > 8)
        for (a, b) in zip(steps, steps.dropFirst()) { #expect(abs(b - a) < 0.3 * fastest) }
        // Se pasa un poco hacia abajo de la tilde, rebota corto y se asienta; nunca baja hasta las letras.
        let samples = stride(from: 0.0, to: CenitLogo.rise, by: 0.02).map { CenitLogo.state(after: $0).offset }
        #expect(samples.contains { $0.y > 0.02 })
        #expect(samples.allSatisfy { $0.y <= 0.12 })
        // La estela: tres puntos que se ven durante la salida y se apagan al llegar.
        #expect(CenitLogo.state(after: CenitLogo.rise * 0.3).trails.allSatisfy { $0.opacity > 0.05 })
        #expect(arrived.trails.allSatisfy { $0.opacity == 0 })
        // Después flota en una órbita pequeña (y hasta −0.05 em, x ±0.012 em), sin halo.
        let top = CenitLogo.state(after: CenitLogo.rise + CenitLogo.float / 2)
        #expect(abs(top.float.y + CenitLogo.floatAmplitude) < 0.0001)
        for second in stride(from: CenitLogo.rise, through: 60, by: 0.25) {
            let state = CenitLogo.state(after: second)
            #expect(state.offset == .zero)
            #expect(state.float.y <= 0 && state.float.y >= -CenitLogo.floatAmplitude - 0.0001)
            #expect(abs(state.float.x) <= CenitLogo.floatSway + 0.0001)
        }
        #expect(CenitLogo.SunState.accent.sun == .zero)
    }
}

@MainActor
@Suite("Hoy v10: Entrenar dice lo mismo que Hoy")
struct HoyEntrenarSwapTests {
    @Test("Un día movido en Hoy también se mueve en Entrenar esa semana, y solo esa")
    func entrenarAppliesSwaps() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let hoy = try data(context)
        // Jueves (Empuje B, hoy) pasa al viernes.
        DaySwap.record(weekStart: hoy.weekStart, from: 4, to: 5, in: context)
        let swaps = try context.fetch(FetchDescriptor<DaySwap>()).map(\.value)
        let entrenar = TrainingWeekData(now: canvasToday, routines: routines, workouts: workouts, goals: .init(), swaps: swaps)
        #expect(entrenar.weekPlan[4] == nil)
        #expect(entrenar.weekPlan[5]?.map(\.key) == [Seed.pushKey])
        #expect(entrenar.todayRoutine == nil, "Hoy quedó en descanso")
        #expect(entrenar.sessions.contains { $0.weekday == 5 && $0.kind == .empuje && $0.status == .planned })
        #expect(!entrenar.sessions.contains { $0.weekday == 4 && $0.status == .today })
        // Lo mismo que Hoy.
        let after = try data(context)
        for day in after.days where day.date >= WeekPlan.calendar.startOfDay(for: canvasToday) {
            #expect(entrenar.weekPlan[WeekPlan.mondayBasedWeekday(day.date)]?.first?.key == day.routineKey)
        }
        // Un intercambio de otra semana no cuenta.
        let otherWeek = HoyData.Swap(weekStart: WeekPlan.calendar.date(byAdding: .day, value: 7, to: hoy.weekStart)!, from: 4, to: 5)
        let plain = TrainingWeekData(now: canvasToday, routines: routines, workouts: workouts, goals: .init(), swaps: [otherWeek])
        #expect(plain.weekPlan[4]?.map(\.key) == [Seed.pushKey])
    }
}

/// Entrenar v13: la tarjeta compacta, ya entrenaste hoy, retomas hoy y a dónde lleva cada cuadrito.
@MainActor
@Suite("Entrenar v13")
struct EntrenarV13Tests {
    @Test func latestSummaryIsIndependentOfFetchOrder() throws {
        let context = try makeContext()
        HoyDemo.finishToday(context: context, today: canvasToday)
        let first = try #require(try context.fetch(FetchDescriptor<Workout>()).max { $0.startedAt < $1.startedAt })
        let second = Workout(startedAt: first.startedAt.addingTimeInterval(3600), routineName: first.routineName,
                             routineKey: first.routineKey, type: first.trainingType)
        second.endedAt = second.startedAt.addingTimeInterval(300)
        context.insert(second)
        try context.save()
        for sessions in [[first, second], [second, first]] {
            let day = HoyData(now: second.startedAt.addingTimeInterval(600), routines: [], workouts: sessions)
            #expect(day.days[day.todayIndex].workoutID == second.persistentModelID)
        }
    }

    @Test("Ya entrenaste hoy: el día se llena con la duración real, las series y los récords de esa sesión")
    func doneToday() throws {
        let context = try makeContext()
        #expect(try data(context).days[3].isDoneToday == false)
        HoyDemo.finishToday(context: context, today: canvasToday)
        let after = try data(context)
        let today = after.days[after.todayIndex]
        #expect(today.kind == .done && today.isDoneToday)
        #expect(today.routineKey == Seed.pushKey)
        #expect(today.minutes == 52)
        #expect(today.doneRecords == 2, "Press banca y press inclinado, un paso más arriba")
        #expect((today.doneSets ?? 0) > 0)
        #expect(today.workoutID != nil, "Ver resumen abre esta sesión en Entrenar")
        // Ya no se puede mover ni asignar.
        #expect(!after.canMove(from: after.todayIndex, to: 4))
        #expect(!after.canAssign(after.todayIndex))
        // La semana: la pista de hoy aparece llena.
        let strip = HoyView.weekDays(after, names: [:])
        #expect(strip[after.todayIndex].state == .done && strip[after.todayIndex].isToday)
    }

    @Test("Retomas hoy: la racha en 0 con rachas antes; sin historial sigue el vacío")
    func comeback() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        let before = HoyProgress(now: canvasToday, routines: routines, workouts: try context.fetch(FetchDescriptor<Workout>()), goal: 5)
        #expect(!before.isComeback && before.streaks.best >= before.streaks.current)
        HoyDemo.breakStreak(context: context, today: canvasToday)
        try context.save()
        let broken = HoyProgress(now: canvasToday, routines: routines, workouts: try context.fetch(FetchDescriptor<Workout>()), goal: 5)
        #expect(broken.streaks.current == 0)
        #expect(broken.streaks.best == 4)
        #expect(broken.isComeback)
        #expect(broken.consistencyAccessibility == "Constancia: retomas hoy. Tu mejor racha: 4 semanas")
        #expect(HoyProgress.bestStreakLine(1) == "Tu mejor racha: 1 semana")
        let empty = HoyProgress(now: canvasToday, routines: routines, workouts: [], goal: 5)
        #expect(!empty.isComeback && empty.streaks.best == 0)
    }

    @Test("Récord a tu alcance: lo planeado de hoy rompe una marca de la rutina (o nada)")
    func reachableRecord() throws {
        let context = try makeContext()
        let data = try data(context)
        let today = data.days[data.todayIndex]
        #expect(today.kind == .today)
        let record = try #require(HoyReachableRecord.pick(data: data, day: today, now: canvasToday))
        #expect(!record.line.hasSuffix(".") && !record.line.contains("Tu mejor"))
        // Un descanso no tiene récord.
        if let rest = data.days.first(where: { $0.kind == .rest }) {
            #expect(HoyReachableRecord.pick(data: data, day: rest, now: canvasToday) == nil)
        }
    }

    @Test("Cómo vas actualiza las semanas al corregir la fecha de una sesión anterior")
    func streakAfterDateEdit() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        let memo = HowYouDoMemo()
        let before = memo.progress(now: canvasToday, routines: [], workouts: workouts, goal: 5)
        let workout = try #require(workouts.dropLast().last)
        let end = try #require(workout.endedAt)
        let start = try #require(WeekPlan.calendar.date(byAdding: .day, value: -7, to: workout.startedAt))
        let finish = start.addingTimeInterval(end.timeIntervalSince(workout.startedAt))
        _ = PastSession.setTime(of: workout, start: start, end: finish, context: context)
        let after = memo.progress(now: canvasToday, routines: [], workouts: workouts, goal: 5)
        #expect(before.streaks.counts != after.streaks.counts)
        #expect(after.streaks == HoyProgress.streaks(now: canvasToday, routines: [], workouts: workouts, goal: 5))
    }

    @Test("Tu fuerza refleja la corrección de peso sin añadir una sesión")
    func strandsAfterWeightEdit() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
        let memo = StrandsMemo()
        let initial = ProgresoData(now: canvasToday, period: .threeMonths, workouts: workouts, goal: 10)
        let before = memo.strands(data: initial, workouts: workouts, now: canvasToday)
        let bench = workouts.flatMap { $0.sortedSets }.filter { $0.exercise?.key == "bench-press" && $0.kind.countsForRecords }
        let last = try #require(bench.last)
        last.weight = 180
        last.reps = 6
        try context.save()
        let updated = ProgresoData(now: canvasToday, period: .threeMonths, workouts: workouts, goal: 10)
        let after = memo.strands(data: updated, workouts: workouts, now: canvasToday)
        #expect(before != after)
        #expect(after == StrandsMemo().strands(data: updated, workouts: workouts, now: canvasToday))
    }

    @Test("Récord posible deja de proponer el ejercicio quitado de la rutina de hoy")
    func recordAfterRoutineEdit() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let memo = ReachableMemo()
        let initial = try data(context)
        let today = initial.days[initial.todayIndex]
        let record = try #require(memo.record(data: initial, day: today, now: canvasToday, workouts: workouts))
        let routine = try pushRoutine(context)
        for item in routine.sortedItems where item.exercise?.key == record.exerciseID { context.delete(item) }
        try context.save()
        let updated = try data(context)
        let day = updated.days[updated.todayIndex]
        #expect(day.routineKey == today.routineKey)
        let next = memo.record(data: updated, day: day, now: canvasToday, workouts: workouts)
        #expect(next?.exerciseID != record.exerciseID)
        #expect(next == HoyReachableRecord.pick(data: updated, day: day, now: canvasToday))
    }

    @Test("La meta de la semana en Entrenar: el número, la nota corta y el medidor")
    func weekGoal() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        let week = TrainingWeekData(now: canvasToday, routines: routines, workouts: try context.fetch(FetchDescriptor<Workout>()),
                                    goals: .init())
        let progress = week.progress(.minutes)
        #expect(progress.goal == 250)
        #expect(TrainingWeekData.ofGoalThisWeek(250, metric: .minutes) == "de 250 min esta semana")
        let note = week.meterNote(progress)
        #expect(note.hasPrefix("con hoy"), "\(note)")
        #expect(note.hasSuffix(TrainingWeekData.number(progress.projected)))
        // Las columnas por día de Tu progreso: siete, con hoy marcado.
        let days = week.dayColumns(progress)
        #expect(days.count == 7 && days.filter(\.isToday).count == 1)
        #expect(days[0].state == .done && days[3].state == .planned)
    }

    @Test("El cielo: neutro todos los días (v17); la luz tenue del sol, ámbar; en claro termina en la página")
    func sky() {
        let thursday = CenitColor.Sun.sky(for: 4, scheme: .dark)
        #expect(thursday.map(\.location) == [0, 0.30, 0.62, 1])
        // Grafito: casi sin color (los tres canales a menos de 4 % uno de otro).
        for stop in thursday {
            let c = stop.color
            #expect(max(c.red, c.green, c.blue) - min(c.red, c.green, c.blue) < 0.04)
        }
        #expect(Set((1...7).map { CenitColor.Sun.sky(for: $0, scheme: .dark)[0].color.hex }).count == 1)
        #expect(CenitColor.Sun.sky(for: 4, scheme: .light).last?.color == CenitColor.Stage.page.light)
        #expect(CenitColor.Sun.horizon(for: 4).dark == HexColor(0xFFC98A, opacity: 0.16))
    }
}

@Suite("Hoy · adaptar y retomar")
@MainActor
struct HoyAdjustmentTests {
    @Test func previewAndStartKeepRoutine() throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        let routine = try pushRoutine(context)
        let original = routine.sortedItems.map(\.specs)
        let history = TrainingHistory(context: context, before: canvasToday)
        let source = Planner.plan(for: routine, history: history, now: canvasToday)
        let floor = try #require(LibraryActions.exercise("db-floor-press", in: context))
        let adjustment = HoyAdjustment(source: source, floorPress: Planner.info(for: floor, history: history),
                                       available: Set(LoadKind.allCases), duration: 55)
        #expect(adjustment.preview(minutes: nil, withoutBench: false).exercises == source.exercises)
        let preview = adjustment.preview(minutes: 20, withoutBench: true)
        #expect(preview.exercises.first?.exerciseID == "db-floor-press")
        #expect(preview.exercises.first?.replacedExerciseID == "bench-press")
        #expect(preview.exercises.first?.sets.allSatisfy { $0.weight == 0 } == true)
        #expect(preview.exercises.filter { $0.exerciseID == "db-floor-press" }.count == 1)
        #expect(preview.exercises.reduce(0) { $0 + $1.workingSetCount } <= 6)
        #expect(preview.exercises.allSatisfy { $0.supersetGroup == nil })
        let app = AppModel(clock: TestClock(canvasToday))
        app.start(routine, context: context, preparedPlan: preview)
        let started = try #require(app.session)
        #expect(started.session.exercises.map(\.exerciseID) == preview.exercises.map(\.exerciseID))
        #expect(routine.sortedItems.map(\.specs) == original)
        app.start(routine, context: context, preparedPlan: source)
        #expect(app.session === started)
    }

    @Test func emptyPreviewNeverStartsClock() throws {
        let context = try makeContext()
        let app = AppModel(clock: TestClock(canvasToday))
        let routine = try pushRoutine(context)
        let source = Planner.plan(for: routine, history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
        let adjustment = HoyAdjustment(source: source, floorPress: nil, available: [], duration: 0)
        let preview = adjustment.preview(minutes: 20, withoutBench: true)
        #expect(preview.exercises.isEmpty)
        app.start(routine, context: context, preparedPlan: preview)
        #expect(app.session == nil)
    }

    @Test func returnOnlyUntilNextWorkout() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>())
        let monday = try #require(WeekPlan.week(containing: canvasToday).first)
        let missed = HoyData(now: canvasToday, routines: routines, workouts: [], startedAt: monday)
        #expect(missed.returnDay?.routineKey == Seed.fullKey)
        let day = Workout(startedAt: canvasToday.addingTimeInterval(-3600), routineName: "Libre", routineKey: "", type: .full)
        day.endedAt = canvasToday.addingTimeInterval(-100)
        context.insert(day)
        let done = HoyData(now: canvasToday, routines: routines, workouts: [day], startedAt: monday)
        #expect(done.returnDay == nil)
        #expect(missed.days[missed.todayIndex].routineKey == Seed.pushKey)
    }
}
