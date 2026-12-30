import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitImport
@testable import Cenit

/// Corre `body` con un gimnasio activo propio (las otras pruebas corren en paralelo con el estándar).
@MainActor
private func withOwnGym<T>(_ body: () throws -> T) rethrows -> T {
    try ActiveGym.$scope.withValue(ActiveGym.Box()) { try body() }
}

@MainActor
private func workingWeights(_ plan: Planner.Plan, _ key: String) -> [Double] {
    plan.exercises.first { $0.exerciseID == key }?.sets.filter { $0.kind.isWorking }.map(\.weight) ?? []
}

@MainActor
@Suite("Metas de la semana")
struct GoalsTests {
    @Test("Las metas que se editan cambian Tu semana en Entrenar")
    func goalsChangeEntrenar() throws {
        let context = try makeContext()
        let goals = WeeklyGoals.current(in: context)
        goals.minutes = 300
        goals.workouts = 4
        goals.kilocalories = 2500
        goals.metric = .workouts
        try context.save()
        let stored = try #require(try context.fetch(FetchDescriptor<WeeklyGoals>()).first)
        let data = TrainingWeekData(now: canvasToday, routines: try context.fetch(FetchDescriptor<Routine>()),
                                workouts: try context.fetch(FetchDescriptor<Workout>()), goals: .init(stored))
        #expect(data.progress(.minutes).goal == 300)
        #expect(data.progress(.workouts).goal == 4)
        #expect(data.progress(.calories).goal == 2500)
        #expect(stored.metric == .workouts)
        #expect(TuData.goalsValue(stored) == "4 entrenamientos")
    }

    @Test("El promedio de 8 semanas sale de lo guardado")
    func averages() throws {
        let context = try makeContext()
        let data = TuData(now: canvasToday, workouts: try context.fetch(FetchDescriptor<Workout>()))
        let finished = try context.fetch(FetchDescriptor<Workout>()).filter { $0.endedAt != nil && $0.startedAt <= canvasToday }
        let thisWeek = try #require(WeekPlan.week(containing: canvasToday).first)
        let start = try #require(WeekPlan.calendar.date(byAdding: .weekOfYear, value: -8, to: thisWeek))
        let count = finished.filter { $0.startedAt >= start && $0.startedAt < thisWeek }.count
        #expect(abs((data.averages[.workouts] ?? -1) - Double(count) / 8) < 0.001)
        #expect(data.sessionCount == finished.count)
        #expect(data.bestStreak >= 1)
    }

    @Test("La escala crece con la meta y el texto del promedio")
    func scaleAndText() throws {
        #expect(TuData.scale(.workouts, goal: 5, average: 4.2) == 7)
        #expect(TuData.scale(.minutes, goal: 600, average: 210) == 600)
        let empty = TuData(now: canvasToday, workouts: [])
        #expect(empty.averageLine(.minutes) == String(localized: "Sin promedio todavía"))
        #expect(TuData.goalNumber(2000) == 2000.formatted(.number.grouping(.automatic)))
    }
}

