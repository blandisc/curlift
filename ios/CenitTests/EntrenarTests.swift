import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

@MainActor
private func entrenar(_ context: ModelContext, now: Date = canvasToday) throws -> TrainingWeekData {
    TrainingWeekData(now: now, routines: try context.fetch(FetchDescriptor<Routine>()), workouts: try context.fetch(FetchDescriptor<Workout>()),
                 goals: .init())
}

@MainActor
private func hoy(_ context: ModelContext, now: Date = canvasToday) throws -> HoyData {
    HoyData(now: now, routines: try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
            workouts: try context.fetch(FetchDescriptor<Workout>()))
}

@MainActor
private func routine(_ key: String, _ context: ModelContext) throws -> Routine {
    try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
}

@MainActor
@Suite("Progreso: esta semana")
struct EntrenarWeekTests {
    @Test("Los días de cada rutina son el plan de la semana del canvas")
    func planFromRoutines() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>())
        let week = WeekPlan.week(containing: canvasToday)
        #expect(week.map { WeekPlan.plannedRoutineKey(on: $0, routines: routines) }
                == [Seed.legsKey, Seed.pullKey, Seed.fullKey, Seed.pushKey, nil, Seed.pullKey, nil])
        #expect(try routine(Seed.quickKey, context).weekdays.isEmpty)
    }

    @Test("Minutos: 155 de 250; con lo que toca hoy y el sábado llegas a 260")
    func minutes() throws {
        let data = try entrenar(try makeContext())
        let week = data.progress(.minutes)
        #expect(week.done == 155)
        #expect(week.projected == 260)
        #expect(data.weekTitle == String(localized: "Semana del \(19) al \(25) de \(canvasToday.formatted(.dateTime.month(.wide)))"))
        #expect(data.insight(week).contains("260"))
        #expect(data.segments(week).map(\.state) == [.done, .done, .done, .todayTrack, .soft])
        #expect(data.segments(week)[3].label == String(localized: "Hoy"))
    }

    @Test("Entrenamientos 3 de 5 y calorías 1,240 de 2,000 (llegas a 2,030)")
    func otherMetrics() throws {
        let data = try entrenar(try makeContext())
        #expect(data.progress(.workouts).done == 3)
        #expect(data.progress(.workouts).projected == 5)
        #expect(data.progress(.calories).done == 1240)
        #expect(data.progress(.calories).projected == 2030)
        #expect(data.progress(.calories).goal == 2000)
    }

    @Test("Ya entrenado hoy: lo de hoy cuenta como hecho y ya no toca")
    func todayDone() throws {
        let context = try makeContext()
        let push = try routine(Seed.pushKey, context)
        let workout = Workout(startedAt: canvasToday, routineName: push.name, routineKey: push.key, type: .empuje)
        workout.endedAt = canvasToday.addingTimeInterval(50 * 60)
        workout.activeKilocalories = 400
        context.insert(workout)
        let later = canvasToday.addingTimeInterval(2 * 3600)
        let data = try entrenar(context, now: later)
        #expect(data.progress(.minutes).done == 205)
        #expect(data.progress(.minutes).pendingWeekdays == [6])
        #expect(data.todayRoutine == nil)
    }

    @Test("Series por músculo: lo hecho de la semana y lo que toca hoy y el sábado, 1 al principal y ½ al que ayuda")
    func seriesPerMuscle() throws {
        let context = try makeContext()
        try leaveHalfSeries(context)
        let series = try entrenar(context).series(light: [])
        // A mano, con la regla escrita aparte.
        var done: [MuscleRegion: Double] = [:]
        let start = try #require(WeekPlan.week(containing: canvasToday).first)
        for workout in try context.fetch(FetchDescriptor<Workout>()) where workout.endedAt != nil && workout.startedAt >= start && workout.startedAt < canvasToday {
            for set in workout.sortedSets where set.kind.isWorking {
                guard let exercise = set.exercise, let main = exercise.muscle.region else { continue }
                done[main, default: 0] += 1
                for helper in Set(exercise.secondaryMuscles.compactMap(\.region)).subtracting([main]) { done[helper, default: 0] += 0.5 }
            }
        }
        #expect(series.done > 0 && done.values.contains { $0 > Double(Int($0)) }, "La muestra trae medias series")
        for row in series.rows { #expect(row.done == done[row.region, default: 0], "\(row.region)") }
        // Pecho: solo lo que toca hoy (Empuje B).
        let chest = try #require(series.rows.first { $0.region == .chest })
        #expect(chest.ahead >= 7)
    }

    @Test("Constancia: 17 semanas, ayer elegido de entrada y hoy por hacer")
    func consistency() throws {
        let data = try entrenar(try makeContext())
        let calendar = data.consistency
        #expect(calendar.columns.count == TrainingWeekData.consistencyWeeks)
        let last = try #require(calendar.columns.last)
        #expect(last[3].cell == .today(.empuje))
        #expect(last[2].cell == .done(.full))
        #expect(last[4].cell == .future)
        let selected = try #require(data.defaultConsistencyDay)
        #expect(calendar.days[selected].cell == .done(.full))
        // Julio, agosto, septiembre y octubre: el mes en curso también lleva su etiqueta.
        #expect(data.monthLabels.count == 4)
    }
}

