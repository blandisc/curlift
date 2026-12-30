import Testing
import SwiftUI
import Foundation
import SwiftData
import CenitCore
import CenitDesign
@testable import Cenit

@MainActor
private func routine(_ key: String, _ context: ModelContext) throws -> Routine {
    try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
}

/// El entrenamiento abierto (sin terminar) de una rutina.
@MainActor
private func openWorkout(_ key: String, _ context: ModelContext) throws -> Workout {
    try #require(try context.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil && $0.routineKey == key })).first)
}

@MainActor
private func programData(_ context: ModelContext, now: Date = canvasToday) throws -> ProgramData {
    let enrolled = try #require(ProgramStore.active(in: context))
    return ProgramData(program: try #require(enrolled.program), mode: .active(enrolled), now: now,
                       routines: try context.fetch(FetchDescriptor<Routine>()), workouts: try context.fetch(FetchDescriptor<Workout>()),
                       exercises: try context.fetch(FetchDescriptor<Exercise>()),
                       swaps: try context.fetch(FetchDescriptor<DaySwap>()).map(\.value))
}

@MainActor
@Suite("Programa: empezar, avanzar y terminar")
struct ProgramStoreTests {
    @Test("Sin programa, la app funciona como antes")
    func noProgram() throws {
        let context = try makeContext()
        #expect(ProgramStore.active(in: context) == nil)
        #expect(ProgramStore.sessionPlan(for: try routine(Seed.pushKey, context), now: canvasToday) == nil)
    }

