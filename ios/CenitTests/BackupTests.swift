import Testing
import Foundation
import SwiftData
import CenitCore
@testable import Cenit

/// Un almacén con todo lo que guarda la app: el ejemplo (cinco rutinas y cinco semanas), ejercicios propios con foto,
/// ediciones del catálogo, un programa con su avance, gimnasios, días movidos, metas con peso meta y pausas, perfil,
/// ajustes, la bienvenida, un cambio del asistente y una sesión en curso.
@MainActor
func richBackupContext() throws -> ModelContext {
    let context = try makeContext()
    LibraryCatalog.ensure(in: context)

    let custom = Exercise(key: "propio-remo-kroc", name: "Remo Kroc", nameEN: "Kroc row", equipment: "Mancuernas",
                          equipmentEN: "Dumbbells", muscle: .back, load: .dumbbells)
    custom.isCustom = true
    custom.nameLanguage = "es"
    custom.photoData = Data((0..<4096).map { UInt8($0 % 251) })
    custom.secondaryMuscles = [.biceps, .shoulders]
    custom.isUnilateral = true
    custom.measure = .weightAndReps
    custom.progression = .linear(increment: 2)
    custom.restSetting = .fixed(seconds: 90)
    custom.note = "Banco bajo"
    custom.createdAt = canvasToday
    context.insert(custom)
    let bigPhoto = Exercise(key: "propio-foto-grande", name: "Plancha con peso", nameEN: "", muscle: .core, load: .bodyweight)
    bigPhoto.isCustom = true
    bigPhoto.measure = .time
    bigPhoto.photoData = Data(count: CenitBackup.photoLimitBytes + 1)
    context.insert(bigPhoto)

    // Lo que se le cambió al catálogo.
    let all = try context.fetch(FetchDescriptor<Exercise>())
    let bench = try #require(all.first { $0.key == "bench-press" })
    bench.note = "Agarre medio"
    bench.progression = .linear(increment: 2.5)
    bench.restSetting = .manual
    try #require(all.first { $0.key == "face-pull" }).isHidden = true

    // La rutina: un Training Max, una nota fijada y una serie con tramos.
    let push = try pushRoutine(context)
    let item = try #require(push.sortedItems.first)
    item.trainingMax = 120
    item.pinnedNote = "Muesca 3"
    item.pinnedNoteEN = "Notch 3"
    let drop = RoutineSet(order: 99, spec: SetSpec(kind: .drop, weight: 30, reps: 10, side: .left, targetRPE: 9, dropWeights: [22.5, 15]))
    context.insert(drop)
    drop.item = item

    // Una sesión pasada con Salud, programa, tramos, lado y nota.
    let past = try #require(try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)])).last)
    past.healthWorkoutID = UUID().uuidString
    past.activeKilocalories = 312.5
    past.averageHeartRate = 121
    past.peakHeartRate = 168
    past.estimatedEffortScore = 7
    past.effort = .hard
    past.notes = "Buen día"
    past.programTag = ProgramSessionTag(runID: "corrida", week: 2, dayID: "dia-1")
    let set = try #require(past.sortedSets.first)
    set.dropSegmentsData = try JSONEncoder().encode([SetPerformance(weight: 40, reps: 6)])
    set.sideRaw = SetSide.right.rawValue
    set.note = "Se sintió pesado"
    set.rpe = 8.5

    // Programa, gimnasios, días movidos.
    let program = ProgramStore.start(try #require(ProgramCatalog.all.first), context: context, now: canvasToday)
    program.trainingMaxes = ["squat": 140]
    program.closedCycles = ["squat#1"]
    GymStore.seedCanvas(in: context, now: canvasToday, publish: false, unit: .kilograms)
    DaySwap.record(weekStart: canvasToday, from: 2, to: 3, in: context)
    DaySwap.assign(weekStart: canvasToday, weekday: 6, routineKey: Seed.legsKey, in: context)
    // Tu peso anotado a mano (dos días).
    context.insert(BodyWeightEntry(date: canvasToday.addingTimeInterval(-3 * 86_400), kilograms: 79.6))
    context.insert(BodyWeightEntry(date: canvasToday.addingTimeInterval(-3_600), kilograms: 78.9))

    // Lo escrito sobre una rutina. El programa de arriba ya puso la explicación de las suyas.
    RoutineNotes.write("Llegar con agua", for: Seed.pushKey, in: context, now: canvasToday)
    let explained = try #require(try context.fetch(FetchDescriptor<RoutineNote>(sortBy: [SortDescriptor(\.routineKey)]))
        .first { $0.explanationData != nil }?.routineKey)
    RoutineNotes.editExplanation("Lo mío primero", for: explained, in: context, now: canvasToday)

    // Metas, perfil, ajustes, preferencias y la bienvenida.
    let goals = WeeklyGoals.current(in: context)
    goals.workouts = 4
    goals.bodyWeightGoal = 78.5
    goals.setByYouAt = canvasToday
    goals.pauses = [StreakPause(start: canvasToday.addingTimeInterval(-86_400 * 30), end: canvasToday.addingTimeInterval(-86_400 * 25),
                                reason: .travel)]
    let profile = UserProfile.current(in: context)
    profile.name = "Ana López"
    profile.photoData = Data(repeating: 9, count: 512)
    profile.birthDate = canvasToday.addingTimeInterval(-86_400 * 365 * 31)
    profile.heightCentimeters = 168
    profile.bodyMassKilograms = 64.2
    profile.focus = .muscle
    let settings = AppSettings.current(in: context)
    settings.massUnit = .pounds
    settings.reminderEnabled = true
    settings.reminderMinutes = 390
    settings.keepScreenOn = false
    let preferences = Preferences.current(in: context)
    preferences.benchMode = true
    preferences.restSetting = .fixed(seconds: 150)
    let onboarding = OnboardingState.current(in: context)
    onboarding.daysPerWeek = 4
    onboarding.plannedWeekdays = [1, 2, 4, 5]
    onboarding.completedAt = canvasToday.addingTimeInterval(-86_400 * 40)

    PersistentAgentChangeLog(context: context).record(AgentChange(
        date: canvasToday, actor: .localModel(name: "apple-on-device"), tool: "routine.rename",
        edits: [.update(entity: EntityRef(kind: "routine", id: Seed.pushKey), field: "name", from: .string("Empuje B"),
                        to: .string("Empuje fuerte"))]))
    try context.save()

    // La sesión en curso, con una serie hecha.
    let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday))
    model.primaryAction()
    try context.save()
    return context
}