@MainActor
@Suite("Editar y crear rutinas")
struct RoutineEditingTests {
    @Test func failedEditKeepsDraftForRetry() throws {
        let context = try makeContext()
        let push = try routine(Seed.pushKey, context)
        let editor = RoutineEditorTarget.edit(push.key)
        let initial = push.localizedName
        var draft = RoutineDraft(routine: push)
        draft.name = "Empuje del sábado"
        let disk = FailingSaveTarget()
        let previous = SaveProblems.current
        SaveProblems.current = SaveProblems()
        defer { SaveProblems.current = previous }
        #expect(!editor.commit(draft, into: nil, context: context, now: canvasToday))
        #expect(!editor.commit(draft, into: push, context: context, now: canvasToday, target: disk))
        #expect(disk.attempts == 1 && SaveProblems.current.notice != nil)
        #expect(push.localizedName == initial && !context.hasChanges)
        #expect(draft.name == "Empuje del sábado")
        #expect(editor.commit(draft, into: push, context: context, now: canvasToday))
        #expect(push.localizedName == draft.name && !context.hasChanges)
    }

    @Test func firstRoutineIncludesChosenExerciseOnce() throws {
        let context = try makeFreshContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let actions = ExerciseActions()
        actions.sheet = .addToRoutine("bench-press")
        actions.createRoutine(with: "bench-press", in: app)
        #expect(actions.sheet == nil && app.routineEditor == nil)
        let open = try #require(actions.afterDismiss)
        open()
        let editor = try #require(app.routineEditor)
        #expect(editor == .newWithExercise("bench-press"))
        var draft = editor.newDraft(context: context, now: canvasToday)
        #expect(draft.items.map(\.exerciseKey) == ["bench-press"])
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
        draft.name = "Primera"
        try #require(editor.commit(draft, into: nil, context: context, now: canvasToday))
        let saved = try context.fetch(FetchDescriptor<Routine>())
        #expect(saved.count == 1)
        #expect(saved.first?.sortedItems.map { $0.exercise?.key } == ["bench-press"])
    }