    @Test("Empezar Empuje, tirón, pierna enlaza Pierna, Tirón A y Empuje B y les pone la regla de cada ejercicio")
    func startLinks() throws {
        let context = try makeContext()
        let before = try context.fetchCount(FetchDescriptor<Routine>())
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == before)
        #expect(enrolled.sortedDays.map(\.routineKey) == [Seed.legsKey, Seed.pullKey, Seed.pushKey])
        #expect(enrolled.sortedDays.map(\.preferredWeekday) == [1, 2, 4])
        #expect(enrolled.sortedWeeks.count == 12)
        #expect(enrolled.sortedWeeks[7].kind == .deload)
        #expect(enrolled.sortedWeeks[11].kind == .test)
        let incline = try #require(try routine(Seed.pushKey, context).sortedItems.first { $0.exercise?.key == "incline-db-press" })
        #expect(incline.progression == .doubleProgression(minReps: 8, maxReps: 10, increment: 2))
        // El TM de la sentadilla: 90 % del e1RM de la última vez, redondeado a discos.
        #expect((enrolled.trainingMaxes["squat"] ?? 0) > 0)
        #expect(ProgramStore.active(in: context)?.runID == enrolled.runID)
    }

    @Test("Empezar un programa del catálogo crea sus rutinas con las series de la semana 1")
    func startCreates() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.wendler, context: context, now: canvasToday)
        let keys = enrolled.sortedDays.map(\.routineKey)
        #expect(keys == ["531-press", "531-muerto", "531-banca", "531-sentadilla"])
        let squatDay = try routine("531-sentadilla", context)
        #expect(squatDay.trainingType == .pierna)
        #expect(squatDay.weekdays == [5])
        let squat = try #require(squatDay.sortedItems.first)
        #expect(squat.specs.map(\.kind) == [.normal, .normal, .amrap])
        let tm = try #require(enrolled.trainingMaxes["squat"])
        #expect(squat.specs.last?.weight == LoadKind.barbell.equipment.rounded(tm * 0.85))
        // Empezar otro termina el anterior.
        let second = ProgramStore.start(RetiredPrograms.gzclp, context: context, now: canvasToday)
        #expect(enrolled.endedAt != nil)
        #expect(ProgramStore.active(in: context)?.runID == second.runID)
    }

    @Test("Dejar el programa: no queda activo; las rutinas y el historial se quedan")
    func end() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.wendler, context: context, now: canvasToday)
        let workouts = try context.fetchCount(FetchDescriptor<Workout>())
        ProgramStore.end(enrolled, context: context, now: canvasToday)
        #expect(ProgramStore.active(in: context) == nil)
        #expect(try routine("531-banca", context).sortedItems.count == 2)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == workouts)
    }

    @Test("Pausar: no toca nada y la sesión no se marca")
    func pause() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        ProgramStore.setPaused(true, enrolled, context: context, now: canvasToday)
        #expect(ProgramStore.sessionPlan(for: try routine(Seed.pushKey, context), now: canvasToday) == nil)
        _ = SessionModel(routine: try routine(Seed.pushKey, context), context: context, clock: FixedClock(now: canvasToday))
        #expect(try openWorkout(Seed.pushKey, context).programTag == nil)
    }

    @Test("Empezar la rutina del día que sigue marca la sesión con su semana y su día")
    func sessionTag() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        _ = SessionModel(routine: try routine(Seed.legsKey, context), context: context, clock: FixedClock(now: canvasToday))
        #expect(try openWorkout(Seed.legsKey, context).programTag == ProgramSessionTag(runID: enrolled.runID, week: 1, dayID: "pierna"))
        // Full body no es del programa.
        _ = SessionModel(routine: try routine(Seed.fullKey, context), context: context, clock: FixedClock(now: canvasToday))
        #expect(try openWorkout(Seed.fullKey, context).programTag == nil)
    }

    @Test("El programa manda en la sesión: 5/3/1 con el TM y la doble progresión del press inclinado")
    func planner() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        enrolled.trainingMaxes = ["squat": 140]
        let history = TrainingHistory(context: context, before: canvasToday)
        let legs = Planner.plan(for: try routine(Seed.legsKey, context), history: history, now: canvasToday)
        let squat = try #require(legs.exercises.first { $0.exerciseID == "squat" })
        #expect(squat.sets.filter { $0.kind.isWorking }.map(\.weight) == [90, 105, 120])
        let push = Planner.plan(for: try routine(Seed.pushKey, context), history: history, now: canvasToday)
        let incline = try #require(push.exercises.first { $0.exerciseID == "incline-db-press" })
        #expect(incline.sets.map(\.weight) == [34, 34, 34])
        #expect(incline.sets.map(\.reps) == [8, 8, 8])
    }

    @Test("En la semana de descarga: el 60 % de las series y −10 %")
    func deloadWeek() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        ProgramStore.acceptDeload(week: 1, enrolled, context: context)
        #expect(enrolled.enrollment.acceptedDeloads == [1])
        let history = TrainingHistory(context: context, before: canvasToday)
        let push = Planner.plan(for: try routine(Seed.pushKey, context), history: history, now: canvasToday)
        let bench = try #require(push.exercises.first { $0.exerciseID == "bench-press" })
        let working = bench.sets.filter { $0.kind.isWorking }
        #expect(working.count == 3)
        #expect(working.allSatisfy { $0.weight == 90 })
        #expect(bench.sets.filter { $0.kind == .warmup }.count == 2)
    }

    @Test("Lunes ocupado intercambia los dos turnos y persiste ambos calendarios")
    func occupiedMonday() throws {
        let context = try makeContext()
        let monday = firstDayToday
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: monday)
        let lost = ProgramStore.setWeekday(1, dayID: "empuje", enrolled, context: context)
        #expect(lost.isEmpty)
        let reopened = ModelContext(context.container)
        let saved = try #require(ProgramStore.active(in: reopened))
        #expect(saved.sortedDays.map(\.preferredWeekday) == [4, 2, 1])
        #expect(try routine(Seed.legsKey, reopened).weekdays == [4])
        #expect(try routine(Seed.pushKey, reopened).weekdays == [1])
        #expect(try routine(Seed.pullKey, reopened).weekdays == [2, 6])
        let data = try programData(reopened, now: monday)
        #expect(data.weekRows.map(\.weekday) == [4, 2, 1])
        #expect(data.weekRows.last?.state == .today && data.today?.isScheduledToday == true)
        let next = try #require(data.nextRoutine)
        #expect(next.key == Seed.pushKey)
        let home = HoyData(now: monday, routines: data.routines, workouts: data.workouts, program: saved)
        #expect(home.days[0].kind == .today && home.days[0].routineKey == next.key)
        #expect(home.days[1].routineKey == Seed.pullKey && home.days[3].routineKey == Seed.legsKey)
        _ = SessionModel(routine: next, context: reopened, clock: FixedClock(now: monday))
        try reopened.save()
        let reading = ModelContext(context.container)
        let workout = try openWorkout(next.key, reading)
        #expect(workout.programTag == ProgramSessionTag(runID: saved.runID, week: 1, dayID: "empuje"))
    }

    @Test("Fuerza y el antiguo 5 × 5 conservan los tres días en Hoy y Programa", arguments: [false, true])
    func exchangeStrengthDays(legacy: Bool) throws {
        let context = try makeFreshContext()
        let program = legacy ? RetiredPrograms.fiveByFive : try #require(ProgramCatalog.program("fuerza-3"))
        let enrolled = ProgramStore.start(program, context: context, now: firstDayToday)
        let index = legacy ? 1 : 2
        let id = program.days[index].id
        ProgramStore.setWeekday(1, dayID: id, enrolled, context: context)
        let reopened = ModelContext(context.container)
        let data = try programData(reopened, now: firstDayToday)
        let home = HoyData.programSchedule(data.enrolled, workouts: data.workouts, now: firstDayToday)
        #expect(data.weekRows.map(\.weekday) == (legacy ? [3, 1, 5] : [5, 3, 1]))
        #expect(home.byWeekday.count == 3 && home.byWeekday[1] == data.nextRoutine?.key)
        for row in data.weekRows {
            let weekday = try #require(row.weekday)
            #expect(home.byWeekday[weekday] == row.routineKey)
        }
        let next = try #require(data.nextRoutine)
        #expect(data.today?.day.id == id && data.today?.isScheduledToday == true)
        _ = SessionModel(routine: next, context: reopened, clock: FixedClock(now: firstDayToday))
        try reopened.save()
        let reading = ModelContext(context.container)
        #expect(try openWorkout(next.key, reading).programTag?.dayID == id)
    }

    @Test("En A/B/A se conserva el segundo turno de A al intercambiar el primero con B")
    func rotatingWeekdays() throws {
        let context = try makeContext()
        var program = RetiredPrograms.pushPullLegs
        program.days[2].preferredWeekday = 5
        program.rotation = Array(program.days.prefix(2))
        let enrolled = ProgramStore.start(program, context: context, now: canvasToday)
        ProgramStore.setWeekday(1, dayID: program.days[1].id, enrolled, context: context)
        #expect(enrolled.sortedDays.map(\.preferredWeekday) == [2, 1, 5])
        #expect(try routine(Seed.legsKey, context).weekdays == [2, 5])
        #expect(try routine(Seed.pullKey, context).weekdays == [1, 6])
    }

    @Test("Dos turnos de la misma rutina intercambian días sin perder ninguno")
    func repeatedRoutine() throws {
        let context = try makeContext()
        var program = RetiredPrograms.pushPullLegs
        program.days[2].preferredWeekday = 5
        program.days[2].routineKey = Seed.legsKey
        let enrolled = ProgramStore.start(program, context: context, now: canvasToday)
        let lost = ProgramStore.setWeekday(1, dayID: "empuje", enrolled, context: context)
        #expect(lost.isEmpty)
        #expect(enrolled.sortedDays.map(\.preferredWeekday) == [5, 2, 1])
        #expect(try routine(Seed.legsKey, context).weekdays == [1, 5])
        let reopened = ModelContext(context.container)
        let legs = try routine(Seed.legsKey, reopened)
        #expect(ProgramStore.sessionPlan(for: legs, now: firstDayToday)?.day.id == "empuje")
        _ = SessionModel(routine: legs, context: reopened, clock: FixedClock(now: firstDayToday))
        try reopened.save()
        let reading = ModelContext(context.container)
        #expect(try openWorkout(legs.key, reading).programTag?.dayID == "empuje")
    }

    @Test("Sin día de origen, se avisa qué rutina pierde el lunes")
    func noWeekdayToExchange() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        enrolled.sortedDays[2].preferredWeekday = nil
        let legs = try routine(Seed.legsKey, context)
        let lost = ProgramStore.setWeekday(1, dayID: "empuje", enrolled, context: context)
        #expect(lost == [legs.localizedName])
        #expect(legs.weekdays.isEmpty)
        #expect(enrolled.sortedDays.map(\.preferredWeekday) == [nil, 2, 1])
        #expect(try routine(Seed.pushKey, context).weekdays == [1, 4])
    }

    @Test("Las cápsulas principales crecen hasta dos líneas y conservan los 52 puntos con texto corto")
    func programButtonHeight() {
        func height(_ title: String, _ size: DynamicTypeSize, wraps: Bool) -> CGFloat {
            let button = CapsuleButton(.primary, fullWidth: true, wraps: wraps) {} label: { Text(verbatim: title) }
            let host = UIHostingController(rootView: button.dynamicTypeSize(size))
            return host.sizeThatFits(in: CGSize(width: 240, height: 400)).height
        }
        #expect(height("Empezar", .large, wraps: true) == 52)
        #expect(height("Start", .large, wraps: false) == 52)
        for size in [DynamicTypeSize.xxxLarge, .accessibility1] {
            for title in ["Empezar fuerza de cuerpo completo", "Add to full body strength training"] {
                let two = height(title, size, wraps: true)
                #expect(two > height(title, size, wraps: false))
                #expect(two <= height("A\nB", size, wraps: true) + 1)
            }
        }
    }

    @Test("Cambiar el día de la semana mueve la rutina")
    func weekday() throws {
        let context = try makeContext()
        let enrolled = ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: canvasToday)
        ProgramStore.setWeekday(5, dayID: "empuje", enrolled, context: context)
        #expect(try routine(Seed.pushKey, context).weekdays == [5])
        #expect(enrolled.program?.days[2].preferredWeekday == 5)
        let own = Routine(key: "mia", name: "Mía", nameEN: "Mine", type: .pierna, estimatedMinutes: 40)
        own.weekdays = [6]
        context.insert(own)
        let lost = ProgramStore.setWeekday(6, dayID: "empuje", enrolled, context: context)
        #expect(lost.contains(own.localizedName))
        #expect(try routine(Seed.pullKey, context).weekdays == [2])
        #expect(own.weekdays.isEmpty, "Un día es de una sola rutina")
    }
}