/// Un almacén recién instalado: solo el catálogo.
@MainActor
func emptyBackupContext() throws -> ModelContext {
    let context = ModelContext(try CenitSchema.makeContainer(inMemory: true))
    Seed.catalog(in: context)
    LibraryCatalog.ensure(in: context)
    return context
}

@MainActor
@Suite("Respaldo de Cénit")
struct BackupTests {
    @Test("Ida y vuelta: exportar, restaurar en un almacén vacío y volver a exportar da lo mismo, campo por campo")
    func roundTrip() throws {
        let source = try richBackupContext()
        let original = try BackupExport.make(from: source, now: canvasToday)
        #expect(original.omittedPhotos == 1)
        #expect(original.workouts.contains { $0.endedAt == nil && $0.sessionData != nil })
        let decoded = try CenitBackup.read(try original.encoded())
        #expect(decoded == original)

        let target = try emptyBackupContext()
        try BackupRestore.apply(decoded, to: target)
        let restored = try BackupExport.make(from: target, now: canvasToday)

        // La foto grande no viajó: es lo único que cambia.
        var expected = original.contents
        expected.omittedPhotos = 0
        let index = try #require(expected.exercises.firstIndex { $0.key == "propio-foto-grande" })
        expected.exercises[index].photoData = nil
        let got = restored.contents
        #expect(got.exercises == expected.exercises)
        #expect(got.routines == expected.routines)
        #expect(got.workouts == expected.workouts)
        #expect(got.programs == expected.programs)
        #expect(got.gyms == expected.gyms)
        #expect(got.daySwaps == expected.daySwaps)
        #expect(got.agentChanges == expected.agentChanges)
        #expect(got.routineNotes == expected.routineNotes)
        #expect(got.preferences == expected.preferences)
        #expect(got.goals == expected.goals)
        #expect(got.profile == expected.profile)
        #expect(got.settings == expected.settings)
        #expect(got.onboarding == expected.onboarding)
        #expect(got == expected)

        // Y la app lo lee igual: la sesión en curso se retoma, el programa sigue activo, la meta de peso está.
        #expect(ProgramStore.active(in: target)?.trainingMaxes["squat"] == 140)
        #expect(try target.fetch(FetchDescriptor<WeeklyGoals>()).first?.bodyWeightGoal == 78.5)
        let open = try #require(try target.fetch(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })).first)
        #expect(open.session?.logs.count == 1)
        #expect(RoutineNotes.note(for: Seed.pushKey, in: target)?.note == "Llegar con agua")
        let notes = try target.fetch(FetchDescriptor<RoutineNote>())
        #expect(notes.contains { $0.editedExplanation == "Lo mío primero" && $0.explanation?.ideas.isEmpty == false })
        let custom = try #require(try target.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "propio-remo-kroc" })).first)
        #expect(custom.sets?.isEmpty == false || custom.photoData?.count == 4096)
    }