    @Test("Peso y tiempo conserva cada carga en el editor, el detalle, la ficha y el plan", arguments: [MassUnit.kilograms, .pounds])
    func timedLoads(_ unit: MassUnit) throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(unit)) {
            let context = try makeFreshContext()
            let exercise = Exercise(key: "hold", name: "Sostén", nameEN: "Hold", muscle: .chest, load: .barbell)
            exercise.measure = .weightAndTime
            context.insert(exercise)
            var draft = RoutineDraft()
            draft.name = "Tiempo"
            draft.add(exercise, last: nil)
            let heavy = unit.kilograms(unit == .kilograms ? 20 : 40)
            let light = unit.kilograms(unit == .kilograms ? 10 : 20)
            draft.items[0].sets.removeLast()
            draft.items[0].sets[0].weight = heavy
            draft.items[0].sets[1].weight = light
            try #require(RoutineEditorTarget.new.commit(draft, into: nil, context: context, now: canvasToday))
            let reopened = ModelContext(context.container)
            let saved = try #require(try reopened.fetch(FetchDescriptor<Routine>()).first)
            let item = try #require(RoutineDraft(routine: saved).items.first)
            let detail = RoutineDetailData(routine: saved, routines: [saved], workouts: [], now: canvasToday)
            let row = try #require(detail.rows.first)
            let planned = try #require(detail.plan.exercises.first)
            #expect(planned.sets.map(\.weight) == [heavy, light])
            #expect(planned.sets.map(\.seconds) == [45, 45])
            for text in [RoutineDraft.planLine(item), row.detail, row.target] {
                #expect(text.contains(SessionText.timed(45, weight: heavy)))
                #expect(text.contains(SessionText.timed(45, weight: light)))
                #expect(!text.contains("2 ×"))
            }
        }
    }

    @Test("Renombrar no borra una fila sin vínculo ni sus series")
    func brokenExerciseLink() throws {
        let context = try makeContext()
        let push = try routine(Seed.pushKey, context)
        let original = push.localizedName
        let item = try #require(push.sortedItems.last)
        let specs = item.specs
        try #require(!specs.isEmpty)
        item.exercise = nil
        try context.save()
        let editing = ModelContext(context.container)
        let saved = try routine(push.key, editing)
        var draft = RoutineDraft(routine: saved)
        draft.name = "Otro nombre"
        #expect(!draft.canSave && draft.brokenRow == saved.sortedItems.count)
        #expect(!RoutineEditorTarget.edit(saved.key).commit(draft, into: saved, context: editing, now: canvasToday))
        #expect(!editing.hasChanges && saved.localizedName == original)
        let reopened = ModelContext(context.container)
        let result = try routine(push.key, reopened)
        #expect(result.localizedName == original)
        let broken = try #require(result.sortedItems.first { $0.exercise == nil })
        #expect(broken.persistentModelID == item.persistentModelID && broken.specs == specs)
    }

    @Test func timedSeriesKeepsLoadAfterStartingOver() throws {
        let context = try makeContext()
        var draft = RoutineDraft(routine: try routine(Seed.pushKey, context))
        let id = try #require(draft.items.first?.id)
        draft.items[0].measure = .weightAndTime
        draft.items[0].sets = []
        draft.addSet(to: id)
        try #require(draft.items[0].sets.count == 1)
        draft.items[0].sets[0].weight = 25
        draft.items[0].sets[0].seconds = 90
        let spec = draft.items[0].sets[0].spec
        #expect(spec.kind.isTimed && spec.reps == nil)
        #expect(spec.seconds == 90 && spec.weight == 25)
    }

    @Test("Mover Empuje B del jueves al viernes cambia el plan de Hoy")
    func editingChangesToday() throws {
        let context = try makeContext()
        let push = try routine(Seed.pushKey, context)
        var draft = RoutineDraft(routine: push)
        draft.weekdays = [5]
        draft.save(into: push, context: context, now: canvasToday)
        let data = try hoy(context)
        #expect(data.days.map(\.kind) == [.done, .done, .done, .rest, .planned, .planned, .rest])
        #expect(data.days[4].routineKey == Seed.pushKey)
        #expect(try entrenar(context).progress(.minutes).pendingWeekdays == [5, 6])
    }

    @Test("Un día es de una sola rutina: darle el jueves a Rápido se lo quita a Empuje B")
    func exclusiveDays() throws {
        let context = try makeContext()
        let quick = try routine(Seed.quickKey, context)
        var draft = RoutineDraft(routine: quick)
        draft.weekdays = [4]
        draft.save(into: quick, context: context, now: canvasToday)
        #expect(try routine(Seed.pushKey, context).weekdays.isEmpty)
        let today = try hoy(context).days[3]
        #expect(today.kind == .today)
        #expect(today.routineKey == Seed.quickKey)
        #expect(today.type == .rapido)
    }

    @Test("Cambiar series, tipos, orden y descanso se guarda en la rutina")
    func editingSets() throws {
        let context = try makeContext()
        let push = try routine(Seed.pushKey, context)
        var draft = RoutineDraft(routine: push)
        let incline = try #require(draft.items.first { $0.exerciseKey == "incline-db-press" })
        draft.addSet(to: incline.id)
        let index = try #require(draft.items.firstIndex { $0.id == incline.id })
        let last = try #require(draft.items[index].sets.last)
        draft.setKind(.failure, item: incline.id, set: last.id)
        draft.items[index].sets[0].weight = 32
        draft.items[index].restSetting = .fixed(seconds: 90)
        draft.move(incline.id, by: -1)
        draft.name = "Empuje B+"
        draft.save(into: push, context: context, now: canvasToday)

        let saved = try routine(Seed.pushKey, context)
        #expect(saved.localizedName == "Empuje B+")
        let first = try #require(saved.sortedItems.first)
        #expect(first.exercise?.key == "incline-db-press")
        #expect(first.specs.map(\.kind) == [.normal, .normal, .normal, .failure])
        #expect(first.specs.first?.weight == 32)
        #expect(first.exercise?.restSetting == .fixed(seconds: 90))
        // Se conservan la nota, la regla y el rango del ejercicio que ya estaba.
        #expect(first.repRange == 8...10)
        #expect(first.localizedNote == "banco en la muesca 3")
        #expect(saved.workingSetCount == 20)
        #expect(saved.estimatedMinutes == 55 || saved.estimatedMinutes == 60)
        // La superserie sigue entera.
        #expect(saved.sortedItems.filter { $0.supersetGroup != nil }.map { $0.exercise?.key } == ["lateral-raise", "face-pull"])
    }

    @Test("Quitar, unir y separar superseries")
    func supersets() throws {
        let context = try makeContext()
        var draft = RoutineDraft(routine: try routine(Seed.pushKey, context))
        let ids = draft.items.map(\.id)
        draft.remove(ids[2])
        // La superserie de dos se queda con uno: deja de serlo.
        #expect(draft.items.allSatisfy { $0.supersetGroup == nil })
        draft.joinWithNext(draft.items[3].id)
        #expect(draft.items[3].supersetGroup != nil && draft.items[3].supersetGroup == draft.items[4].supersetGroup)
        #expect(draft.restsInSuperset(draft.items[3].id))
        #expect(!draft.restsInSuperset(draft.items[4].id))
        draft.separate(group: try #require(draft.items[3].supersetGroup))
        #expect(draft.items.allSatisfy { $0.supersetGroup == nil })
    }

    @Test("Crear una rutina la agrega a Rutinas y programas y, con días, al plan de Entrenar")
    func creating() throws {
        let context = try makeContext()
        var draft = RoutineDraft(type: .full)
        #expect(!draft.canSave)
        draft.name = "Casa"
        draft.weekdays = [5]
        let exercise = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "lunge" })).first)
        draft.add(exercise, last: SetPerformance(weight: 20, reps: 10))
        #expect(draft.items.first?.sets.count == 3)
        #expect(draft.canSave)
        let created = draft.save(into: nil, context: context, now: canvasToday)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 6)
        #expect(created.trainingType == .full)
        #expect(created.workingSetCount == 3)
        #expect(created.estimatedMinutes == 10)
        let data = try entrenar(context)
        #expect(data.routines.last?.key == created.key)
        // Rutinas y programas la pone al final (todavía sin acomodar).
        #expect(Routine.ordered(try context.fetch(FetchDescriptor<Routine>())).last?.key == created.key)
        #expect(try hoy(context).days[4].routineKey == created.key)
        // Y se puede empezar: la sesión sale de la rutina nueva.
        let plan = Planner.plan(for: created, history: TrainingHistory(context: context, before: canvasToday), now: canvasToday)
        #expect(plan.exercises.map(\.exerciseID) == ["lunge"])
    }

    @Test("Duplicar copia ejercicios y series, sin días")
    func duplicating() throws {
        let context = try makeContext()
        let copy = RoutineDraft(routine: try routine(Seed.pushKey, context)).copy()
        let saved = copy.save(into: nil, context: context, now: canvasToday)
        #expect(saved.weekdays.isEmpty)
        #expect(saved.workingSetCount == 19)
        #expect(try routine(Seed.pushKey, context).weekdays == [4])
    }
}