@MainActor
@Suite("Programa v2 con los datos del canvas")
struct ProgramScreenTests {
    @Test("Al salir de una descarga no propone otra: lo ligero de esa semana no es una caída")
    func deloadIsNotADrop() throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        for workout in try context.fetch(FetchDescriptor<Workout>()) where workout.programTag?.week == 5 {
            for set in workout.sets ?? [] { set.weight *= 0.8; set.rpe = nil }
        }
        let enrolled = try #require(ProgramStore.active(in: context))
        #expect(try programData(context).deloadSuggestion != nil, "Sin descarga, esa caída sí se avisa")
        enrolled.sortedWeeks[4].kind = .deload
        try context.save()
        #expect(try programData(context).deloadSuggestion == nil)
    }

    @Test("Mover a sábado deja el viernes libre aunque el plan original fuera el jueves")
    func movedTwoDays() throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        let week = WeekPlan.week(containing: canvasToday)
        DaySwap.record(weekStart: week[0], from: 4, to: 6, in: context)
        let friday = try programData(context, now: week[4])
        #expect(friday.today?.isScheduledToday == false)
        #expect(friday.weekRows.last?.weekday == 6)
        let home = HoyData(now: week[4], routines: friday.routines, workouts: friday.workouts,
                           program: friday.enrolled, swaps: friday.swaps)
        #expect(home.days[4].kind == .rest)
        #expect(home.days[5].routineKey == Seed.pushKey)
    }

    @Test("Si dos sesiones cambian de lugar, Hoy y Programa ofrecen la misma rutina")
    func swapProgramDays() throws {
        let context = try makeContext()
        let monday = try #require(WeekPlan.week(containing: canvasToday).first)
        ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: monday)
        DaySwap.record(weekStart: monday, from: 1, to: 2, in: context)
        let data = try programData(context, now: monday)
        #expect(data.nextRoutine?.key == Seed.pullKey)
        #expect(data.today?.isScheduledToday == true)
        #expect(data.weekRows.map(\.state) == [.pending, .today, .pending])
    }

    @Test("Mover de jueves a viernes retira la acción hoy y no vuelve a moverla al pasado mañana")
    func movedWorkout() throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        let week = WeekPlan.week(containing: canvasToday)
        DaySwap.record(weekStart: try #require(week.first), from: 4, to: 5, in: context)
        let thursday = try programData(context)
        #expect(thursday.today?.isScheduledToday == false)
        #expect(thursday.weekRows.last?.weekday == 5)
        #expect(thursday.weekRows.last?.state == .next)
        let friday = try programData(context, now: week[4])
        #expect(friday.today?.isScheduledToday == true)
        #expect(friday.weekRows.last?.weekday == 5)
        #expect(friday.weekRows.last?.state == .today)
        let home = HoyData(now: week[4], routines: friday.routines, workouts: friday.workouts,
                           program: friday.enrolled, swaps: friday.swaps)
        #expect(home.days[4].routineKey == Seed.pushKey)
    }

    @Test("La sesión atrasada de Hoy y las fechas del programa coinciden, aunque no sea el día preferido")
    func missedMonday() throws {
        let context = try makeContext()
        let monday = try #require(WeekPlan.week(containing: canvasToday).first)
        ProgramStore.start(RetiredPrograms.pushPullLegs, context: context, now: monday)
        let data = try programData(context)
        #expect(data.nextRoutine?.key == Seed.legsKey)
        #expect(data.today?.isScheduledToday == true)
        #expect(data.weekRows.map(\.weekday) == [4, 5, 6])
        #expect(data.weekRows.map(\.state) == [.today, .pending, .pending])
        let sunday = try #require(WeekPlan.week(containing: canvasToday).last)
        let last = try programData(context, now: sunday)
        #expect(last.weekRows.map(\.weekday) == [7, nil, nil])
    }

    @Test("Semana 6 de 12, 16 de 17 sesiones a tiempo y hoy toca Empuje B")
    func canvas() throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        let data = try programData(context)
        #expect(data.status.currentWeek == 6)
        #expect(data.bigNumber == String(localized: "Semana \(6)"))
        #expect(data.status.onTimeSessions == 16)
        #expect(data.status.plannedToDate == 17)
        #expect(data.progressLine.contains(String(localized: "Hoy cierras la semana.")))
        #expect(data.nextRoutine?.key == Seed.pushKey)
        #expect(data.weekRows.map(\.state) == [.done, .done, .today])
        #expect(data.pathWeeks[5].isCurrent)
        #expect(data.pathWeeks[7].kind == .deload)
        #expect(data.trainingDays == "L · M · J")
        #expect(data.deloadValue == String(localized: "Semana \(8)"))
        #expect(data.deloadLegend == String(localized: "Semana \(8): descarga"))
        #expect(!data.pathAccessibility.isEmpty)
    }

    @Test("Cómo sube: press banca lineal, sentadilla 5/3/1 con TM 140, press inclinado 34 kg hoy, dominadas +2.5 kg extra")
    func rules() throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        let rows = try programData(context).ruleRows
        #expect(rows.map(\.id) == ["bench-press", "squat", "incline-db-press", "pull-up"])
        #expect(rows[0].unit == String(localized: "kg hoy"))
        #expect(rows[1].next == 125)
        #expect(rows[1].rule.contains("140"))
        #expect(rows[1].unit == String(localized: "kg"))
        #expect(rows[2].next == 34)
        #expect(rows[3].unit == String(localized: "kg extra"))
        #expect(rows[3].next == (rows[3].history.last ?? 0) + 2.5)
        #expect(rows.allSatisfy { $0.history.count == 5 })
    }

    @Test("El recomendado usa tus rutinas; la escalera de press banca va de 100 a 115 kg")
    func explore() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>())
        let data = ExploreData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>()), workouts: workouts,
                               activeProgramID: nil, catalog: RetiredPrograms.all)
        #expect(data.recommended?.id == RetiredPrograms.pushPullLegsID)
        let history = TrainingHistory(workouts: workouts.filter { $0.endedAt != nil && $0.startedAt < canvasToday })
        let exercises = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Exercise>()).map { ($0.key, $0) })
        let recommended = try #require(data.recommended)
        let preview = try #require(ProgramPreview.make(recommended, history: history, exercises: exercises))
        #expect(preview.stairs.first == 100)
        #expect(preview.stairs.last == 115)
        #expect(preview.stairs.count == 12)
        #expect(!preview.accessibility.isEmpty)
    }

    @Test("Todos los programas del catálogo son válidos y sus ejercicios existen")
    func catalog() throws {
        let context = try makeFreshContext()
        let keys = Set(try context.fetch(FetchDescriptor<Exercise>()).map(\.key))
        for program in ProgramCatalog.all + RetiredPrograms.all {
            #expect(program.validate().isEmpty, "\(program.id)")
            for day in program.days {
                for exercise in day.exercises { #expect(keys.contains(exercise.exerciseKey), "\(program.id): \(exercise.exerciseKey)") }
            }
            for key in program.keyLifts { #expect(program.exercisesByKey[key] != nil, "\(program.id): \(key)") }
        }
        #expect(Set(ProgramCatalog.all.map(\.id)).count == ProgramCatalog.all.count)
    }

    @Test("El carrusel de Entrenar: Empezar de cero, Músculo y Fuerza, sin el que ya sigues")
    func carousel() {
        let samples = ProgramSample.featured(excluding: nil)
        #expect(samples.map(\.id) == ["empezar", "musculo-3", "fuerza-3"])
        #expect(samples[0].bars.count == 12)
        #expect(samples[0].deloads.isEmpty)
        #expect(ProgramSample(RetiredPrograms.wendler).deloads == [3, 7, 11])
        #expect(ProgramSample.featured(excluding: "musculo-3").count == 2)
    }

    @Test("Plurales del programa en español e inglés")
    func plurals() throws {
        let es = Locale(identifier: "es_MX"), en = Locale(identifier: "en_US")
        #expect(String(localized: "Te faltan \(1) sesiones esta semana.", locale: es) == "Te falta 1 sesión esta semana.")
        #expect(String(localized: "Te faltan \(2) sesiones esta semana.", locale: es) == "Te faltan 2 sesiones esta semana.")
        let english = try #require(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        #expect(String(localized: "\(16) de \(17) sesiones a tiempo.", bundle: english, locale: en) == "16 of 17 sessions on time.")
        #expect(String(localized: "\(4) días · ciclos de \(4) semanas", bundle: english, locale: en) == "4 days · 4-week cycles")
        #expect(String(localized: "Te faltan \(1) sesiones esta semana.", bundle: english, locale: en) == "1 session left this week.")
    }
}

/// Programa y Explorar a 820 de ancho (tamaño regular, contenido centrado) y en AX3 a 402 de ancho. Con
/// `TEST_RUNNER_CENIT_CAPTURE_DIR` guarda las imágenes (`regular-programa.png`, `regular-programa-ax3.png`…).
@MainActor
@Suite("Programas: tamaño regular y AX3", .serialized)
struct ProgramRegularWidthTests {
    @Test(arguments: ["programa", "explorar"])
    func regularAndAX3(_ screen: String) throws {
        let context = try makeContext()
        ProgramDemo.prepare(context: context, today: canvasToday)
        let app = AppModel(clock: FixedClock(now: canvasToday))
        let view = NavigationStack {
            if screen == "programa" { ProgramView() } else { ProgramDeckView(onActive: {}, onStarted: {}, onImport: {}) }
        }
        .environment(app)
        .modelContainer(context.container)
        let renderer = RegularWidthTests()
        let wide = try renderer.render(view, name: screen)
        #expect(wide.size == RegularWidthTests.size)
        let ax3 = try renderer.render(view.dynamicTypeSize(.accessibility3), name: "\(screen)-ax3", style: .dark,
                                      size: CGSize(width: 402, height: 2400), regular: false)
        #expect(ax3.size.width == 402)
    }
}