    @Test("Cada atributo de cada modelo está en el respaldo: un campo nuevo sin respaldar truena aquí")
    func everyAttributeIsBackedUp() throws {
        let backup = try BackupExport.make(from: try richBackupContext(), now: canvasToday)
        let routine = try #require(backup.routines.first { !$0.items.isEmpty })
        let item = try #require(routine.items.first { !$0.sets.isEmpty })
        let workout = try #require(backup.workouts.first { !$0.sets.isEmpty })
        let program = try #require(backup.programs.first)
        let samples: [String: Any] = [
            "Exercise": try #require(backup.exercises.first), "Routine": routine, "RoutineExercise": item,
            "RoutineSet": try #require(item.sets.first), "Workout": workout, "WorkoutSet": try #require(workout.sets.first),
            "Preferences": try #require(backup.preferences), "WeeklyGoals": try #require(backup.goals),
            "OnboardingState": try #require(backup.onboarding), "EnrolledProgram": program,
            "EnrolledProgramWeek": try #require(program.weeks.first), "EnrolledProgramDay": try #require(program.days.first),
            "AgentChangeRecord": try #require(backup.agentChanges.first), "Gym": try #require(backup.gyms.first),
            "UserProfile": try #require(backup.profile), "AppSettings": try #require(backup.settings),
            "DaySwap": try #require(backup.daySwaps.first),
            "BodyWeightEntry": try #require(backup.bodyWeights?.first),
            "RoutineNote": try #require(backup.routineNotes?.first),
        ]
        for entity in CenitSchema.current.entities {
            let sample = try #require(samples[entity.name], "El modelo \(entity.name) no tiene registro en el respaldo (Backup.swift)")
            let labels = Set(Mirror(reflecting: sample).children.compactMap(\.label))
            let missing = entity.attributes.map(\.name).filter { !labels.contains($0) }.sorted()
            #expect(missing.isEmpty, "Falta en el respaldo de \(entity.name): \(missing.joined(separator: ", ")). Agrégalo a su registro, a BackupExport y a BackupRestore.")
        }
    }

    @Test("Si el guardado falla a medias, lo de antes queda intacto")
    func restoreIsAllOrNothing() throws {
        let backup = try BackupExport.make(from: try richBackupContext(), now: canvasToday)
        let target = try makeContext()
        let before = try BackupExport.make(from: target, now: canvasToday)
        struct Boom: Error {}
        #expect(throws: Boom.self) { try BackupRestore.apply(backup, to: target, save: { _ in throw Boom() }) }
        let after = try BackupExport.make(from: target, now: canvasToday)
        #expect(after.contents == before.contents)
    }

    @Test("Restaurar con una sesión abierta la suelta sin borrarla si falla, y retoma la del respaldo si sale bien")
    func restoreThroughTheApp() throws { try isolatedGlobals { try restoreThroughTheAppBody() } }

    private func restoreThroughTheAppBody() throws {
        let backup = try BackupExport.make(from: try richBackupContext(), now: canvasToday)
        let context = try makeContext()
        let clock = TestClock(canvasToday.addingTimeInterval(600))
        let app = AppModel(clock: clock)
        app.start(try pushRoutine(context), context: context)
        let mine = try #require(app.session)
        mine.primaryAction()
        app.minimize()
        app.showsTu = true
        let suite = "BackupTests.app"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        struct Boom: Error {}
        #expect(throws: Boom.self) { try app.restoreBackup(backup, context: context, defaults: defaults, save: { _ in throw Boom() }) }
        // Lo de antes sigue y la sesión de antes se retoma.
        #expect(try context.fetchCount(FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil })) == 1)
        #expect(app.session?.session.logs.count == 1)

        try app.restoreBackup(backup, context: context, defaults: defaults)
        #expect(!app.showsTu)
        #expect(app.tab == .entrenar)
        #expect(!app.welcomeRequested)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == backup.workouts.count)
        #expect(try context.fetch(FetchDescriptor<UserProfile>()).first?.name == "Ana López")
        // La sesión en curso del respaldo (una serie) queda abierta.
        #expect(app.session != nil)
        #expect(app.session?.session.logs.count == 1)
        #expect(defaults.bool(forKey: ReminderMigration.doneKey))
    }