@MainActor
@Suite("Gimnasios y discos")
struct GymTests {
    @Test("Solo se avisa por el material que se perderá", arguments: MassUnit.allCases)
    func equipmentAtRisk(_ unit: MassUnit) {
        let gym = Gym(name: "Casa", setup: .standard(for: unit))
        gym.hasWeightBelt = false
        gym.bars = GymBar.defaults(unit)
        #expect(GymDetailSheet.customEquipment(in: gym).isEmpty)
        gym.bars.append(GymBar(kind: .ez, weight: 10))
        #expect(GymDetailSheet.customEquipment(in: gym) == [String(localized: "Barras")])
        gym.plates[0].pairs = 1
        gym.dumbbellMaximum -= 1
        gym.machineStep += 1
        #expect(GymDetailSheet.customEquipment(in: gym) == [
            String(localized: "Barras"), String(localized: "Discos"),
            String(localized: "Mancuernas"), String(localized: "Incrementos de máquina")
        ])
        gym.apply(.standard(for: unit))
        gym.plates[0].isAvailable = false
        #expect(GymDetailSheet.customEquipment(in: gym) == [String(localized: "Discos")])
        gym.apply(.standard(for: unit))
        gym.dumbbellStep += 1
        #expect(GymDetailSheet.customEquipment(in: gym) == [String(localized: "Mancuernas")])
    }

    @Test("El menú de pares muestra el peso y la cantidad actual")
    func plateMenuCounts() {
        var plate = GymPlate(weight: 25)
        #expect(GymText.pairOption(plate, unit: .kilograms).hasSuffix(String(localized: "Alcanzan")))
        plate.pairs = 1
        #expect(GymText.pairOption(plate, unit: .pounds) == "\(MassText.native(25, unit: .pounds)) · \(GymText.pairs(1))")
    }

    @Test("Cambiar la unidad de los discos conserva la elección de lastre", arguments: [true, false])
    func weightBeltSurvivesUnitChange(_ enabled: Bool) {
        let gym = Gym(name: "Casa")
        gym.hasWeightBelt = enabled
        gym.machineStep = 10
        GymDetailSheet.changeUnit(of: gym, to: .kilograms)
        #expect(gym.machineStep == 10)
        for unit in [MassUnit.pounds, .kilograms] {
            GymDetailSheet.changeUnit(of: gym, to: unit)
            #expect(gym.hasWeightBelt == enabled)
            #expect(gym.unit == unit)
            #expect(gym.machineStep == GymSetup.standard(for: unit).machineStep)
        }
    }

    @Test("Una barra restaurada sin datos se puede ajustar y una eliminada no altera la siguiente")
    func restoredBar() {
        let gym = Gym(name: "Casa")
        gym.barsData = nil
        let first = gym.bars[0]
        GymDetailSheet.setWeight(15, for: first, in: gym)
        #expect(gym.bars[0].weight == 15)
        gym.bars = [GymBar(kind: .ez, weight: 10)]
        GymDetailSheet.setWeight(20, for: first, in: gym)
        #expect(gym.bars[0].weight == 10)
    }

    @Test("Sin gimnasios manda lo estándar, que es el redondeo de siempre")
    func standardMatchesOld() {
        withOwnGym {
            #expect(LoadKind.barbell.equipment == .standardBarbell)
            #expect(LoadKind.dumbbells.equipment == .standardDumbbells)
            #expect(LoadKind.machine.equipment == .stack(step: 2.5, minimum: 0, maximum: nil))
            #expect(LoadKind.barbell.step == 2.5 && LoadKind.dumbbells.step == 2)
        }
    }

    @Test("El gimnasio activo cambia el redondeo de la sesión")
    func activeGymChangesSession() throws {
        try withOwnGym {
            let context = try makeContext()
            let routine = try pushRoutine(context)
            let history = TrainingHistory(context: context, before: canvasToday)
            let standard = workingWeights(Planner.plan(for: routine, history: history, now: canvasToday), "incline-db-press")
            let gyms = GymStore.seedCanvas(in: context, now: canvasToday)
            // "Del centro": barra olímpica sin discos de 1.25, mancuernas hasta 40.
            #expect(LoadKind.barbell.equipment.rounded(97.5) != 97.5)
            #expect(LoadKind.barbell.step == 5)
            GymStore.activate(gyms.home, context: context)
            // "Casa": mancuernas de 2.5 a 25.
            let home = workingWeights(Planner.plan(for: routine, history: history, now: canvasToday), "incline-db-press")
            #expect(standard.allSatisfy { $0 > 25 })
            #expect(!home.isEmpty && home.allSatisfy { $0 <= 25 && gyms.home.dumbbells.contains($0) })
            #expect(LoadKind.dumbbells.step == 2.5)
            #expect(LoadKind.machine.step == 5)
            // Sin lastre, dominadas y fondos no suben peso.
            #expect(LoadKind.bodyweight.equipment.rounded(10) == 0)
            GymStore.activate(gyms.center, context: context)
            #expect(LoadKind.dumbbells.equipment.rounded(34) == 34)
        }
    }

    @Test("El gimnasio activo cambia el redondeo del programa")
    func activeGymChangesProgram() throws {
        try withOwnGym {
            let context = try makeContext()
            ProgramDemo.prepare(context: context, today: canvasToday)
            let gyms = GymStore.seedCanvas(in: context, now: canvasToday)
            GymStore.activate(gyms.home, context: context)
            let history = TrainingHistory(context: context, before: canvasToday)
            let achievable = Set(GymStore.setup(in: context).equipment(for: .barbell).achievableWeights ?? [])
            let dumbbells = Set(gyms.home.dumbbells)
            var checked = 0
            for routine in try context.fetch(FetchDescriptor<Routine>()) {
                let plan = Planner.plan(for: routine, history: history, now: canvasToday)
                for item in routine.sortedItems {
                    guard let exercise = item.exercise else { continue }
                    let weights = workingWeights(plan, exercise.key).filter { $0 > 0 }
                    switch exercise.loadKind {
                    case .barbell:
                        #expect(weights.allSatisfy(achievable.contains), "\(exercise.key): \(weights)")
                        checked += weights.count
                    case .dumbbells:
                        #expect(weights.allSatisfy(dumbbells.contains), "\(exercise.key): \(weights)")
                        checked += weights.count
                    default: break
                    }
                }
            }
            #expect(checked > 0)
            // El peso son los discos, sin la barra (93faf300): 0 es la barra sola y nada baja de ahí.
            #expect(LoadKind.barbell.equipment.rounded(0) == 0)
            #expect(LoadKind.barbell.equipment.rounded(-5) == 0)
        }
    }

    @Test("Discos por lado con lo del gimnasio activo")
    func platesPerSide() throws {
        try withOwnGym {
            let context = try makeContext()
            let gyms = GymStore.seedCanvas(in: context, now: canvasToday)
            let center = gyms.center.setup
            #expect(PlateMath.perSide(total: 100, bar: center.bar, plates: center.plates) == [25, 15])
            #expect(PlateMath.perSide(total: 97.5, bar: center.bar, plates: center.plates) == nil)
            let home = gyms.home.setup
            #expect(PlateMath.perSide(total: 75, bar: home.bar, plates: home.plates) == [20, 10])
        }
    }

    @Test("Crear, quitar discos y borrar un gimnasio")
    func editing() throws {
        try withOwnGym {
            let context = try makeContext()
            let first = GymStore.create(name: "  Oficina ", context: context, now: canvasToday)
            #expect(first.name == "Oficina" && first.isActive)
            var plates = first.plates
            plates[plates.firstIndex { $0.weight == 1.25 }!].isAvailable = false
            first.plates = plates
            GymStore.publish(context: context)
            #expect(LoadKind.barbell.step == 5)
            let second = GymStore.create(name: "Casa", context: context, now: canvasToday.addingTimeInterval(60))
            #expect(second.isActive && !first.isActive)
            #expect(LoadKind.barbell.step == 2.5)
            GymStore.delete(second, context: context)
            #expect(first.isActive)
            #expect(LoadKind.barbell.step == 5)
            #expect(TuData.gymsValue(GymStore.gyms(in: context)) == "Oficina")
        }
    }

    @Test("El texto de lo demás")
    func text() throws {
        try withOwnGym {
            let context = try makeContext()
            let gyms = GymStore.seedCanvas(in: context, now: canvasToday)
            let es = Locale(identifier: "es_MX")
            #expect(MassText.string(20, unit: .kilograms, locale: es) == "20 kg")
            #expect(GymText.bars(gyms.center).contains("Z"))
            #expect(GymText.bars(gyms.center).contains("20 kg"))
            #expect(GymText.bodyweight(gyms.home) == String(localized: "Sin lastre"))
        }
    }
}