@MainActor
@Suite("Entrenar: textos")
struct EntrenarTextTests {
    /// El catálogo en inglés de la app (las pruebas corren en español).
    private var english: Bundle? { Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)) }

    @Test func plurals() throws {
        let es = Locale(identifier: "es_MX")
        let en = Locale(identifier: "en_US")
        #expect(String(localized: "\(1) entrenamientos", locale: es) == "1 entrenamiento")
        #expect(String(localized: "\(5) entrenamientos", locale: es) == "5 entrenamientos")
        #expect(String(localized: "de \(1) entrenamientos", locale: es) == "de 1 entrenamiento")
        #expect(String(localized: "\(55) min · \(1) ejercicios · \(3) series", locale: es) == "55 min · 1 ejercicio · 3 series")
        #expect(String(localized: "\("Empuje") · la hiciste hace \(4) días", locale: es) == "Empuje · la hiciste hace 4 días")
        let bundle = try #require(english)
        #expect(String(localized: "\(1) entrenamientos", bundle: bundle, locale: en) == "1 workout")
        #expect(String(localized: "\(55) min · \(6) ejercicios · \(19) series", bundle: bundle, locale: en) == "55 min · 6 exercises · 19 sets")
        #expect(String(localized: "Semana del \(19) al \(25) de \("October")", bundle: bundle, locale: en) == "Week of October 19–25")
        #expect(String(localized: "Con lo de \("today and Saturday") llegas a \("260 min").", bundle: bundle, locale: en)
                == "With today and Saturday you reach 260 min.")
        // Constancia chica: dice de qué son, en singular y plural.
        #expect(String(localized: "Te faltan \(1) sesiones", bundle: bundle, locale: en) == "1 session to go")
        #expect(String(localized: "Te faltan \(2) sesiones", bundle: bundle, locale: en) == "2 sessions to go")
    }
}