    @Test("Los respaldos de antes (formatos 1 y 2) se restauran enteros y sin notas", arguments: [1, 2])
    func olderFormats(version: Int) throws {
        let url = SchemaLockTests.fixtures.appending(path: "almacen-v\(version).json")
        let old = try CenitBackup.read(try Data(contentsOf: url))
        #expect(old.formatVersion == version)
        #expect(old.routineNotes == nil)
        // Aunque aquí hubiera una nota: restaurar reemplaza todo.
        let target = try richBackupContext()
        try BackupRestore.apply(old, to: target)
        #expect(try target.fetchCount(FetchDescriptor<RoutineNote>()) == 0)
        let got = try BackupExport.make(from: target, now: canvasToday)
        #expect(got.routines == old.routines)
        #expect(got.workouts == old.workouts)
        #expect(got.programs == old.programs)
        #expect(got.bodyWeights == old.bodyWeights)
        #expect(got.formatVersion == 3)
    }

    @Test("Un archivo de una versión más nueva, dañado o que no es un respaldo no se usa")
    func unreadableFiles() throws {
        var newer = try BackupExport.make(from: try makeContext(), now: canvasToday)
        newer.formatVersion = CenitBackup.currentFormatVersion + 1
        #expect(throws: BackupReadError.newerFormat(CenitBackup.currentFormatVersion + 1)) { try CenitBackup.read(try newer.encoded()) }

        let good = try BackupExport.make(from: try makeContext(), now: canvasToday).encoded()
        var json = try #require(try JSONSerialization.jsonObject(with: good) as? [String: Any])
        json["workouts"] = [["startedAt": "ayer"]]
        let damaged = try JSONSerialization.data(withJSONObject: json)
        #expect(throws: BackupReadError.damaged) { try CenitBackup.read(damaged) }

        #expect(throws: BackupReadError.notABackup) { try CenitBackup.read(Data(#"{"hola": 1}"#.utf8)) }
        #expect(throws: BackupReadError.notABackup) { try CenitBackup.read(Data(DataExport.header.utf8)) }
        #expect(throws: BackupReadError.notABackup) { try CenitBackup.read(Data()) }
    }

    @Test("Un respaldo cortado a la mitad se dice dañado, no «no es un respaldo»")
    func cutFile() throws {
        let good = try BackupExport.make(from: try makeContext(), now: canvasToday).encoded()
        for size in [good.count / 4, good.count / 2, good.count - 1] {
            #expect(throws: BackupReadError.damaged) { try CenitBackup.read(good.prefix(size)) }
        }
    }