@MainActor
@Suite("Ajustes")
struct SettingsTests {
    @Test("Kilos y libras con Measurement")
    func units() throws {
        let us = Locale(identifier: "en_US")
        // Lo guardado (kilos) en libras, con hasta un decimal; los discos de un gimnasio en libras se muestran tal cual.
        #expect(MassText.string(20, unit: .pounds, locale: us) == "44.1 lb")
        #expect(MassText.native(45, unit: .pounds, locale: us) == "45 lb")
        #expect(MassText.string(20, unit: .kilograms, locale: us) == "20 kg")
        #expect(MassText.number(2.5, unit: .pounds, locale: us) == "5.5")
        #expect(MassUnit.regional(us) == .pounds)
        #expect(MassUnit.regional(Locale(identifier: "es_MX")) == .kilograms)
        let context = try makeContext()
        let settings = AppSettings.current(in: context)
        settings.massUnit = .pounds
        try context.save()
        #expect(try context.fetch(FetchDescriptor<AppSettings>()).first?.massUnit == .pounds)
    }

    @Test("Mostrar un ejercicio oculto lo devuelve a la Biblioteca")
    func showHidden() throws {
        let context = try makeContext()
        LibraryActions.setHidden(true, key: "face-pull", context: context)
        let hidden = try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.isHidden }))
        #expect(hidden.map(\.key) == ["face-pull"])
        #expect(SettingsText.hiddenCount(hidden.count) == 1.formatted())
        LibraryActions.setHidden(false, key: "face-pull", context: context)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>(predicate: #Predicate { $0.isHidden })) == 0)
        #expect(SettingsText.hiddenCount(0) == String(localized: "Ninguno", comment: "Ejercicios ocultos"))
    }

    @Test("T06 · Una serie no cambia el ejercicio y «Todos» quita la de todos los ejercicios")
    func restScopeSurvivesReopening() throws {
        let context = try makeContext()
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        let bench = try #require(exercises.first { $0.key == "bench-press" })
        let incline = try #require(exercises.first { $0.key == "incline-db-press" })
        Preferences.current(in: context).restSetting = .fixed(seconds: 120)
        bench.restSetting = .fixed(seconds: 90)
        incline.restSetting = .fixed(seconds: 75)
        try context.save()
        let model = SessionModel(routine: try pushRoutine(context), context: context, clock: TestClock(canvasToday), livePulse: true)
        let ref = try #require(model.current)
        #expect(model.currentRestSetting == .fixed(seconds: 90))
        model.applyRest(.manual, scope: .thisSet, for: ref)
        #expect(model.currentRestSetting == .manual)
        #expect(bench.restSetting == .fixed(seconds: 90))
        #expect(Preferences.current(in: context).restSetting == .fixed(seconds: 120))
        model.applyRest(.fixed(seconds: 150), scope: .always, for: ref)
        #expect(model.currentRestSetting == .fixed(seconds: 150))
        let reopened = ModelContext(context.container)
        let saved = try reopened.fetch(FetchDescriptor<Exercise>())
        let savedBench = try #require(saved.first { $0.key == "bench-press" })
        #expect(savedBench.restSetting == nil)
        #expect(saved.first { $0.key == "incline-db-press" }?.restSetting == nil)
        #expect(Preferences.current(in: reopened).restSetting == .fixed(seconds: 150))
    }

    @Test("El descanso por omisión es por pulso con mínimo 2:00")
    func restText() {
        #expect(SettingsText.rest(nil).replacingOccurrences(of: "\u{00A0}", with: " ") == String(localized: "Por pulso · mín. \(SettingsText.clock(120))").replacingOccurrences(of: "\u{00A0}", with: " "))
        #expect(SettingsText.clock(150) == "2:30")
        #expect(SettingsText.rest(.automatic) == String(localized: "Automático", comment: "Descanso por tipo de serie"))
    }

    @Test("El Apple Watch dice su estado real, ya no \"Pronto\"")
    func watchStatus() {
        #expect(WatchStatus(paired: false, appInstalled: false) == .none)
        #expect(WatchStatus(paired: true, appInstalled: false) == .appMissing)
        #expect(WatchStatus(paired: true, appInstalled: true) == .paired)
        #expect(WatchStatus.current == .paired)
        #expect(WatchStatus.paired.value == String(localized: "Emparejado", comment: "Apple Watch"))
    }

    @Test("Exportar escribe un CSV de Strong que Importar plan vuelve a leer")
    func exportRoundTrip() throws {
        let context = try makeContext()
        let workouts = try context.fetch(FetchDescriptor<Workout>()).filter { $0.endedAt != nil }
        let csv = DataExport.csv(workouts)
        #expect(csv.hasPrefix(DataExport.header))
        #expect(CSVImport.detect(csv) == .strong)
        let plan = try CSVImport.read(csv)
        #expect(plan.history.count == workouts.count)
        let sets = workouts.reduce(0) { $0 + ($1.sets?.count ?? 0) }
        #expect(plan.history.reduce(0) { $0 + $1.exercises.reduce(0) { $0 + $1.sets.count } } == sets)
        #expect(DataExport.escape("a, b") == "\"a, b\"")
        #expect(DataExport.escape("a\r\nb") == "\"a\r\nb\"", "Una nota pegada de Windows partía la fila")
    }

    @Test("Borrar todos mis datos deja la biblioteca de fábrica y no vuelve a sembrar")
    func eraseAll() throws {
        let context = try makeContext()
        let defaults = try #require(UserDefaults(suiteName: "cenit.pruebas.borrar"))
        defaults.removeObject(forKey: "cenitDatosBorrados")
        let health = [HealthProfileSync.massKey, HealthProfileSync.heightKey, HealthProfileSync.birthKey]
        for key in health { defaults.set(80.0, forKey: key) }
        try withOwnGym {
            GymStore.seedCanvas(in: context, now: canvasToday)
            _ = ExerciseDraft.canvasExample.create(in: context, now: canvasToday)
            LibraryActions.setHidden(true, key: "face-pull", context: context)
            #expect(try context.fetch(FetchDescriptor<Exercise>()).contains { $0.isCustom })
            try DataReset.eraseAll(in: context, defaults: defaults, recordings: emptyTestRecordings())
            // La barra de fábrica de la región: 45 lb en Estados Unidos, 20 kg en lo demás.
            #expect(LoadKind.barbell.equipment == (MassUnit.regional() == .pounds ? .standardPoundBarbell : .standardBarbell))
        }
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Gym>()) == 0)
        let reopened = ModelContext(context.container)
        let catalog = try reopened.fetch(FetchDescriptor<Exercise>())
        #expect(!catalog.contains { $0.isCustom || $0.isHidden })
        #expect(catalog.contains { $0.key == "face-pull" })
        #expect(catalog.count == 33 + LibraryCatalog.extras.count)
        #expect(try reopened.fetchCount(FetchDescriptor<WorkoutSet>()) == 0)
        #expect(try reopened.fetchCount(FetchDescriptor<RoutineExercise>()) == 0)
        #expect(health.allSatisfy { defaults.object(forKey: $0) == nil }, "Tu peso, estatura y nacimiento también se van")
        #expect(defaults.bool(forKey: "cenitDatosBorrados"))
        defaults.removeObject(forKey: "cenitDatosBorrados")
    }
}