// MARK: - Entrenar lee el programa activo (igual que Hoy)

@MainActor
@Suite("Entrenar con el programa activo")
struct EntrenarProgramTests {
    /// El lunes 19 de octubre de 2026 a las 8:00.
    private let monday = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 10, day: 19, hour: 8))!

    private func data(_ context: ModelContext) throws -> (TrainingWeekData, HoyData) {
        let routines = try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)]))
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let program = ProgramStore.active(in: context)
        return (TrainingWeekData(now: canvasToday, routines: routines, workouts: workouts, goals: .init(), program: program),
                HoyData(now: canvasToday, routines: routines, workouts: workouts, program: program))
    }

    /// Lo que toca de hoy al domingo, por día de la semana, en Entrenar y en Hoy.
    private func pending(_ entrenar: TrainingWeekData, _ hoy: HoyData) -> ([Int: String], [Int: String]) {
        let fromEntrenar = Dictionary(entrenar.pendingRoutines.map { ($0.weekday, $0.routine.key) }, uniquingKeysWith: { a, _ in a })
        let fromHoy = Dictionary(hoy.days.filter { $0.kind == .today || $0.kind == .planned }.compactMap { day in
            day.routineKey.map { (WeekPlan.mondayBasedWeekday(day.date), $0) }
        }, uniquingKeysWith: { a, _ in a })
        return (fromEntrenar, fromHoy)
    }

    @Test("Sin programa: lo de siempre (hoy Empuje B, el sábado Tirón A), igual que Hoy")
    func noProgram() throws {
        let (entrenar, hoy) = try data(try makeContext())
        let (a, b) = pending(entrenar, hoy)
        #expect(a == [4: Seed.pushKey, 6: Seed.pullKey])
        #expect(a == b)
    }

    @Test("Día atrasado: hoy toca Pierna, el viernes Tirón A y el sábado Empuje B, igual que Hoy")
    func lateDay() throws {
        let context = try makeContext()
        ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: monday)
        let (entrenar, hoy) = try data(context)
        let (a, b) = pending(entrenar, hoy)
        #expect(a == [4: Seed.legsKey, 5: Seed.pullKey, 6: Seed.pushKey])
        #expect(a == b)
        #expect(entrenar.todayRoutine?.key == Seed.legsKey)
        // Tu semana cuenta lo que pone el programa: los minutos de lo que toca son los de esas tres rutinas.
        let progress = entrenar.progress(.minutes)
        #expect(progress.pendingWeekdays == [4, 5, 6])
        // Por músculo, lo que toca son las series de esas tres rutinas.
        let expected = try [Seed.legsKey, Seed.pullKey, Seed.pushKey].map { try routine($0, context).workingSetCount }.reduce(0, +)
        #expect(entrenar.series(light: []).ahead == expected)
    }

    @Test("Con el programa al día (ejemplo del canvas): lo que toca coincide con Hoy")
    func onTrack() throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        let (entrenar, hoy) = try data(context)
        let (a, b) = pending(entrenar, hoy)
        #expect(a == b)
        #expect(a[4] == Seed.pushKey)
        #expect(a[6] == nil, "El sábado ya no es de Tirón A: sus días los pone el programa")
    }

    @Test("En pausa: manda el plan de cada rutina")
    func paused() throws {
        let context = try makeContext()
        ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: monday)
        ProgramStore.active(in: context)?.pausedAt = monday
        let (entrenar, hoy) = try data(context)
        let (a, b) = pending(entrenar, hoy)
        #expect(a == [4: Seed.pushKey, 6: Seed.pullKey])
        #expect(a == b)
    }
}