    @Test("Lo que le cambiaste a un ejercicio del catálogo vuelve con el respaldo, y lo del otro iPhone no se queda")
    func editedCatalogComesBack() throws {
        func bench(_ context: ModelContext) throws -> Exercise {
            try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "bench-press" })).first)
        }
        let source = try richBackupContext()
        let mine = try bench(source)
        mine.name = "Banca del rincón"
        mine.equipment = "Banca 7"
        mine.muscleRaw = MuscleGroup.triceps.rawValue
        mine.secondaryMuscles = [.chest]
        mine.isUnilateral = true
        mine.photoData = Data(repeating: 3, count: 2_048)
        try source.save()
        let backup = try BackupExport.make(from: source, now: canvasToday)

        let target = try emptyBackupContext()
        let other = try bench(target)
        other.nameEN = "Other phone"
        other.measure = .time
        try target.save()
        try BackupRestore.apply(try CenitBackup.read(try backup.encoded()), to: target)
        LibraryCatalog.ensure(in: target)
        let got = try BackupExport.make(from: target, now: canvasToday)
        #expect(got.exercises.first { $0.key == "bench-press" } == backup.exercises.first { $0.key == "bench-press" })
        #expect(try bench(target).name == "Banca del rincón")
    }

    @Test("Un respaldo de cuando la ayuda de la máquina se guardaba en positivo no vuelve como lastre")
    func oldAssistedWeights() throws {
        let source = try emptyBackupContext()
        let dips = try #require(try source.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "assisted-dip" })).first)
        let routine = Routine(key: "fondos", name: "Fondos", nameEN: "", type: .empuje, estimatedMinutes: 20)
        source.insert(routine)
        let item = RoutineExercise(order: 0, exercise: dips)
        source.insert(item)
        item.routine = routine
        let planned = RoutineSet(order: 0, spec: .work(-25, reps: 8))
        source.insert(planned)
        planned.item = item
        let workout = Workout(startedAt: canvasToday, routineName: "Fondos", routineKey: "fondos", type: .empuje)
        workout.endedAt = canvasToday.addingTimeInterval(1_200)
        source.insert(workout)
        let set = WorkoutSet()
        set.weight = -25
        set.targetWeight = -25
        set.reps = 8
        source.insert(set)
        set.exercise = dips
        set.workout = workout
        try source.save()
        let today = try BackupExport.make(from: source, now: canvasToday)

        // Como lo escribía una app de antes del ajuste.
        var old = today
        old.formatVersion = 2
        let index = try #require(old.exercises.firstIndex { $0.key == "assisted-dip" })
        old.exercises[index].loadKindRaw = LoadKind.machine.rawValue
        old.exercises[index].isBodyweight = false
        old.workouts[0].sets[0].weight = 25
        old.workouts[0].sets[0].targetWeight = 25
        old.routines[0].items[0].sets[0].weight = 25

        for backup in [old, today] {
            let target = try emptyBackupContext()
            try BackupRestore.apply(try CenitBackup.read(try backup.encoded()), to: target)
            let got = try BackupExport.make(from: target, now: canvasToday)
            #expect(got.workouts == today.workouts)
            #expect(got.routines == today.routines)
            #expect(got.exercises.first { $0.key == "assisted-dip" } == today.exercises.first { $0.key == "assisted-dip" })
        }
    }

    @Test("El archivo no lleva claves ni nada del Llavero")
    func noSecrets() throws {
        let data = try BackupExport.make(from: try richBackupContext(), now: canvasToday).encoded()
        let text = try #require(String(data: data, encoding: .utf8)).lowercased()
        for word in ["apikey", "api_key", "secret", "token", "keychain", "password"] {
            #expect(!text.contains("\"\(word)"), "El respaldo no debe tener \(word)")
        }
    }

    @Test("Lo que dice: el resumen, el último respaldo y los errores")
    func texts() throws {
        let backup = try BackupExport.make(from: try richBackupContext(), now: canvasToday)
        let summary = backup.summary
        // Las 5 de ejemplo y las 2 que agrega «Empezar de cero».
        #expect(summary.routines == 7)
        #expect(summary.customExercises == 2)
        #expect(summary.openSession)
        #expect(BackupText.contents(summary).contains("\(summary.workouts) sesiones, 7 rutinas, 2 ejercicios propios y tu programa"))
        #expect(BackupText.date(backup) == "Del 22 oct 2026")
        #expect(BackupText.lastValue(nil, now: canvasToday) == "Nunca")
        #expect(BackupText.lastValue(canvasToday.addingTimeInterval(-3600), now: canvasToday) == "Hoy")
        #expect(BackupText.lastValue(canvasToday.addingTimeInterval(-86_400), now: canvasToday) == "Ayer")
        #expect(BackupText.lastValue(canvasToday.addingTimeInterval(-86_400 * 12), now: canvasToday) == "Hace 12 días")
        #expect(BackupText.lastLine(canvasToday.addingTimeInterval(-86_400 * 12), now: canvasToday) == "Último respaldo: hace 12 días")
        #expect(BackupText.lastLine(nil, now: canvasToday) == "Todavía no tienes un respaldo")
        #expect(BackupText.error(.newerFormat(2)).contains("versión más nueva"))
        #expect(CenitBackup.fileName(canvasToday) == "curlift-respaldo-2026-10-22.json")
    }

    @Test("Borrar todo también quita la sesión abierta y su Live Activity")
    func eraseEndsTheLiveActivity() throws { try isolatedGlobals { try eraseEndsTheLiveActivityBody() } }

    private func eraseEndsTheLiveActivityBody() throws {
        let context = try makeContext()
        let app = AppModel(clock: TestClock(canvasToday))
        app.start(try pushRoutine(context), context: context)
        let model = try #require(app.session)
        let sink = RecordingSink()
        model.activity = sink
        model.primaryAction()
        let suite = "BackupTests.erase"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try app.eraseAllData(context: context, defaults: defaults, recordings: emptyTestRecordings())
        #expect(sink.ended >= 1)
        #expect(app.session == nil)
    }
}