@MainActor
@Suite("Tú")
struct TuScreenTests {
    @Test("La demo del canvas: 214 sesiones desde marzo de 2024, dos gimnasios y el programa")
    func demo() throws {
        try withOwnGym {
            let context = try makeContext()
            let app = AppModel(clock: FixedClock(now: canvasToday))
            TuDemo.prepare(app: app, context: context, today: canvasToday)
            #expect(app.showsTu)
            let data = TuData(now: app.now, workouts: try context.fetch(FetchDescriptor<Workout>()))
            #expect(data.sessionCount == ProgresoDemo.totalSessions)
            let since = Date.FormatStyle.dateTime.month(.wide).year()
            #expect(data.sinceLine == String(localized: "Desde \(try #require(data.firstDate).formatted(since))"))
            let gyms = GymStore.gyms(in: context)
            #expect(gyms.count == 2 && GymStore.active(in: context)?.name == String(localized: "Del centro", comment: "Nombre del gimnasio de ejemplo"))
            let program = try context.fetch(FetchDescriptor<EnrolledProgram>()).first { $0.endedAt == nil }
            let days = OnboardingState.current(in: context)
            let workouts = try context.fetch(FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt)]))
            let week = TuProgramWeek.plan(try #require(program), workouts: workouts.filter { $0.endedAt != nil },
                                          swaps: try context.fetch(FetchDescriptor<DaySwap>()), now: app.now)
            #expect(!week.isEmpty)
            #expect(Set(week.keys) == days.plannedWeekdays)
            #expect(days.daysPerWeek == WeeklyGoals.current(in: context).workouts)
            #expect(days.daysPerWeek == week.count)
            #expect(TuData.programValue(program) != String(localized: "Ninguno", comment: "Sin programa"))
            #expect(UserProfile.current(in: context).focus == .strength)
        }
    }

    @Test("Las iniciales y la etiqueta de sesiones en plural")
    func labels() {
        let es = Locale(identifier: "es_MX")
        #expect(String(localized: "\(1) sesiones (etiqueta)", locale: es) == "sesión")
        #expect(String(localized: "\(214) sesiones (etiqueta)", locale: es) == "sesiones")
        #expect(String(localized: "\(2) pares", locale: es) == "2 pares")
        #expect(String(localized: "\(1) pares", locale: es) == "1 par")
    }
}

