import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Los programas de la app contra su documento: lo que se aprobó es lo que se entrena, sean ocho o treinta.
private struct ProgramSheetFile: Decodable {
    struct Entry: Decodable {
        var ejercicio: String, series: Int, reps: String, descanso: Int, pareja: Int?, tiempo: Bool
        var numbers: [Int] { reps.split { !$0.isNumber }.compactMap { Int($0) } }
    }
    struct Day: Decodable { var es: String, en: String, tipo: String, minutos: Int, veces: Double, ejercicios: [Entry] }
    struct Sheet: Decodable {
        var id: String, es: String, en: String, para: String, paraEn: String, pierdes: String
        var base: [String]
        var dias: [Day]
        var seriesPorMusculo: [String: Double]
        /// Cuántas semanas dura y en qué días cae (1 = lunes).
        var semanas: Int, semana: [Int]
    }
    struct Claim: Decodable { var es: String, en: String, fuentes: [String], quienes: [String] }

    var programas: [Sheet]
    var afirmaciones: [String: Claim]
    var fuentes: [String: String]

    static func load() throws -> ProgramSheetFile {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/programas.json")
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }
}

private func offered(_ id: String) throws -> Program { try #require(ProgramCatalog.program(id), "\(id)") }

private extension Program {
    /// Los días distintos: con días que se alternan, cada uno una vez.
    var distinctDays: [ProgramDay] { rotation ?? days }
}

private extension ProgramGuide {
    var texts: [ProgramText] {
        [audience, notFor, how, gains, tradeoff, level, equipment, progression].compactMap(\.self)
            + explanation.map(\.text) + days.map(\.about)
    }
}

@Suite("Programas: los datos")
struct ProgramasDataTests {
    @Test("Mismos ejercicios, series, reps, descansos, parejas y minutos que el documento aprobado")
    func matchesTheSheet() throws {
        let file = try ProgramSheetFile.load()
        #expect(ProgramCatalog.all.map(\.id) == file.programas.map(\.id))
        #expect(try ProgramLibrary.read().programs == ProgramCatalog.all && !ProgramCatalog.all.isEmpty)
        for sheet in file.programas {
            let program = try #require(ProgramCatalog.program(sheet.id))
            #expect(program.name == ProgramText(sheet.es, en: sheet.en))
            #expect(program.weeksCount == sheet.semanas, "\(sheet.id)")
            #expect(program.days.map(\.preferredWeekday) == sheet.semana, "\(sheet.id)")
            #expect(program.distinctDays.map(\.name) == sheet.dias.map { ProgramText($0.es, en: $0.en) })
            #expect(program.distinctDays.map(\.trainingType) == sheet.dias.map(\.tipo))
            #expect(program.distinctDays.map(\.estimatedMinutes) == sheet.dias.map { $0.minutos })
            for (day, expected) in zip(program.distinctDays, sheet.dias) {
                #expect(day.exercises.map(\.exerciseKey) == expected.ejercicios.map(\.ejercicio))
                for (exercise, entry) in zip(day.exercises, expected.ejercicios) {
                    let place = "\(sheet.id), \(day.name.es), \(entry.ejercicio)"
                    #expect(exercise.sets == entry.series, "\(place)")
                    #expect(exercise.restSeconds == entry.descanso, "\(place)")
                    #expect(exercise.pair == entry.pareja, "\(place)")
                    let done: [Int?] = entry.tiempo ? [exercise.seconds, exercise.maxSeconds] : [exercise.reps, exercise.maxReps]
                    #expect(done.compactMap(\.self) == entry.numbers, "\(place)")
                    #expect((exercise.seconds != nil) == entry.tiempo, "\(place)")
                }
            }
        }
    }

    @Test("Cada uno dura lo suyo, y «Músculo, 5 días» cae de lunes a viernes, como promete")
    func weeksAndDays() throws {
        #expect(try offered("de-regreso").weeksCount == 6)
        #expect(try offered("de-viaje").weeksCount == 3)
        #expect(try offered("empezar").weeksCount == 12)
        #expect(try offered("musculo-5").days.map(\.preferredWeekday) == [1, 2, 3, 4, 5])
        // Los días de pierna, y los de brazos, no caen seguidos.
        #expect(try offered("gluteo-pierna").days.map(\.preferredWeekday) == [1, 2, 3, 5])
        #expect(try offered("brazos").days.map(\.preferredWeekday) == [1, 2, 3, 5])
    }

    @Test("Las series por músculo cuadran con el documento: el principal cuenta 1 y los que ayudan, media")
    @MainActor
    func setsPerMuscle() throws {
        let context = try makeFreshContext()
        let library = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Exercise>()).map { ($0.key, $0) })
        let names: [MuscleGroup: String] = [.chest: "pecho", .back: "espalda", .shoulders: "hombro", .biceps: "bíceps",
                                            .triceps: "tríceps", .legs: "pierna", .glutes: "glúteo", .core: "core",
                                            .cardio: "cardio"]
        for sheet in try ProgramSheetFile.load().programas {
            let program = try #require(ProgramCatalog.program(sheet.id))
            var count: [String: Double] = [:]
            for (day, expected) in zip(program.distinctDays, sheet.dias) {
                for exercise in day.exercises {
                    let found = try #require(library[exercise.exerciseKey], "\(exercise.exerciseKey) no está en la biblioteca")
                    let sets = Double(exercise.sets) * expected.veces
                    count[try #require(names[found.muscle]), default: 0] += sets
                    for helper in found.secondaryMuscles { count[try #require(names[helper]), default: 0] += sets / 2 }
                }
            }
            #expect(count == sheet.seriesPorMusculo, "\(sheet.id)")
        }
    }

    @Test("Ninguno promete ni supone: sin peso de arranque, sin proyección y con sus levantamientos en el programa")
    func noPromises() {
        for program in ProgramCatalog.all {
            #expect(program.projection == nil && program.source == .catalog, "\(program.id)")
            #expect(program.distinctDays.flatMap(\.exercises).allSatisfy { $0.startWeight == nil }, "\(program.id)")
            #expect(program.validate().isEmpty, "\(program.id)")
            #expect(program.keyLifts.allSatisfy { key in program.distinctDays.contains { $0.exercises.contains { $0.exerciseKey == key } } })
        }
    }

    @Test("Cada programa dice en español e inglés para quién es, qué pierdes y en qué se apoya")
    func guides() throws {
        let file = try ProgramSheetFile.load()
        #expect(ProgramGuide.all.map(\.id) == ProgramCatalog.all.map(\.id))
        for sheet in file.programas {
            let guide = try #require(ProgramGuide.guide(sheet.id))
            let program = try #require(ProgramCatalog.program(sheet.id))
            #expect(guide.audience == ProgramText(sheet.para, en: sheet.paraEn))
            #expect(guide.tradeoff.es == sheet.pierdes)
            #expect(guide.claims == sheet.base && guide.evidence.count == sheet.base.count)
            #expect(guide.daysPerWeek.last == program.daysPerWeek)
            // La explicación breve: cada idea con su estudio. Y una línea por día.
            #expect((2...4).contains(guide.explanation.count), "\(sheet.id)")
            for idea in guide.explanation {
                #expect(idea.who != nil && sheet.base.contains(idea.claim ?? ""), "\(sheet.id), a quién se estudió: \(idea.text.es)")
                #expect(!idea.studies.isEmpty && idea.sources.count == idea.studies.count, "\(sheet.id): \(idea.text.es)")
            }
            #expect(guide.days.map(\.id) == program.distinctDays.map(\.id), "\(sheet.id)")
            for day in program.days + program.inWeek(2).days { #expect(guide.about(day, in: program) != nil, "\(sheet.id), \(day.name.es)") }
            #expect(guide.days.allSatisfy { $0.about.es.count <= 90 && $0.about.en.count <= 90 }, "\(sheet.id): cabe en una línea o dos")
            // Se puede empezar con cualquiera de los días por semana que ofrece.
            for count in guide.daysPerWeek {
                let chosen = try #require(ProgramCatalog.program(sheet.id, daysPerWeek: count))
                #expect(chosen.daysPerWeek == count && chosen.validate().isEmpty)
                #expect(Set(chosen.days.map(\.name)) == Set(program.distinctDays.map(\.name)))
            }
            #expect(ProgramCatalog.program(sheet.id, daysPerWeek: 7) == nil)
        }
        for claim in ProgramClaim.all {
            let expected = try #require(file.afirmaciones[claim.id])
            #expect(claim.text == ProgramText(expected.es, en: expected.en))
            #expect([claim.who.es, claim.who.en] == expected.quienes, "\(claim.id): a quién se estudió")
            #expect(claim.studies == expected.fuentes)
            #expect(!claim.sources.isEmpty && claim.sources.count == claim.studies.count, "\(claim.id) cita un estudio que falta")
        }
        for study in ProgramStudy.all {
            #expect(study.pubMedID == file.fuentes[study.id])
            #expect(study.url?.absoluteString == "https://pubmed.ncbi.nlm.nih.gov/\(study.pubMedID)/")
            #expect(!study.pubMedID.isEmpty && study.pubMedID.allSatisfy(\.isNumber))
            let used = ProgramClaim.all.flatMap(\.studies) + ProgramGuide.all.flatMap(\.explanation).flatMap(\.studies)
            #expect(used.contains(study.id), "\(study.id) no apoya nada")
        }
    }

    /// El catálogo ya no lo decía, pero el primer día, el inicio y Explorar prometían «Planes probados».
    @Test("Ninguna pantalla presume los planes de probados ni de hechos por especialistas")
    func screensMakeNoPromises() throws {
        // La clave es el texto en español; el valor, su inglés.
        let bundle = try #require(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        let file = try #require(bundle.url(forResource: "Localizable", withExtension: "strings"))
        let texts = try #require(NSDictionary(contentsOf: file) as? [String: String])
        #expect(texts.count > 1000)
        #expect(texts["Porcentajes por semana"] == "Percentages by week")
        #expect(texts["5/3/1 de Wendler"] == "Wendler's 5/3/1")
        for (key, text) in texts {
            if key != "5/3/1 de Wendler" {
                #expect(!key.contains("5/3/1") && !text.contains("5/3/1"), "\(key): \(text)")
            }
            for word in ["planes probados", "programas probados", "proven plan", "proven program", "especialistas", "by experts", "by specialists"] {
                #expect(!key.localizedStandardContains(word) && !text.localizedStandardContains(word), "\(key): \(text)")
            }
        }
    }

    @Test("Los textos están en los dos idiomas y no dicen que los hizo un especialista ni que están probados")
    func wording() {
        let days = ProgramCatalog.all.flatMap(\.distinctDays).map(\.name)
        let programs = ProgramCatalog.all.flatMap { [$0.name, $0.summary] }
        let claims = ProgramClaim.all.flatMap { [$0.text, $0.who, $0.gap] }
        let all = days + programs + ProgramGuide.all.flatMap(\.texts) + claims + ProgramLibrary.shared.ownCriteria + ProgramStudy.all.map(\.kind)
        let forbidden = ["especialista", "specialist", "expert", "probado", "proven", "garantiza", "guarantee", "wendler", "5/3/1", "gzcl"]
        for text in all {
            #expect(!text.es.isEmpty && !text.en.isEmpty && text.es != text.en, "\(text.es)")
            // «No se ha probado» dice justo lo contrario de lo que se cuida aquí.
            let es = text.es.replacingOccurrences(of: "no se ha probado", with: "")
            for word in forbidden {
                #expect(!es.localizedStandardContains(word) && !text.en.localizedStandardContains(word), "\(word): \(text.es)")
            }
        }
    }
}

@MainActor
@Suite("Programas: quien ya sigue uno que salió")
struct RetiredProgramsTests {
    private func enrolled(_ context: ModelContext) throws -> EnrolledProgram { try #require(ProgramStore.active(in: context)) }

    @Test("Los que salieron ya no se ofrecen, y ningún programa nuevo usa su id")
    func notOffered() {
        #expect(Set(RetiredPrograms.all.map(\.id)) == ProgramCatalog.retiredIDs)
        #expect(ProgramCatalog.retiredIDs.isDisjoint(with: ProgramCatalog.all.map(\.id)))
        for id in ProgramCatalog.retiredIDs {
            #expect(ProgramCatalog.program(id) == nil, "\(id)")
            #expect(!ProgramCatalog.featured.contains(id), "\(id)")
        }
        #expect(ProgramCatalog.featured.allSatisfy { ProgramCatalog.program($0) != nil })
    }

    @Test("Lo conserva completo: su sesión de hoy sale igual y puede seguir hasta el final", arguments: RetiredPrograms.all)
    func keepsIt(_ program: Program) throws {
        let context = try makeFreshContext()
        ProgramStore.start(program, context: context, now: canvasToday)
        let mine = try enrolled(context)
        let kept = try #require(mine.program)
        #expect(kept.id == program.id && kept.name == program.name && kept.weeksCount == program.weeksCount)
        #expect(kept.days.map(\.exercises) == program.days.map(\.exercises))
        let key = try #require(mine.sortedDays.first?.routineKey)
        let routine = try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
        let session = try #require(ProgramStore.sessionPlan(for: routine, now: canvasToday))
        #expect(session.program.id == program.id)
        #expect(session.day.exercises == program.days.first?.exercises)
    }

    @Test("También después de restaurar su respaldo")
    func survivesBackup() throws {
        let source = try makeFreshContext()
        ProgramStore.start(RetiredPrograms.wendler, context: source, now: canvasToday)
        let backup = try CenitBackup.read(try BackupExport.make(from: source, now: canvasToday).encoded())
        let target = try makeFreshContext()
        try BackupRestore.apply(backup, to: target)
        let program = try #require(try enrolled(target).program)
        #expect(program.id == RetiredPrograms.wendlerID)
        #expect(program.days.map(\.exercises) == RetiredPrograms.wendler.days.map(\.exercises))
    }

    @Test("Se va solo cuando lo dejas o empiezas otro")
    func untilYouSwitch() throws {
        let context = try makeFreshContext()
        let old = ProgramStore.start(RetiredPrograms.upperLower, context: context, now: canvasToday)
        let new = try ProgramStore.start(offered("torso-pierna-4"), context: context, now: canvasToday.addingTimeInterval(60))
        #expect(old.endedAt != nil)
        #expect(try enrolled(context).runID == new.runID)
        // Las rutinas del anterior se quedan aparte: el nuevo hace las suyas.
        #expect(Set(old.sortedDays.map(\.routineKey)).isDisjoint(with: new.sortedDays.map(\.routineKey)))
    }
}

@MainActor
@Suite("Programas: entrenarlos")
struct ProgramasTrainingTests {
    private static let monday = WeekPlan.calendar.date(from: DateComponents(year: 2026, month: 10, day: 19, hour: 8))!

    private func day(_ offset: Int) -> Date { WeekPlan.calendar.date(byAdding: .day, value: offset, to: Self.monday)! }

    private func routine(_ key: String, _ context: ModelContext) throws -> Routine {
        try #require(try context.fetch(FetchDescriptor<Routine>(predicate: #Predicate { $0.key == key })).first)
    }

    /// Una sesión terminada de una rutina: las series de un ejercicio con el mismo peso y reps.
    @discardableResult
    private func train(_ routineKey: String, _ exerciseKey: String, weight: Double, reps: Int, target: Int? = nil, sets: Int = 3,
                       rpe: Double? = nil, seconds: Int? = nil, at date: Date, _ context: ModelContext) throws -> Workout {
        let workout = Workout(startedAt: date, routineName: routineKey, routineKey: routineKey, type: .full)
        workout.endedAt = date.addingTimeInterval(45 * 60)
        context.insert(workout)
        let exercise = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == exerciseKey })).first)
        for index in 0..<sets {
            let log = SetLog(ref: SetRef(slot: exerciseKey, index: index), exerciseID: exerciseKey, kind: seconds == nil ? .normal : .timed,
                             side: .both, performance: SetPerformance(weight: weight, reps: reps), seconds: seconds, rpe: rpe,
                             completedAt: date)
            let spec: SetSpec = seconds.map { .timed(seconds: $0) } ?? .work(weight, reps: target ?? reps)
            let set = WorkoutSet(order: index, exercise: exercise, log: log, target: spec)
            context.insert(set)
            set.workout = workout
        }
        try context.save()
        return workout
    }

    private func plan(_ routineKey: String, _ context: ModelContext, now: Date) throws -> Planner.Plan {
        Planner.plan(for: try routine(routineKey, context), history: TrainingHistory(context: context, before: now), now: now)
    }

    private func sets(_ exerciseKey: String, in plan: Planner.Plan) throws -> [SetSpec] {
        try #require(plan.exercises.first { $0.exerciseID == exerciseKey }).sets
    }

    private func screen(_ context: ModelContext, now: Date) throws -> ProgramData {
        let enrolled = try #require(ProgramStore.active(in: context))
        return ProgramData(program: try #require(enrolled.program), mode: .active(enrolled), now: now,
                           routines: try context.fetch(FetchDescriptor<Routine>()), workouts: try context.fetch(FetchDescriptor<Workout>()),
                           exercises: try context.fetch(FetchDescriptor<Exercise>()))
    }

    @Test("Cómo sube usa la banca del jueves, con el historial del lunes", arguments: [MassUnit.kilograms, .pounds])
    func thursdayBench(_ unit: MassUnit) throws {
        try WeightDisplay.$scope.withValue(WeightDisplay.Box(unit)) {
            try ActiveGym.$scope.withValue(ActiveGym.Box(.standard(for: .kilograms))) {
                let context = try makeFreshContext()
                let enrolled = try ProgramStore.start(offered("fuerza-4"), context: context, now: Self.monday)
                for (index, lift) in ["bench-press", "squat"].enumerated() {
                    let key = enrolled.sortedDays[index].routineKey
                    let workout = try train(key, lift, weight: 100, reps: 4, sets: 4, rpe: 8, at: day(index), context)
                    ProgramStore.tag(workout, routine: try routine(key, context), context: context, now: day(index))
                    try context.save()
                }
                let reopened = ModelContext(context.container)
                let data = try screen(reopened, now: day(3))
                let key = try #require(data.nextRoutine?.key)
                #expect(key == "fuerza-4-press-militar-pesado")
                let bench = try sets("bench-press", in: plan(key, reopened, now: day(3))).filter(\.kind.isWorking)
                #expect(bench.map(\.reps) == [7, 7, 7])
                #expect(bench.map(\.weight) == [87.5, 87.5, 87.5])
                let row = try #require(data.ruleRows.first { $0.id == "bench-press" })
                #expect(row.next == bench.first?.weight && row.history.isEmpty)
                #expect(row.unit == String(localized: "\(MassText.symbol()) hoy"))
                #expect(row.accessibility.contains(MassText.number(87.5)))
            }
        }
    }

    @Test("Borrar y recrear la rutina mantiene el turno y permite cerrar la semana")
    func restoreMissingDay() throws {
        let context = try makeFreshContext()
        let start = try ProgramStore.start(offered("fuerza-3"), context: context, now: Self.monday)
        let id = start.sortedDays[0].dayID
        RoutineDeletion.delete(try routine(start.sortedDays[0].routineKey, context), context: context)
        let repair = ModelContext(context.container)
        let missing = try screen(repair, now: Self.monday)
        let row = try #require(missing.weekRows.first { $0.id == id })
        #expect(row.state == .missing && row.detail == String(localized: "Sin rutina"))
        #expect(missing.nextRoutine == nil)
        let enrolled = try #require(missing.enrolled)
        try #require(ProgramStore.restoreRoutine(dayID: id, enrolled, context: repair, now: Self.monday))
        let reopened = ModelContext(context.container)
        let data = try screen(reopened, now: Self.monday)
        let restored = try #require(data.nextRoutine)
        #expect(restored.weekdays == [1] && !restored.sortedItems.isEmpty)
        #expect(data.routines.count == 3)
        for (index, lift) in ["squat", "deadlift", "bench-press"].enumerated() {
            let now = day(index * 2)
            let next = try #require(try screen(reopened, now: now).nextRoutine)
            let workout = try train(next.key, lift, weight: 80, reps: 4, at: now, reopened)
            ProgramStore.tag(workout, routine: next, context: reopened, now: now)
            #expect(workout.programTag == ProgramSessionTag(runID: start.runID, week: 1, dayID: start.sortedDays[index].dayID))
            try reopened.save()
        }
        let reading = ModelContext(context.container)
        let result = try screen(reading, now: day(7))
        #expect(result.status.currentWeek == 2 && result.status.completedSessions == 3)
        #expect(result.nextRoutine?.key == restored.key)
    }

    // MARK: Empezar de cero: A y B se alternan

    @Test("Con tres días: A, B, A y la semana que sigue B, A, B, con dos rutinas y no tres")
    func alternates() throws {
        let context = try makeFreshContext()
        let enrolled = try ProgramStore.start(offered("empezar"), context: context, now: Self.monday)
        let a = "empezar-cuerpo-completo-a", b = "empezar-cuerpo-completo-b"
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 2)
        let program = try #require(enrolled.program)
        #expect(program.inWeek(1).days.map(\.routineKey) == [a, b, a])
        #expect(program.inWeek(2).days.map(\.routineKey) == [b, a, b])
        #expect(program.inWeek(3).days.map(\.routineKey) == [a, b, a])
        #expect(program.inWeek(2).days.map(\.preferredWeekday) == [1, 3, 5])

        for (offset, key, slot) in [(0, a, "1"), (2, b, "2"), (4, a, "3"), (7, b, "1")] {
            let now = day(offset)
            #expect(ProgramStore.sessionPlan(for: try routine(key, context), now: now)?.day.name.es
                == (key == a ? "Cuerpo completo A" : "Cuerpo completo B"))
            let lift = key == a ? "goblet-squat" : "leg-press"
            let workout = try train(key, lift, weight: 20, reps: 10, target: 8, at: now, context)
            ProgramStore.tag(workout, routine: try routine(key, context), context: context, now: now)
            #expect(workout.programTag?.dayID == slot, "día \(offset)")
            #expect(workout.programTag?.week == (offset < 7 ? 1 : 2), "día \(offset)")
            try context.save()
        }
    }

    @Test("Recuperar B en la segunda semana de A/B/A no reemplaza A")
    func restoreRotation() throws {
        let context = try makeFreshContext()
        let enrolled = try ProgramStore.start(offered("empezar"), context: context, now: Self.monday)
        let keys = enrolled.sortedDays.map(\.routineKey)
        for (index, key) in keys.enumerated() {
            let now = day(index * 2)
            let lift = index == 1 ? "leg-press" : "goblet-squat"
            let workout = try train(key, lift, weight: 20, reps: 10, at: now, context)
            ProgramStore.tag(workout, routine: try routine(key, context), context: context, now: now)
            try context.save()
        }
        RoutineDeletion.delete(try routine(keys[1], context), context: context)
        let editing = ModelContext(context.container)
        let missing = try screen(editing, now: day(7))
        #expect(missing.weekRows.map(\.state) == [.missing, .pending, .missing])
        let active = try #require(missing.enrolled)
        try #require(ProgramStore.restoreRoutine(dayID: "1", active, context: editing, now: day(7)))
        let reopened = ModelContext(context.container)
        let restored = try screen(reopened, now: day(7))
        #expect(restored.routines.count == 2 && restored.status.completedSessions == 3)
        #expect(restored.program.days.map(\.routineKey) == [keys[1], keys[0], keys[1]])
        #expect(restored.program.inWeek(3).days.map(\.routineKey) == keys)
    }

    @Test("Con dos días: A y B, iguales todas las semanas")
    func twoDays() throws {
        let program = try #require(ProgramCatalog.program("empezar", daysPerWeek: 2))
        #expect(program.id == "empezar")
        #expect(program.days.map(\.preferredWeekday) == [1, 4])
        for week in 1...3 {
            #expect(program.inWeek(week).days.map(\.name.es) == ["Cuerpo completo A", "Cuerpo completo B"])
        }
    }

    // MARK: Parejas, descanso y tiempo

    @Test("Poco tiempo: los ejercicios van en pareja desde la rutina hasta la sesión")
    func pairs() throws {
        let context = try makeFreshContext()
        try ProgramStore.start(offered("poco-tiempo"), context: context, now: Self.monday)
        #expect(try plan("poco-tiempo-rapido-a", context, now: Self.monday).exercises.map(\.supersetGroup) == [1, 1, 2, 2])
    }

    @Test("Se descansa lo que dice el programa, salvo que hayas elegido otro descanso")
    func rest() throws {
        let context = try makeFreshContext()
        try ProgramStore.start(offered("fuerza-4"), context: context, now: Self.monday)
        let info = try plan("fuerza-4-peso-muerto-pesado", context, now: Self.monday).info
        let mine = RestPreferences.session(nil, info: info)
        #expect(mine.byExercise["deadlift"] == .fixed(seconds: 210))
        #expect(mine.byExercise["back-extension"] == .fixed(seconds: 90))
        // El general que elegiste gana.
        let general = RestPreferences.session(.fixed(seconds: 60), info: info)
        #expect(general.always == .fixed(seconds: 60) && general.byExercise.isEmpty)
        // Y el del ejercicio también.
        let lift = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "deadlift" })).first)
        lift.restSetting = .fixed(seconds: 300)
        let own = RestPreferences.session(nil, info: try plan("fuerza-4-peso-muerto-pesado", context, now: Self.monday).info)
        #expect(own.byExercise["deadlift"] == .fixed(seconds: 300))
    }

    @Test("La plancha va por tiempo: 30 segundos, sube de 5 en 5 si los aguantas y no pasa de 60")
    func plank() throws {
        let context = try makeFreshContext()
        try ProgramStore.start(offered("en-casa"), context: context, now: Self.monday)
        #expect(try sets("plank", in: plan("en-casa-casa-b", context, now: Self.monday)) == Array(repeating: .timed(seconds: 30), count: 3))
        try train("en-casa-casa-b", "plank", weight: 0, reps: 0, seconds: 40, at: day(1), context)
        #expect(try sets("plank", in: plan("en-casa-casa-b", context, now: day(2))).map(\.seconds) == [45, 45, 45])
        try train("en-casa-casa-b", "plank", weight: 0, reps: 0, seconds: 80, at: day(3), context)
        #expect(try sets("plank", in: plan("en-casa-casa-b", context, now: day(4))).map(\.seconds) == [60, 60, 60])
    }

    // MARK: El peso

    @Test("Sin historial no supone cuánto cargas: el peso queda por elegir")
    func noWeightYet() throws {
        let context = try makeFreshContext()
        try ProgramStore.start(offered("fuerza-3"), context: context, now: Self.monday)
        let squat = try sets("squat", in: plan("fuerza-3-sentadilla", context, now: Self.monday))
        #expect(squat.count == 3 && squat.allSatisfy { $0.weight == 0 && $0.reps == 4 })
        let enrolled = try #require(ProgramStore.active(in: context))
        let data = ProgramData(program: try #require(enrolled.program), mode: .active(enrolled), now: Self.monday,
                               routines: try context.fetch(FetchDescriptor<Routine>()), workouts: [],
                               exercises: try context.fetch(FetchDescriptor<Exercise>()))
        #expect(!data.hasStartWeights)
        #expect(data.ruleRows.allSatisfy { $0.isStart && !$0.suggestsStart })
        #expect(!ProgramView.startMessage(data).contains(String(localized: "Los pesos de inicio son una sugerencia: cámbialos en Cómo sube.")))
    }

    @Test("Pesado un día y moderado otro: el moderado empieza más ligero y cada uno sube con lo suyo")
    func heavyAndModerate() throws {
        let context = try makeFreshContext()
        // Ninguno de los que se ofrecen sube así con dos bandas de reps: se arma con Fuerza, 3 días.
        var program = try offered("fuerza-3")
        let light = try #require(program.days[2].exercises.firstIndex { $0.exerciseKey == "squat" })
        program.days[2].exercises[light].reps = 6
        program.days[2].exercises[light].maxReps = 8
        program.days[2].exercises[light].rule = .doubleProgression(minReps: 6, maxReps: 8, increment: 5)
        ProgramStore.start(program, context: context, now: Self.monday)
        #expect(program.variesByDay("squat") && !program.variesByDay("deadlift"))
        try train("fuerza-3-sentadilla", "squat", weight: 100, reps: 4, rpe: 8, at: Self.monday, context)
        // La primera vez del día moderado sale de lo que hiciste pesado, con menos peso.
        let first = try #require(try sets("squat", in: plan("fuerza-3-press-banca", context, now: day(4))).first)
        #expect(first.weight > 60 && first.weight < 100 && first.reps == 6)
        try train("fuerza-3-press-banca", "squat", weight: 80, reps: 8, target: 6, rpe: 8, at: day(4), context)
        // El pesado sigue en 100, no en los 80 de la última vez; el moderado sube desde 80, no desde 100.
        let heavy = try #require(try sets("squat", in: plan("fuerza-3-sentadilla", context, now: day(7))).first)
        #expect(heavy.weight == 100)
        try train("fuerza-3-sentadilla", "squat", weight: 100, reps: 5, target: 4, rpe: 8, at: day(7), context)
        let moderate = try #require(try sets("squat", in: plan("fuerza-3-press-banca", context, now: day(11))).first)
        #expect(moderate.weight == 85)
    }
}