/// Restaurar y borrar todo publican la unidad y el gimnasio de la app (`WeightDisplay`, `ActiveGym`): en las pruebas,
/// dentro de su propio alcance para no cambiarle las libras a las suites que corren al mismo tiempo.
func isolatedGlobals(_ body: () throws -> Void) throws {
    try WeightDisplay.$scope.withValue(WeightDisplay.Box(.kilograms)) {
        try ActiveGym.$scope.withValue(ActiveGym.Box()) { try body() }
    }
}

@MainActor
@Suite("Plantillas de rutinas separadas de los datos personales")
struct PlanArchiveTests {
    private func sample() throws -> (ModelContext, Exercise, Routine) {
        let context = ModelContext(try CenitSchema.makeContainer(inMemory: true))
        let exercise = Exercise(key: "propio-carga", name: "Paseo", nameEN: "Carry", muscle: .back, load: .dumbbells)
        exercise.isCustom = true
        exercise.measure = .weightAndTime
        exercise.note = "NOTA PRIVADA"
        exercise.photoData = Data("FOTO PRIVADA".utf8)
        exercise.progression = .linear(increment: 2)
        context.insert(exercise)
        context.insert(Exercise(key: "sin-uso", name: "Otro", nameEN: "", muscle: .chest, load: .barbell))
        let routine = Routine(key: "fuerza", name: "Fuerza", nameEN: "Strength", type: .empuje, estimatedMinutes: 30)
        routine.weekdays = [1, 4]
        context.insert(routine)
        let item = RoutineExercise(order: 0, exercise: exercise, note: "SECRETO", noteEN: "SECRET", progression: .linear(increment: 3))
        item.trainingMax = 135
        context.insert(item)
        item.routine = routine
        let set = RoutineSet(order: 0, spec: .timed(seconds: 35, weight: 24))
        context.insert(set)
        set.item = item
        let session = Workout(startedAt: canvasToday, routineName: "EN CURSO", routineKey: routine.key, type: .empuje)
        session.notes = "PRIVADO"
        session.healthWorkoutID = UUID().uuidString
        context.insert(session)
        try context.save()
        return (context, exercise, routine)
    }

    @Test func completeLibraryRestoresOnlyPlans() throws {
        let source = try richBackupContext()
        let archive = try PlanArchive.make(from: source, now: canvasToday)
        let destination = try emptyBackupContext()
        try destination.save()
        let decoded = try PlanArchive.read(archive.encoded())
        #expect(try decoded.restore(into: destination) == archive.routines.count)
        let restored = try PlanArchive.make(from: destination, now: canvasToday)
        #expect(restored == archive)
        #expect(try destination.fetchCount(FetchDescriptor<Workout>()) == 0)
        #expect(try destination.fetchCount(FetchDescriptor<WorkoutSet>()) == 0)
        #expect(try destination.fetchCount(FetchDescriptor<UserProfile>()) == 0)
        #expect(try decoded.restore(into: destination) == 0)
    }