/// Hoy v11: Tú sale del dock y se abre en una hoja desde el avatar de cada encabezado.
@MainActor
@Suite("Tú como hoja y el dock de dos")
struct TuSheetTests {
    @Test("Los días solo permiten cambios que se pueden guardar")
    func weekdayLimits() {
        #expect(TuWeekControls.canToggle(1, selected: []))
        #expect(!TuWeekControls.canToggle(1, selected: [1, 3]))
        #expect(TuWeekControls.canToggle(2, selected: [1, 3]))
        #expect(!TuWeekControls.canToggle(7, selected: Set(1...6)))
        #expect(TuWeekControls.canToggle(1, selected: Set(1...6)))
        #expect(TuWeekControls.canToggle(7, selected: Set(1...7)))
    }

    @Test("El dock tiene dos pestañas: Entrenar y Biblioteca (Progreso vive en Entrenar; Tú es hoja)")
    func dockHasTwoTabs() {
        #expect(AppTab.allCases == [.entrenar, .biblioteca])
        #expect(AppTab.allCases.map(\.systemImage) == ["dumbbell.fill", "books.vertical"])
        #expect(AppModel(clock: FixedClock(now: canvasToday)).tab == .entrenar, "Abre en Entrenar")
        #expect(!AppTab.allCases.map(\.rawValue).contains("tu"))
    }