// MARK: - Pasada de Entrenar

/// Viernes 30 de octubre de 2026 a las 9:41 (el día del recorrido de QA).
private let qaFriday = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 10, day: 30, hour: 9, minute: 41))!

@MainActor
private func finish(_ routine: Routine, at start: Date, minutes: Double = 45, in context: ModelContext) {
    let workout = Workout(startedAt: start, routineName: routine.name, routineKey: routine.key, type: routine.trainingType)
    workout.endedAt = start.addingTimeInterval(minutes * 60)
    context.insert(workout)
    try? context.save()
}

@MainActor
private func week(_ context: ModelContext, now: Date = qaFriday, startedAt: Date?) throws -> HoyData {
    HoyData(now: now, routines: try context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.createdAt)])),
            workouts: try context.fetch(FetchDescriptor<Workout>()), program: ProgramStore.active(in: context),
            startedAt: startedAt)
}

@MainActor
@Suite("Entrenar: la semana no se reescribe sola")
struct EntrenarPassTests {
    /// Full body A en lunes, martes, viernes y sábado (4 días propuestos desde un viernes).
    private func starter(_ context: ModelContext) -> Routine {
        StarterRoutine(goal: nil).materialize(weekdays: [1, 2, 5, 6], in: context)!
    }

    @Test("Empezaste el viernes: lunes y martes son de antes de empezar y siguen en descanso al entrenar")
    func beforeStartIsRest() throws {
        let context = try makeFreshContext()
        let routine = starter(context)
        let start = qaFriday.addingTimeInterval(-3600)
        finish(routine, at: qaFriday.addingTimeInterval(-1800), minutes: 15, in: context)
        let after = try week(context, startedAt: start)
        #expect(after.days.map(\.kind) == [.rest, .rest, .rest, .rest, .done, .planned, .rest])
        // El Primer día (antes de entrenar) dice lo mismo: lo de antes de empezar no es pendiente.
        #expect(FirstDayPlan.week(weekdays: routine.weekdays, now: qaFriday, since: start).map(\.kind)
                == [.rest, .rest, .rest, .rest, .today, .planned, .rest])
    }

    @Test("Empezaste el lunes y no entrenaste lunes ni martes: siguen planeados (sin hacer) después de entrenar el viernes")
    func missedDaysStayPlanned() throws {
        let context = try makeFreshContext()
        let routine = starter(context)
        let monday = WeekPlan.calendar.date(byAdding: .day, value: -4, to: qaFriday)!
        let firstDay = FirstDayPlan.week(weekdays: routine.weekdays, now: qaFriday, since: monday).map(\.kind)
        #expect(firstDay == [.planned, .planned, .rest, .rest, .today, .planned, .rest])
        finish(routine, at: qaFriday.addingTimeInterval(-1800), in: context)
        let after = try week(context, startedAt: monday)
        #expect(after.days.map(\.kind) == [.missed, .missed, .rest, .rest, .done, .planned, .rest])
        #expect(after.days[0].routineKey == StarterRoutine.key)
        // Entrenar otro día no cambia lo que decía el lunes.
        let saturday = WeekPlan.calendar.date(byAdding: .day, value: 1, to: qaFriday)!
        finish(routine, at: saturday.addingTimeInterval(-1800), in: context)
        #expect(try week(context, now: saturday, startedAt: monday).days.prefix(2).map(\.kind) == [.missed, .missed])
    }

    @Test("Las semanas pasadas no inventan días sin hacer: salen del historial")
    func pastWeeksFromHistory() throws {
        let context = try makeFreshContext()
        let routine = starter(context)
        let monday = WeekPlan.calendar.date(byAdding: .day, value: -11, to: qaFriday)!
        finish(routine, at: monday, in: context)
        let last = HoyData(now: qaFriday, routines: [routine], workouts: try context.fetch(FetchDescriptor<Workout>()),
                           weekOffset: -1, startedAt: monday)
        #expect(!last.days.contains { $0.kind == .missed })
    }

    @Test("Empezar el 5 × 5 un viernes: A hoy; sábado y domingo no se llenan de B y C")
    func fiveByFiveOnFriday() throws {
        let context = try makeFreshContext()
        let routine = starter(context)
        finish(routine, at: WeekPlan.calendar.date(byAdding: .day, value: -1, to: qaFriday)!, in: context)
        ProgramStore.start(RetiredPrograms.fiveByFive, context: context, now: qaFriday)
        let data = try week(context, startedAt: qaFriday)
        #expect(data.days[4].routineKey == "\(RetiredPrograms.fiveByFiveID)-a")
        #expect(data.days[5].routineKey != "\(RetiredPrograms.fiveByFiveID)-b")
        #expect(data.days[6].routineKey != "\(RetiredPrograms.fiveByFiveID)-c")
        let enrolled = try #require(ProgramStore.active(in: context))
        let status = ProgramStore.status(of: enrolled, program: try #require(enrolled.program),
                                         workouts: try context.fetch(FetchDescriptor<Workout>()), now: qaFriday)
        #expect(status.plannedToDate == 0)
    }

    @Test("Pesos de inicio: se marcan como sugerencia y se pueden cambiar")
    func startWeights() throws {
        let context = try makeFreshContext()
        let enrolled = ProgramStore.start(RetiredPrograms.fiveByFive, context: context, now: qaFriday)
        func rows() throws -> [ProgramData.RuleRow] {
            ProgramData(program: try #require(enrolled.program), mode: .active(enrolled), now: qaFriday,
                        routines: try context.fetch(FetchDescriptor<Routine>()), workouts: [],
                        exercises: try context.fetch(FetchDescriptor<Exercise>())).ruleRows
        }
        let squat = try #require(try rows().first { $0.id == "squat" })
        #expect(squat.isStart && squat.next == 60)
        ProgramStore.setStartWeight(40, exerciseKey: "squat", enrolled, context: context)
        #expect(try rows().first { $0.id == "squat" }?.next == 40)
        let routineA = try #require(try context.fetch(FetchDescriptor<Routine>()).first { $0.key == "\(RetiredPrograms.fiveByFiveID)-a" })
        let sets = routineA.sortedItems.first { $0.exercise?.key == "squat" }?.sortedSets.filter { $0.kind.isWorking } ?? []
        #expect(!sets.isEmpty && sets.allSatisfy { $0.weight == 40 })
    }

    @Test("Explorar sin historial no promete tus pesos: dice cuánto sube el programa")
    func previewWithoutHistory() throws {
        let preview = try #require(ProgramPreview.make(RetiredPrograms.fiveByFive, history: TrainingHistory(workouts: []), exercises: [:]))
        #expect(!preview.isPersonal)
        #expect(preview.range.contains("%"))
        #expect(!preview.range.contains("→"))
        #expect(preview.accessibility.contains("primera sesión"))
    }

    @Test("Borrar una rutina quita los días que se le asignaron esa semana")
    func deleteRemovesAssignments() throws {
        let context = try makeContext()
        let pull = try routine(Seed.pullKey, context)
        DaySwap.assign(weekStart: WeekPlan.week(containing: canvasToday)[0], weekday: 5, routineKey: pull.key, in: context)
        RoutineDeletion.delete(pull, context: context)
        #expect(try context.fetch(FetchDescriptor<DaySwap>()).isEmpty)
    }

    @Test("El avatar lleva la inicial del nombre; sin nombre, el icono")
    func avatarInitial() {
        #expect(TuAvatar.initial(of: "ana lópez") == "A")
        #expect(TuAvatar.initial(of: "  ") == nil)
        #expect(TuAvatar.initial(of: "") == nil)
    }

    @Test("Sin peso todavía: 'elige peso', no '0 kg'")
    func noWeightYet() throws {
        let context = try makeFreshContext()
        let routine = StarterRoutine(goal: nil).materialize(weekdays: [], in: context)!
        let data = RoutineDetailData(routine: routine, routines: [routine], workouts: [], now: qaFriday)
        #expect(data.rows.first?.detail == "3 × 10 · elige peso")
        #expect(RoutineDetailData.shortName("Pierna") == "Pierna")
        #expect(RoutineDetailData.shortName("Hipertrofia total") == "Hiper.")
    }
}

/// La muestra no dice qué músculos ayudan. Aquí cada ejercicio de la semana ayuda a todos los demás: así la cuenta trae medias
/// series, que es donde dos cuentas distintas se notan.
@MainActor func leaveHalfSeries(_ context: ModelContext) throws {
    let start = try #require(WeekPlan.week(containing: canvasToday).first)
    for workout in try context.fetch(FetchDescriptor<Workout>()) where workout.endedAt != nil && workout.startedAt >= start {
        for exercise in workout.sortedSets.compactMap(\.exercise) { exercise.secondaryMuscles = MuscleGroup.allCases }
    }
}