    @Test func onlyUsedTemplates() throws {
        let (source, _, _) = try sample()
        let archive = try PlanArchive.make(from: source, now: canvasToday)
        let data = try archive.encoded()
        #expect(try PlanArchive.read(data) == archive)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try data.write(to: file)
        #expect(try PlanArchive.readFile(file) == archive)
        try Data(repeating: 0, count: 16 * 1024 * 1024 + 1).write(to: file)
        #expect(throws: PlanArchive.Failure.invalid) { try PlanArchive.readFile(file) }
        #expect(archive.exercises.map(\.key) == ["propio-carga"])
        let text = String(decoding: data, as: UTF8.self)
        for privateField in ["photoData", "note", "pinnedNote", "trainingMax", "progressionData", "workouts", "profile",
                             "healthWorkoutID", "SECRETO", "EN CURSO", "PRIVADO", "SECRET", "NOTA PRIVADA"] {
            #expect(!text.contains(privateField))
        }
        let full = try BackupExport.make(from: source, now: canvasToday)
        #expect(throws: (any Error).self) { try PlanArchive.read(full.encoded()) }
        #expect(throws: (any Error).self) { try CenitBackup.read(data) }
        let destination = ModelContext(try CenitSchema.makeContainer(inMemory: true))
        #expect(try archive.restore(into: destination) == 1)
        #expect(try archive.restore(into: destination) == 0)
        let restored = try #require(try destination.fetch(FetchDescriptor<Routine>()).first)
        let row = try #require(restored.sortedItems.first)
        #expect(restored.weekdays.isEmpty && row.trainingMax == nil && row.pinnedNote == nil)
        #expect(row.exercise?.isCustom == true && row.exercise?.measure == .weightAndTime)
        #expect(row.specs == [.timed(seconds: 35, weight: 24)])
        #expect(try destination.fetchCount(FetchDescriptor<Workout>()) == 0)
    }

    @Test func conflictingTemplatesStaySeparate() throws {
        let (context, exercise, routine) = try sample()
        let archive = try PlanArchive.make(from: context, now: canvasToday)
        #expect(try archive.restore(into: context) == 0)
        exercise.name = "Paseo local"
        routine.name = "Fuerza local"
        try context.save()
        let previous = try BackupExport.make(from: context, now: canvasToday)
        #expect(try archive.restore(into: context) == 1)
        #expect(try archive.restore(into: context) == 0)
        let after = try BackupExport.make(from: context, now: canvasToday)
        #expect(after.workouts == previous.workouts)
        #expect(after.routines.count == 2 && after.exercises.count == 3)
        #expect(after.routines.contains(previous.routines[0]))
        #expect(previous.exercises.allSatisfy { after.exercises.contains($0) })
        let copy = try #require(after.routines.first { $0.key != routine.key })
        #expect(copy.items.first?.exerciseKey != exercise.key)
        #expect(copy.weekdaysRaw.isEmpty)
    }

    @Test("Una serie con segundos que no le tocan (la dejó un asistente) no detiene la copia de todas las rutinas")
    func straySecondsDoNotStopTheCopy() throws {
        let (context, exercise, _) = try sample()
        let routine = Routine(key: "asistente", name: "Del asistente", nameEN: "", type: .empuje, estimatedMinutes: 30)
        context.insert(routine)
        let item = RoutineExercise(order: 0, exercise: exercise)
        context.insert(item)
        item.routine = routine
        let set = RoutineSet(order: 0, spec: .work(20, reps: 8))
        set.seconds = 30
        context.insert(set)
        set.item = item
        try context.save()
        let archive = try PlanArchive.make(from: context, now: canvasToday)
        #expect(archive.routines.count == 2)
        let destination = ModelContext(try CenitSchema.makeContainer(inMemory: true))
        #expect(try archive.restore(into: destination) == 2)
        #expect(try archive.restore(into: context) == 0, "La que ya está se reconoce")
    }

    @Test func invalidArchiveLeavesStoreUntouched() throws {
        let (context, _, routine) = try sample()
        let archive = try PlanArchive.make(from: context, now: canvasToday)
        let previous = try BackupExport.make(from: context, now: canvasToday)
        var invalid = archive
        invalid.routines[0].items[0].exerciseKey = "desconocido"
        #expect(throws: PlanArchive.Failure.invalid) { try invalid.restore(into: context) }
        invalid = archive
        invalid.exercises[0].photoData = Data([1])
        #expect(throws: PlanArchive.Failure.invalid) { try invalid.encoded() }
        invalid = archive
        invalid.routines[0].items[0].sets[0].seconds = -1
        #expect(throws: PlanArchive.Failure.invalid) { try invalid.restore(into: context) }
        invalid = archive
        invalid.routines.append(archive.routines[0])
        #expect(throws: PlanArchive.Failure.invalid) { try invalid.restore(into: context) }
        #expect(try BackupExport.make(from: context, now: canvasToday) == previous)
        routine.name = "Cambio en curso"
        #expect(throws: PlanArchive.Failure.unsavedChanges) { try archive.restore(into: context) }
        #expect(context.hasChanges && routine.name == "Cambio en curso")
    }
}