    @Test("El avatar abre Tú en una hoja sin cambiar de pestaña")
    func avatarOpensTu() {
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.tab = .biblioteca
        #expect(!app.showsTu)
        app.openTu()
        #expect(app.showsTu)
        #expect(app.tab == .biblioteca)
    }

    @Test("Empezar una sesión desde Tú cierra la hoja y la cubierta sale al cerrarse")
    func sessionFromTu() throws {
        let context = try makeContext()
        let app = AppModel(clock: FixedClock(now: canvasToday))
        app.openTu()
        app.start(try pushRoutine(context), context: context)
        #expect(!app.showsTu)
        #expect(!app.isSessionPresented)
        app.tuDismissed()
        #expect(app.isSessionPresented)
        app.close()
    }

    @Test("Las demos de Tú abren la hoja sobre Entrenar")
    func tuDemoOpensSheet() throws {
        try withOwnGym {
            let context = try makeContext()
            let app = AppModel(clock: FixedClock(now: canvasToday))
            TuDemo.prepare(app: app, context: context, today: canvasToday)
            #expect(app.showsTu)
            #expect(app.tab == .entrenar)
        }
    }
}

// MARK: - Pasada completa (área resto)

@MainActor
@Suite("Avisos, Tú y Apple Salud (pasada)")
struct PasadaRestoTests {
    private func defaults() -> UserDefaults {
        let name = "cenit.pruebas.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func remindersUseTheLocalDayAsIdentifier() throws {
        let day = Calendar.current.startOfDay(for: canvasToday)
        let next = try #require(Calendar.current.date(byAdding: .day, value: 1, to: day))
        #expect(Reminder.identifier(for: day) == Reminder.identifier(for: next.addingTimeInterval(-1)))
        #expect(Reminder.identifier(for: day) != Reminder.identifier(for: next))
    }

    @Test("Los avisos solo caen en días con rutina, con su nombre, y no hoy si ya entrenaste")
    func remindersFollowThePlan() throws {
        let context = try makeContext()
        let routines = try context.fetch(FetchDescriptor<Routine>())
        let minutes = 18 * 60
        let entries = try Reminder.plannedEntries(in: context, minutes: minutes, now: canvasToday)
        #expect(!entries.isEmpty)
        let calendar = WeekPlan.calendar
        let limit = try #require(calendar.date(byAdding: .day, value: Reminder.horizon + 1, to: canvasToday))
        for entry in entries {
            #expect(entry.date > canvasToday && entry.date < limit)
            #expect(calendar.component(.hour, from: entry.date) == 18)
            let planned = WeekPlan.routines(on: entry.date, from: routines)
            #expect(!planned.isEmpty, "Aviso en un día sin rutina: \(entry.date)")
            #expect(planned.map(\.localizedName).contains(entry.routineName))
        }
        // Un día de descanso en los próximos 14 no tiene aviso.
        let days = (1...Reminder.horizon).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: canvasToday)) }
        let rest = try #require(days.first { WeekPlan.routines(on: $0, from: routines).isEmpty })
        #expect(!entries.contains { calendar.isDate($0.date, inSameDayAs: rest) })
        // Hoy toca algo: hay aviso; después de entrenar hoy, ya no.
        if entries.contains(where: { calendar.isDate($0.date, inSameDayAs: canvasToday) }) {
            let done = Workout(startedAt: canvasToday.addingTimeInterval(-3600), routineName: "Hoy", routineKey: "x", type: .empuje)
            done.endedAt = canvasToday.addingTimeInterval(-600)
            context.insert(done)
            try context.save()
            let after = try Reminder.plannedEntries(in: context, minutes: minutes, now: canvasToday)
            #expect(!after.contains { calendar.isDate($0.date, inSameDayAs: canvasToday) })
        }
    }

    private struct DeniesNotifications: NotificationAuthorizing {
        func requestAuthorization() async -> Bool { false }
    }

    @Test("El aviso del descanso no prende ni apaga el recordatorio para entrenar", arguments: [true, false], [true, false])
    func restAlertLeavesTheReminderAlone(reminder: Bool, allows: Bool) async throws {
        let context = try makeFreshContext()
        AppSettings.current(in: context).reminderEnabled = reminder
        try context.save()
        let permissions = FirstSessionPermissions(context: context, now: { firstDayToday })
        let authorizer: any NotificationAuthorizing = allows ? PreviewNotificationAuthorizer() : DeniesNotifications()
        #expect(await permissions.allowRestAlerts(notifications: authorizer) == allows)
        #expect(AppSettings.current(in: context).reminderEnabled == reminder)
    }

    @Test("Una instalación nueva no enciende el recordatorio para entrenar: nadie lo pidió")
    func freshInstallHasNoReminder() throws {
        let context = try makeFreshContext()
        OnboardingModel(context: context, now: { ReminderMigration.stoppedAsking.addingTimeInterval(86_400) }).complete()
        ReminderMigration.run(in: context, defaults: defaults())
        #expect(!AppSettings.current(in: context).reminderEnabled)
    }

    @Test("Los avisos de la bienvenida de antes se copian a Ajustes una sola vez")
    func remindersHaveOneSource() async throws {
        // Quien pasó la bienvenida antes del arreglo: Avisos encendido allá, apagado en Ajustes.
        let old = try makeFreshContext()
        let state = OnboardingState.current(in: old)
        state.remindersEnabled = true
        state.completedAt = ReminderMigration.stoppedAsking.addingTimeInterval(-86_400)
        AppSettings.current(in: old).reminderEnabled = false
        try old.save()
        let store = defaults()
        ReminderMigration.run(in: old, defaults: store)
        #expect(AppSettings.current(in: old).reminderEnabled)
        // Una sola vez: si después los apaga, se respeta.
        AppSettings.current(in: old).reminderEnabled = false
        ReminderMigration.run(in: old, defaults: store)
        #expect(!AppSettings.current(in: old).reminderEnabled)
    }

    @Test("Pedir Apple Salud en un equipo sin Salud lo dice y no avanza en silencio")
    func healthFailureIsVisible() async throws {
        let context = try makeFreshContext()
        // «Guardar en Apple Salud» en el Fin de la primera sesión.
        let permissions = FirstSessionPermissions(context: context, now: { firstDayToday })
        #expect(!permissions.healthAsked)
        #expect(await !permissions.connectHealth(PreviewHealthAuthorizer(isAvailable: false)))
        #expect(permissions.healthProblem == .unavailable)
        #expect(permissions.healthAsked)
        let health = PreviewHealthAuthorizer()
        #expect(await permissions.connectHealth(health))
        #expect(permissions.healthProblem == nil)
        #expect(health.requests == 1)
    }

    @Test("Negado en Salud: el estado lo dice y el perfil no promete que no está conectada")
    func deniedHealthState() {
        #expect(HealthKitHealthSource(store: FakeHealthStore.denied()).isDenied)
        #expect(!HealthKitHealthSource(store: FakeHealthStore()).isDenied)
        let undecided = FakeHealthStore()
        undecided.statuses = [:]
        #expect(!HealthKitHealthSource(store: undecided).isDenied)
        #expect(HealthStatus.denied.value == inRunLanguage("Sin permiso", en: "No permission"))
        #expect(ProfileSheet.healthNote(.connected) != ProfileSheet.healthNote(.notConnected))
        #expect(ProfileSheet.healthNote(.connected).contains(inRunLanguage("Apple Salud", en: "Apple Health")))
        #expect(!ProfileSheet.healthNote(.connected).contains(inRunLanguage("todavía no está conectada", en: "isn't connected yet")))
    }

    @Test("Ayuda sin dirección no abre un correo vacío; el avatar usa la inicial del perfil")
    func supportAndAvatar() throws {
        #expect(SupportMail.url(address: "") == nil)
        let url = try #require(SupportMail.url(address: "ayuda@example.com"))
        #expect(url.scheme == "mailto" && url.absoluteString.contains("ayuda@example.com"))
        #expect(UserProfile.initial(of: nil) == "")
        let context = try makeFreshContext()
        let profile = UserProfile.current(in: context)
        #expect(UserProfile.initial(of: profile) == "")
        profile.name = "  ana maría"
        #expect(UserProfile.initial(of: profile) == "A")
    }

    @Test("Menos de una hora se dice en minutos, no 0 h")
    func hoursUnderOne() throws {
        let start = canvasToday.addingTimeInterval(-3600)
        let workout = Workout(startedAt: start, routineName: "Full body A", routineKey: "f", type: .full)
        workout.endedAt = start.addingTimeInterval(15 * 60)
        let data = TuData(now: canvasToday, workouts: [workout])
        #expect(data.hoursValue.contains("15"))
        #expect(!data.hoursValue.hasPrefix("0"))
    }

    @Test("La Biblioteca no cuenta sesiones abiertas que quedaron sin cerrar")
    func libraryIgnoresOrphans() {
        let done = Workout(startedAt: canvasToday.addingTimeInterval(-86_400 * 2), routineName: "A", routineKey: "a", type: .full)
        done.endedAt = done.startedAt.addingTimeInterval(1800)
        let orphan = Workout(startedAt: canvasToday.addingTimeInterval(-86_400), routineName: "B", routineKey: "b", type: .full)
        let live = Workout(startedAt: canvasToday, routineName: "C", routineKey: "c", type: .full)
        let counted = ExerciseHistoryIndex.counted([done, orphan, live], liveStart: canvasToday)
        #expect(counted.map(\.routineKey) == ["a", "c"])
        #expect(ExerciseHistoryIndex.counted([done, orphan, live], liveStart: nil).map(\.routineKey) == ["a"])
    }

    @Test("Series por semana: una barra con relleno nunca dice 0")
    func perWeekNeverZero() {
        #expect(ProgresoData.perWeek(0.3) == 0.3.formatted(.number.precision(.fractionLength(1))))
        #expect(ProgresoData.perWeek(0) == "0")
        #expect(ProgresoData.perWeek(11.4) == "11")
    }

    @Test("Plurales: con 1 sale en singular, en español y en inglés")
    func plurals() throws {
        let en = try #require(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        let es = try #require(Bundle.main.path(forResource: "es", ofType: "lproj").flatMap(Bundle.init(path:)))
        func format(_ bundle: Bundle, _ key: String, _ args: CVarArg...) -> String {
            String(format: bundle.localizedString(forKey: key, value: nil, table: nil), locale: Locale(identifier: "en"), arguments: args)
        }
        #expect(format(es, "%lld récords", 1) == "1 récord")
        #expect(format(en, "%lld récords", 1) == "1 record")
        #expect(format(es, "Hace %lld semanas", 1) == "Hace 1 semana")
        #expect(format(es, "Hace %lld semanas", 3) == "Hace 3 semanas")
        #expect(format(en, "Hace %lld semanas", 1) == "1 week ago")
        #expect(format(es, "Constancia: %lld semanas seguidas", 1) == "Constancia: 1 semana seguida")
        #expect(format(es, "%lld de %lld ejercicios", 1, 1) == "1 de 1 ejercicio")
        #expect(format(en, "%lld de %lld ejercicios", 2, 5) == "2 of 5 exercises")
        #expect(format(es, "Hoy toca %@: %lld ejercicios, %lld min.", "Empuje B", 1, 20) == "Hoy toca Empuje B: 1 ejercicio, 20 min.")
        #expect(format(es, "%@ en Curlift: %lld min, %lld series, %lld récords", "Hoy", 45, 1, 1) == "Hoy en Curlift: 45 min, 1 serie, 1 récord")
        #expect(format(es, "Tu mejor racha: %lld semanas", 1) == "Tu mejor racha: 1 semana")
    }
}

extension GoalsTests {
    @Test func differentSessionAndDayGoalsAreExplained() throws {
        #expect(GoalsView.scheduleNote(days: nil, sessions: 5) == nil)
        #expect(GoalsView.scheduleNote(days: 0, sessions: 5) == nil)
        #expect(GoalsView.scheduleNote(days: 3, sessions: 3) == nil)
        let note = try #require(GoalsView.scheduleNote(days: 3, sessions: 5))
        #expect(note.contains("3") && note.contains("5"))
    }
}
