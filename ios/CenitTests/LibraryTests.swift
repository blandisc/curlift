import Testing
import Foundation
import UIKit
import SwiftData
import CenitCore
import CenitMotion
import CenitDesign
@testable import Cenit

/// La biblioteca sembrada con sus extras.
@MainActor
private func libraryContext() throws -> ModelContext {
    let context = try makeContext()
    LibraryCatalog.ensure(in: context)
    return context
}

@MainActor
private func all<T: PersistentModel>(_ type: T.Type, _ context: ModelContext) -> [T] {
    (try? context.fetch(FetchDescriptor<T>())) ?? []
}

/// Hoy, Empuje B con el press banca hecho y el press inclinado a la mitad (34 × 10, 10), como el diseño.
@MainActor
private func sessionToday(_ context: ModelContext) throws -> SessionModel {
    let routine = try pushRoutine(context)
    let clock = FixedClock(now: canvasToday.addingTimeInterval(31 * 60))
    let model = DemoScreen.push(routine: routine, context: context, start: canvasToday, clock: clock, rest: .automatic)
    model.simulate(count: 8, from: canvasToday)
    return model
}

@MainActor
@Suite("Biblioteca")
struct LibraryTests {
    /// A «Press con mancuernas» y «Sentadilla con copa» les faltaban, y esas series no contaban para hombro, tríceps ni
    /// glúteo.
    @Test("Los ejercicios que mueven varias articulaciones dicen qué músculos ayudan") func compoundsNameTheirHelpers() throws {
        let context = try makeFreshContext()
        let moves = ["press", "squat", "row", "pulldown", "push-up", "pull-up", "chin-up", "dip", "lunge", "deadlift", "thrust", "fly", "swing"]
        // Los que llevan esas palabras y son de una sola articulación o de sostenerse, y las de cardio.
        let alone: Set<String> = ["straight-arm-pulldown", "rope-straight-arm-pulldown", "sissy-squat", "half-kneeling-pallof-press", "pallof-press", "leg-press-calf-raise",
                                  "side-plank-hip-dip"]
        var checked = 0
        for exercise in try context.fetch(FetchDescriptor<Exercise>()) where exercise.muscle != .cardio && !alone.contains(exercise.key) {
            let words = Set(exercise.key.split(separator: "-").map(String.init))
            guard moves.contains(where: { move in Set(move.split(separator: "-").map(String.init)).isSubset(of: words) }) else { continue }
            checked += 1
            #expect(!exercise.secondaryMuscles.isEmpty, "\(exercise.key): sus series no cuentan para los músculos que ayudan")
        }
        #expect(checked > 100)
        // En una biblioteca que ya estaba instalada se completan al actualizar.
        let press = try #require(try context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.key == "db-bench-press" })).first)
        press.secondaryMusclesRaw = ""
        LibraryCatalog.ensure(in: context)
        #expect(press.secondaryMuscles == [.shoulders, .triceps])
    }

    @Test("El mismo movimiento ayuda a los mismos músculos: todo press y lagartija de pecho, y todo peso muerto rumano")
    func sameMoveSameHelpers() throws {
        var presses = 0, hinges = 0
        for exercise in try makeFreshContext().fetch(FetchDescriptor<Exercise>()) {
            let words = Set(exercise.key.split(separator: "-").map(String.init)), helpers = Set(exercise.secondaryMuscles)
            // El press Svend aprieta un disco: los codos casi no trabajan.
            if exercise.muscle == .chest, words.contains("press") || words.isSuperset(of: ["push", "up"]), exercise.key != "plate-press" {
                presses += 1
                #expect(helpers.isSuperset(of: [.shoulders, .triceps]), "\(exercise.key)")
            }
            if words.contains("rdl") || words.isSuperset(of: ["romanian", "deadlift"]) {
                hinges += 1
                #expect(helpers.isSuperset(of: [.glutes, .back]), "\(exercise.key)")
            }
            if words.contains("shrug") || exercise.key == "nordic-curl" { #expect(helpers.isEmpty, "\(exercise.key)") }
        }
        #expect(presses > 30 && hinges >= 6)
    }

    @Test("Una biblioteca ya instalada recibe la corrección, salvo lo que cambió la persona")
    func correctsInstalledHelpers() throws {
        let context = try makeFreshContext()
        let all = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Exercise>()).map { ($0.key, $0) })
        for (key, former) in LibraryCatalog.formerSecondaries {
            let exercise = try #require(all[key], "\(key)")
            #expect(exercise.secondaryMuscles != former, "\(key) no cambió")
            exercise.secondaryMuscles = former
        }
        let mine = try #require(all["db-shrug"])
        mine.secondaryMuscles = [.biceps]
        LibraryCatalog.ensure(in: context)
        #expect(all["squeeze-press"]?.secondaryMuscles == [.triceps, .shoulders])
        #expect(all["nordic-curl"]?.secondaryMuscles == [])
        for (key, former) in LibraryCatalog.formerSecondaries { #expect(all[key]?.secondaryMuscles != former, "\(key)") }
        #expect(mine.secondaryMuscles == [.biceps])
    }

    @Test("Estirar no suma series a ningún músculo")
    func stretchingIsNotASet() throws {
        let exercises = try makeFreshContext().fetch(FetchDescriptor<Exercise>())
        let stretches = exercises.filter { LibraryCatalog.mobilityKeys.contains($0.key) }
        #expect(stretches.count > 60 && stretches.allSatisfy { $0.seriesShares.isEmpty })
        #expect(exercises.first { $0.key == "squat" }?.seriesShares == [.legs: 1])
    }

    @Test func revertingAnExerciseRetainsUnsetRules() {
        let ex = Exercise(key: "test", name: "Prueba", nameEN: "Test", equipment: "A", equipmentEN: "B",
                          muscle: .core, load: .bodyweight)
        let revert = ExerciseDraft.restorePoint(for: ex)
        ExerciseDraft.canvasExample.apply(to: ex)
        revert()
        #expect(ex.name == "Prueba" && ex.nameEN == "Test" && ex.equipment == "A" && ex.equipmentEN == "B")
        #expect(ex.progressionData == nil && ex.restSettingData == nil && ex.secondaryMusclesRaw.isEmpty)
    }

    @Test func customCoreKeepsExplicitMeasurement() throws {
        let context = try makeContext()
        var draft = ExerciseDraft()
        draft.name = "Crunch"
        draft.primary = .core
        draft.equipment = .bodyweight
        for measure in ExerciseMeasure.allCases {
            draft.measure = measure
            let exercise = draft.create(in: context)
            let spec = exercise.defaultSpec(last: nil, seconds: nil, reps: 10)
            #expect(spec.seconds == (measure.isTimed ? 45 : nil))
            #expect(spec.reps == (measure.isTimed ? nil : 10))
        }
        #expect(ExerciseDraft.sameName("  Remo Kroc", "remo króc "))
        #expect(ExerciseDraft.sameName("Remo   Kroc", "remo kroc"))
        #expect(!ExerciseDraft.sameName("Remo Kroc", "Remo Kroc sentado"))
    }

    @Test func extrasAreSeededOnce() throws {
        let context = try libraryContext()
        let count = all(Exercise.self, context).count
        // 33 del catálogo de Seed (con la sentadilla con copa y el press con mancuernas de Primer día) más los extras: los
        // 17 del diseño y los de la biblioteca ampliada (147, más las tandas de Free Exercise DB).
        #expect(count == 33 + LibraryCatalog.extras.count)
        #expect(count == 212 + 35 + 29 + 12 + 10 + 10 + 22 + 24 + 25 + 19 + 30 + 38 + 71 - 3)   // 3 repetidos fuera;   // +: Free Exercise DB (tandas 6–9) (tandas 10–14) y variantes de agarre y postura (tandas 15 y 16) y calentar y estirar (tanda 17)
        LibraryCatalog.ensure(in: context)
        #expect(all(Exercise.self, context).count == count)
        let incline = try #require(LibraryActions.exercise("incline-db-press", in: context))
        #expect(incline.secondaryMuscles == [.shoulders, .triceps])
        #expect(LibraryData(exercises: all(Exercise.self, context), workouts: [], now: canvasToday).entries(in: .cardio).count >= 5)
    }

    @Test("Buscar en español e inglés, con sinónimos y a medias", arguments: [
        ("press inc", "incline-db-press"), ("Incline press", "incline-db-press"), ("bench", "bench-press"),
        ("chamorros", "calf-raise"), ("lagartijas", "push-up"), ("push up", "push-up"), ("treadmill", "treadmill"),
        ("sentadila", "squat"), ("extensión de pierna", "leg-extension"), ("remo en polea", "seated-cable-row"),
        ("curl predicador", "preacher-curl"), ("peck deck", "pec-deck"), ("abductor", "hip-abduction"),
        ("encogimientos", "barbell-shrug"), ("sentadilla frontal", "front-squat"), ("Leg extension", "leg-extension"),
        ("pullover en polea", "straight-arm-pulldown"), ("curl martillo en polea", "cable-hammer-curl"),
    ])
    func search(_ query: String, _ key: String) throws {
        let context = try libraryContext()
        let data = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: canvasToday)
        #expect(data.search(query).first?.key == key, "\(query) → \(data.search(query).prefix(3).map(\.key))")
    }

    /// Quien ya los tenía con el nombre de antes recibe el nuevo; si lo había cambiado, se respeta.
    @Test func renamedExercisesTakeTheNewName() throws {
        let context = try makeContext()
        LibraryCatalog.ensure(in: context)
        let pec = try #require(LibraryActions.exercise("pec-deck", in: context))
        let pulldown = try #require(LibraryActions.exercise("straight-arm-pulldown", in: context))
        let hammer = try #require(LibraryActions.exercise("cable-hammer-curl", in: context))
        #expect(pec.name == "Pec deck")
        #expect(pulldown.name == "Jalón con brazos rectos")
        #expect(hammer.name == "Curl martillo en polea con cuerda")
        pec.name = "Peck deck"
        pulldown.name = "Pullover en polea"
        hammer.name = "Mi curl de cuerda"
        LibraryCatalog.applyRenames(to: all(Exercise.self, context))
        #expect(pec.name == "Pec deck")
        #expect(pulldown.name == "Jalón con brazos rectos")
        #expect(hammer.name == "Mi curl de cuerda", "El nombre que puso la persona se respeta")
        for (key, old) in LibraryCatalog.renamedFrom {
            #expect(LibraryCatalog.allAliases[key]?.contains(old.lowercased()) == true, "\(key): «\(old)» sigue en el buscador")
        }
    }

    @Test("El encabezado cuenta solo los que creaste (E3); \"tuyos\" en las listas sigue siendo hechos o creados")
    func headerCountsCreated() throws {
        let context = try libraryContext()
        let before = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: canvasToday)
        #expect(before.createdCount == 0)
        #expect(before.entries.filter(\.isMine).count > 0, "Lo que ya hiciste sigue primero en las listas")
        let kroc = Exercise(key: "propio-kroc", name: "Remo Kroc", nameEN: "Kroc row", equipment: "Mancuernas",
                            equipmentEN: "Dumbbells", muscle: .back, load: .dumbbells)
        kroc.isCustom = true
        context.insert(kroc)
        let after = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: canvasToday)
        #expect(after.createdCount == 1)
    }

    @Test func searchPutsYoursFirst() throws {
        let context = try libraryContext()
        let data = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: canvasToday)
        let sections = data.searchSections("press inc")
        // El press inclinado (con mancuernas) ya lo has hecho; el de Smith no.
        #expect(sections.mine.map(\.key).contains("incline-db-press"))
        #expect(sections.library.map(\.key).contains("smith-incline-press"))
        #expect(!sections.mine.contains { $0.key == "smith-incline-press" })
    }

    @Test func groupListsYoursFirstAndFiltersByEquipment() throws {
        let context = try libraryContext()
        let data = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: canvasToday)
        let chest = data.list(.chest)
        let firstNever = try #require(chest.firstIndex { !$0.isMine })
        #expect(chest.prefix(firstNever).allSatisfy { $0.isMine })
        #expect(chest.suffix(from: firstNever).allSatisfy { !$0.isMine })
        #expect(data.list(.chest, equipment: .dumbbells).allSatisfy { $0.loadKind == .dumbbells })
        #expect(data.list(.chest, equipment: .machine).allSatisfy { $0.loadKind == .machine || $0.loadKind == .cable })
        #expect(data.top.count == 4)
    }

    @Test("Tus marcas: banda, récord de hoy, más reps y mejor volumen, del historial guardado")
    func marksFromHistory() throws {
        let context = try libraryContext()
        _ = try sessionToday(context)
        let incline = try #require(LibraryActions.exercise("incline-db-press", in: context))
        let data = FichaData(exercise: incline, workouts: all(Workout.self, context), now: canvasToday.addingTimeInterval(31 * 60))
        // 1RM estimado de 42 kg (la banda suavizada entre sesiones) y el récord de hoy, 34 × 10.
        #expect(data.oneRepMax == 42)
        let band = try #require(data.marks.oneRepMax)
        #expect(band.low < band.central && band.central < band.high)
        #expect(data.recordLine == String(localized: "Récord hoy · \(LibraryText.performance(SetPerformance(weight: 34, reps: 10), bodyweight: false))"))
        #expect(data.recordIsToday)
        // Más reps: 10 a 34 kg (en empate, la más pesada). Mejor volumen: la vez pasada, 32 × 30 = 960.
        #expect(data.marks.mostReps?.value == SetPerformance(weight: 34, reps: 10))
        #expect(data.marks.bestVolume?.value == 960)
        // Historial: hoy con dos hechas y una por hacer.
        let today = try #require(data.historyRows.first)
        #expect(today.label == String(localized: "Hoy"))
        #expect(today.done == 2 && today.pending == 1)
        #expect(!today.summary.isEmpty)
        // La evolución de 3 meses sube 34 − la primera sesión.
        let evolution = data.evolution(.threeMonths)
        #expect(evolution.points.last?.value == 34)
        #expect(evolution.change > 0)
        // La regla de la ficha: 34 de 42.
        #expect(abs((data.marks.heaviest?.value.weight ?? 0) / (data.oneRepMax ?? 1) - 0.81) < 0.01)
    }

    private func workout(_ exercise: Exercise, at date: Date, sets: [(weight: Double, value: Int)]) -> Workout {
        let result = Workout(startedAt: date, routineName: "Prueba", routineKey: "test", type: .full)
        result.endedAt = date.addingTimeInterval(120)
        result.sets = sets.enumerated().map { index, value in
            let set = WorkoutSet()
            set.exercise = exercise
            set.order = index
            set.weight = value.weight
            if exercise.measure.isTimed {
                set.kindRaw = SetKind.timed.rawValue
                set.seconds = value.value
            } else {
                set.reps = value.value
            }
            return set
        }
        return result
    }

    @Test("DO-A: dominadas dice tu mejor serie, no un máximo estimado del puro lastre; sin lastre, las repeticiones")
    func bodyweightShowsBestSet() {
        let pullUp = Exercise(key: "pull-test", name: "Dominadas", nameEN: "Pull-up", muscle: .back, load: .bodyweight, isBodyweight: true)
        let day = canvasToday.addingTimeInterval(-86_400)
        let loaded = FichaData(exercise: pullUp, workouts: [workout(pullUp, at: day, sets: [(0, 10), (5, 6)])], now: canvasToday)
        #expect(loaded.oneRepMax == nil)
        #expect(loaded.bestSet == LibraryText.performance(SetPerformance(weight: 5, reps: 6), bodyweight: true))
        #expect(!loaded.evolutionNote(loaded.evolution(.threeMonths)).contains("1RM"))
        #expect(!loaded.shareText.contains("1RM"))
        let free = FichaData(exercise: pullUp, workouts: [workout(pullUp, at: day, sets: [(0, 10)])], now: canvasToday)
        #expect(free.oneRepMax == nil && free.bestSet == nil && free.marks.mostReps?.value.reps == 10)
    }

    @Test("La ficha conserva los segundos y su carga sin inventar repeticiones ni récords de fuerza")
    func timedExerciseHistory() throws {
        for measure in [ExerciseMeasure.time, .weightAndTime] {
            let exercise = Exercise(key: "timed-test", name: "Plancha", nameEN: "Plank", muscle: .core, load: .bodyweight)
            exercise.measure = measure
            let earlier = workout(exercise, at: canvasToday.addingTimeInterval(-86400),
                                  sets: [(measure.carriesWeight ? 24 : 0, 30), (measure.carriesWeight ? 20 : 0, 45)])
            let later = workout(exercise, at: canvasToday, sets: [(measure.carriesWeight ? 26 : 0, 30), (28, 0)])
            let data = FichaData(exercise: exercise, workouts: [later, earlier], now: canvasToday)
            let rows = data.historyRows
            #expect(data.marks.sessions == 2 && data.marks.lastDate == canvasToday)
            #expect(rows.map(\.done) == [1, 2])
            #expect(rows.allSatisfy { !$0.isBest && $0.change == nil })
            let best = SessionText.timed(45, weight: measure.carriesWeight ? 20 : 0)
            let first = SessionText.timed(30, weight: measure.carriesWeight ? 24 : 0)
            let latest = SessionText.timed(30, weight: measure.carriesWeight ? 26 : 0)
            #expect(rows.map(\.summary) == [latest, first + ", " + best])
            #expect(data.recordValue == best && data.lastValue == latest)
            #expect(data.oneRepMax == nil && data.mostReps == nil && data.bestVolume == nil)
            #expect(data.recordLine == nil && !data.lastIsRecord && data.monthChange == nil)
            #expect(data.evolution(.all).isEmpty)
            let library = LibraryData(exercises: [exercise], workouts: [later, earlier], now: canvasToday)
            let entry = try #require(library.entry(exercise.key))
            #expect(entry.bestSeconds == 45 && entry.marks == data.marks)
        }
    }

    @Test("Cambiar a tiempo conserva el lastre histórico y comparte el mejor tiempo, sin marcas antiguas de fuerza")
    func timedHistoryAfterEditingMeasurement() {
        let exercise = Exercise(key: "timed-change", name: "Prueba", nameEN: "Test", muscle: .core, load: .dumbbells)
        let strength = workout(exercise, at: canvasToday.addingTimeInterval(-3600), sets: [(80, 8)])
        exercise.measure = .weightAndTime
        let loaded = workout(exercise, at: canvasToday.addingTimeInterval(-86400), sets: [(20, 45)])
        var draft = ExerciseDraft(exercise)
        draft.measure = .time
        draft.apply(to: exercise)
        let unweighted = workout(exercise, at: canvasToday, sets: [(0, 30)])
        let data = FichaData(exercise: exercise, workouts: [strength, unweighted, loaded], now: canvasToday)
        let best = SessionText.timed(45, weight: 20)
        #expect(data.historyRows.last?.summary == best)
        #expect(data.lastValue == SessionText.seconds(30))
        #expect(data.recordValue == best && !data.recordIsToday)
        #expect(data.oneRepMax == nil && data.mostReps == nil && data.bestVolume == nil)
        let line = String(localized: "Récord · \(best) · \(FichaData.shortDate(loaded.startedAt))")
        #expect(data.shareText.split(separator: "\n").map(String.init) ==
            [exercise.localizedName, data.detail, line, String(localized: "Desde Curlift")])
        let longer = workout(exercise, at: canvasToday, sets: [(0, 60)])
        let improved = FichaData(exercise: exercise, workouts: [loaded, longer], now: canvasToday)
        #expect(improved.recordIsToday && improved.recordValue == SessionText.seconds(60))
    }

    @Test("A igual peso, la estrella del historial coincide con la mejor serie de Progreso")
    func historyUsesRecordRepetitions() {
        for weight in [30.0, 0.0, -10.0] {
            let exercise = Exercise(key: "test", name: "Prueba", nameEN: "Test", muscle: .back,
                                    load: weight > 0 ? .barbell : .bodyweight, isBodyweight: weight <= 0)
            let first = workout(exercise, at: canvasToday.addingTimeInterval(-7200), sets: [(weight, 6)])
            let best = workout(exercise, at: canvasToday.addingTimeInterval(-3600), sets: [(weight, 10)])
            let tied = workout(exercise, at: canvasToday, sets: [(weight, 10)])
            let data = FichaData(exercise: exercise, workouts: [tied, first, best], now: canvasToday)
            #expect(data.marks.heaviest?.date == best.startedAt)
            #expect(data.historyRows.filter(\.isBest).map(\.date) == [best.startedAt])
            #expect(data.lastIsRecord)
            first.startedAt = best.startedAt
            let sameDate = FichaData(exercise: exercise, workouts: [first, best], now: canvasToday)
            #expect(Set(sameDate.historyRows.map(\.id)).count == 2)
            #expect(sameDate.historyRows.map(\.isBest) == [true, false])
        }
    }

    /// La tira de tres datos bajo el nombre.
    @Test("Ficha LP-A: récord, última y en 30 días")
    func fichaStats() throws {
        let context = try libraryContext()
        _ = try sessionToday(context)
        let incline = try #require(LibraryActions.exercise("incline-db-press", in: context))
        let data = FichaData(exercise: incline, workouts: all(Workout.self, context), now: canvasToday.addingTimeInterval(31 * 60))
        let top = LibraryText.performance(SetPerformance(weight: 34, reps: 10), bodyweight: false)
        #expect(data.recordValue == top)
        #expect(data.lastValue == top)
        // Iguales: la tira no repite el número (Sesiones + Última con estrella).
        #expect(data.lastIsRecord)
        // Cinco semanas sembradas: hay con qué comparar y la fuerza subió.
        let change = try #require(data.monthChange)
        #expect(change > 0)
        // Un ejercicio que nunca has hecho: sin datos (la ficha dice «Aún no lo haces»).
        let never = try #require(LibraryActions.exercise("decline-press", in: context))
        let empty = FichaData(exercise: never, workouts: all(Workout.self, context), now: canvasToday)
        #expect(empty.marks.isEmpty)
        #expect(empty.recordValue == nil && empty.lastValue == nil && empty.monthChange == nil)
        #expect(!empty.lastIsRecord)
    }

    /// La pestaña de entrada. En la sesión, Técnica; en la Biblioteca o una rutina, Progreso; nunca hecho, Técnica.
    @Test("Ficha LP-A: la pestaña de entrada")
    func fichaDefaultTab() throws {
        let context = try makeContext()
        let routine = try pushRoutine(context)
        let item = try #require(routine.sortedItems.dropFirst().first)
        let source = FichaOrigin.routine(name: routine.localizedName, number: 2, routineKey: routine.key, itemID: item.persistentModelID)
        #expect(FichaTab.initial(origin: .session(routine: "Empuje B", number: 2), everDone: true) == .technique)
        #expect(FichaTab.initial(origin: .library(.chest), everDone: true) == .progress)
        #expect(FichaTab.initial(origin: source, everDone: true) == .progress)
        #expect(FichaTab.initial(origin: .library(.chest), everDone: false) == .technique)
        #expect(FichaTab.initial(origin: .library(.chest), everDone: true, override: "historial") == .history)
        #expect(FichaTab.initial(origin: .library(.chest), everDone: true, override: "otra") == .progress)
        #expect(FichaTab.allCases.map(\.title) == [String(localized: "Técnica"), String(localized: "Progreso"),
                                                     String(localized: "Historial")])
    }

    @Test func libraryRowShowsTodayRecord() throws {
        let context = try libraryContext()
        _ = try sessionToday(context)
        let now = canvasToday.addingTimeInterval(31 * 60)
        let data = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: now)
        let incline = try #require(data.entry("incline-db-press"))
        #expect(incline.isRecent)
        #expect(LibraryText.when(incline, now: now) == String(localized: "récord hoy"))
        let never = try #require(data.entry("decline-press"))
        #expect(LibraryText.when(never, now: now) == String(localized: "Nunca lo has hecho"))
        #expect(LibraryText.best(never) == nil)
    }

    @Test("Ocultar y deshacer: no aparece al buscar ni al reemplazar; el historial se queda")
    func hideAndUndo() throws {
        let context = try libraryContext()
        let key = "incline-db-press"
        LibraryActions.setHidden(true, key: key, context: context)
        let hidden = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: canvasToday)
        #expect(hidden.entry(key) == nil)
        #expect(!hidden.search("press inclinado").contains { $0.key == key })
        let history = TrainingHistory(context: context, before: canvasToday)
        #expect(!SessionStore.catalog(in: context, history: history).contains { $0.key == key })
        #expect(!history.outcomes(of: key).isEmpty)
        LibraryActions.setHidden(false, key: key, context: context)
        let back = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: canvasToday)
        #expect(back.entry(key) != nil)
    }

    @Test("B02 y B06 · Los filtros y la búsqueda recuperan el historial al volver a mostrar un ejercicio")
    func filteredHistoryAfterReopening() throws {
        let context = try libraryContext()
        let key = "incline-db-press"
        let filter = ExerciseFilter(zone: .chest, equipment: .dumbbells, onlyMine: true)
        let query = "press inc"
        let initial = TrainingHistory(context: context, before: canvasToday).outcomes(of: key).count
        #expect(initial > 0)
        for hidden in [true, false] {
            LibraryActions.setHidden(hidden, key: key, context: context)
            let reopened = ModelContext(context.container)
            let data = try LibraryData(exercises: reopened.fetch(FetchDescriptor<Exercise>()),
                                       workouts: reopened.fetch(FetchDescriptor<Workout>()), now: canvasToday)
            let rows = data.filtered(filter, query: query)
            let sections = data.searchSections(query, filter: filter)
            #expect(rows.map(\.key) == sections.mine.map(\.key))
            #expect(sections.library.isEmpty)
            #expect(rows.filter { $0.key == key }.count == (hidden ? 0 : 1))
            #expect(rows.allSatisfy { $0.group == .chest && $0.loadKind == .dumbbells && $0.isMine })
            #expect(TrainingHistory(context: reopened, before: canvasToday).outcomes(of: key).count == initial)
        }
    }

    @Test("Crear un ejercicio: su nombre en el idioma en que se escribió, tipo de carga y reglas")
    func createExercise() throws {
        let context = try libraryContext()
        let exercise = ExerciseDraft.canvasExample.create(in: context, now: canvasToday)
        #expect(exercise.isCustom)
        #expect(exercise.name == "Remo Kroc")
        #expect(exercise.nameLanguage == (AppLanguage.isEnglish ? "en" : "es"))
        #expect(exercise.muscle == .back && exercise.secondaryMuscles == [.biceps])
        #expect(exercise.loadKind == .dumbbells && exercise.isUnilateral)
        #expect(exercise.progression == .doubleProgression(minReps: 10, maxReps: 15, increment: LoadKind.dumbbells.step))
        #expect(exercise.restSetting == .fixed(seconds: 90))
        let data = LibraryData(exercises: all(Exercise.self, context), workouts: [], now: canvasToday)
        #expect(data.search("kroc").first?.key == exercise.key)
        #expect(data.entry(exercise.key)?.isMine == true)
        // "Solo reps" es peso corporal.
        var bodyweight = ExerciseDraft()
        bodyweight.name = "Dominada australiana"
        bodyweight.measure = .reps
        let made = bodyweight.create(in: context)
        #expect(made.loadKind == .bodyweight && made.isBodyweight)
        // «Con tu peso» con peso y reps se puede hacer con ayuda o con lastre.
        var assisted = ExerciseDraft()
        assisted.name = "Fondos en máquina"
        assisted.equipment = .bodyweight
        assisted.measure = .weightAndReps
        let dips = assisted.create(in: context)
        #expect(dips.loadKind == .bodyweight && dips.isBodyweight && dips.measure == .weightAndReps)
        #expect(ExerciseDraft(dips).equipment == .bodyweight && ExerciseDraft(dips).measure == .weightAndReps)
    }

    @Test("Editar un ejercicio sembrado con el mismo formulario")
    func editExercise() throws {
        let context = try libraryContext()
        let incline = try #require(LibraryActions.exercise("incline-db-press", in: context))
        var draft = ExerciseDraft(incline)
        #expect(draft.equipment == .dumbbell && draft.primary == .chest)
        #expect(draft.secondary == [.shoulders, .triceps])
        draft.name = AppLanguage.isEnglish ? "Incline DB press" : "Press inclinado con mancuernas"
        draft.secondary = [.shoulders]
        draft.progression = .double(8, 10)
        draft.apply(to: incline)
        #expect(incline.localizedName == draft.name)
        #expect(incline.secondaryMuscles == [.shoulders])
        #expect(incline.progression == .doubleProgression(minReps: 8, maxReps: 10, increment: 2))
        #expect(!incline.isCustom)
        // Sin regla en la rutina, la progresión usa la del ejercicio.
        let routine = try pushRoutine(context)
        #expect(Planner.plan(for: routine, history: TrainingHistory(workouts: []), now: canvasToday).exercises.contains { $0.exerciseID == incline.key })
    }

    @Test("Fallar al agregar conserva el orden, y reintentar inserta una sola vez")
    func retryAdd() throws {
        let context = try libraryContext()
        let routine = try pushRoutine(context)
        let exercise = try #require(LibraryActions.exercise("db-fly", in: context))
        let before = routine.sortedItems.compactMap { $0.exercise?.key }
        let order = try #require(LibraryActions.slots(in: routine).first { $0.order == 2 }).order
        let previous = SaveProblems.current
        SaveProblems.current = SaveProblems()
        defer { SaveProblems.current = previous }
        let disk = FailingSaveTarget()
        let result = LibraryActions.add(exercise, to: routine, at: order, workouts: [], context: context, target: disk)
        #expect(result == nil && disk.attempts == 1)
        #expect(!context.hasChanges && !SaveProblems.current.canRetry)
        #expect(routine.sortedItems.map(\.order) == Array(before.indices))
        #expect(routine.sortedItems.compactMap { $0.exercise?.key } == before)
        let afterFailure = ModelContext(context.container)
        #expect(try pushRoutine(afterFailure).sortedItems.compactMap { $0.exercise?.key } == before)
        let added = try #require(LibraryActions.add(exercise, to: routine, at: order, workouts: [], context: context))
        let reopened = ModelContext(context.container)
        var expected = before
        expected.insert(exercise.key, at: order)
        let saved = try pushRoutine(reopened)
        #expect(saved.sortedItems.compactMap { $0.exercise?.key } == expected)
        #expect(saved.sortedItems[order].sortedSets.count == 3 && SaveProblems.current.notice == nil)
        LibraryActions.undoAdd(added, context: context)
        let undone = ModelContext(context.container)
        #expect(try pushRoutine(undone).sortedItems.compactMap { $0.exercise?.key } == before)
    }

    @Test("La primera nota inglesa se lee en la ficha y sobrevive al cambio de nombre")
    func firstEnglishNote() throws {
        let context = try libraryContext()
        let push = try pushRoutine(context)
        let item = try #require(push.sortedItems.first)
        let exercise = try #require(item.exercise)
        exercise.note = nil
        item.pinnedNote = nil
        item.pinnedNoteEN = nil
        try context.save()
        let origin = FichaOrigin.routine(name: push.localizedName, number: 1, routineKey: push.key, itemID: item.persistentModelID)
        let note = "Keep elbows in"
        try #require(FichaNotes.save(note, exercise: exercise, origin: origin, routines: [push], context: context, english: true))
        let editing = ModelContext(context.container)
        let saved = try pushRoutine(editing)
        let lift = try #require(saved.sortedItems.first?.exercise)
        #expect(FichaData(exercise: lift, workouts: [], now: canvasToday).note(routines: [saved], origin: origin) == note)
        var draft = RoutineDraft(routine: saved)
        #expect(draft.items.first?.note == note)
        draft.name = "Renombrada"
        try #require(RoutineEditorTarget.edit(saved.key).commit(draft, into: saved, context: editing, now: canvasToday))
        let reopened = ModelContext(context.container)
        let row = try #require(try pushRoutine(reopened).sortedItems.first)
        #expect(row.pinnedNoteEN == note && row.pinnedNote == nil && row.localizedNote == note)
    }

    @Test("Agregar a una rutina: en el lugar elegido, sin partir la superserie, y deshacer")
    func addToRoutine() throws {
        let context = try libraryContext()
        let routine = try pushRoutine(context)
        let before = routine.sortedItems.compactMap { $0.exercise?.key }
        let slots = LibraryActions.slots(in: routine)
        // Al principio y después de cada bloque: la superserie (elevaciones y face pull) es un solo lugar.
        #expect(slots.count == routine.blockCount + 1)
        #expect(slots.first?.order == 0)
        let afterIncline = try #require(slots.first { $0.order == 2 })
        let push = try #require(LibraryActions.exercise("db-fly", in: context))
        let entry = try #require(LibraryActions.add(push, to: routine, at: afterIncline.order, workouts: all(Workout.self, context), context: context))
        let keys = routine.sortedItems.compactMap { $0.exercise?.key }
        #expect(keys[2] == "db-fly")
        #expect(Array(keys.prefix(2)) == Array(before.prefix(2)))
        #expect(entry.sortedSets.count == 3)
        LibraryActions.undoAdd(entry, context: context)
        #expect(routine.sortedItems.compactMap { $0.exercise?.key } == before)
        #expect(routine.sortedItems.map(\.order) == Array(0..<before.count))
    }

    @Test("Desde la sesión, la ficha reemplaza con la hoja Reemplazar y edita con Nuevo ejercicio")
    func replaceFromFicha() throws {
        let context = try libraryContext()
        let model = try sessionToday(context)
        let slot = "incline-db-press"
        #expect(SessionFichaSheet.number(of: slot, in: model.session) == 2)
        let origin = FichaOrigin.session(routine: model.session.routineName, number: 2)
        #expect(origin.line == String(localized: "En \(model.session.routineName) · ejercicio \(2)"))
        let hooks = SessionFichaSheet.hooks(model: model, slot: slot)
        hooks.replace()
        #expect(model.destination == .replace(slot: slot))
        let alternative = try #require(model.alternatives(for: slot, reason: .busy).first)
        let newSlot = try #require(model.replace(slot, with: alternative, scope: .today, reason: .busy))
        #expect(model.session.exercise(newSlot)?.exerciseID == alternative.key)
        hooks.edit()
        #expect(model.destination == .editExercise(slot: slot))
        hooks.note()
        #expect(model.destination == .note(slot: slot))
    }

    @Test func libraryOriginLine() {
        #expect(FichaOrigin.library(.chest).line == String(localized: "Biblioteca · \(LibraryGroup.chest.name)"))
        #expect(!FichaOrigin.library(.chest).isSession)
    }

    @Test("Dos rutinas homónimas y dos dosis del mismo ejercicio conservan la fila tocada al renombrar y reordenar")
    func fichaKeepsRoutineAndRowIdentity() throws {
        let context = try libraryContext()
        let other = try pushRoutine(context)
        let exercise = try #require(LibraryActions.exercise("incline-db-press", in: context))
        let original = try #require(other.sortedItems.first { $0.exercise === exercise })
        let originalNote = original.localizedNote
        let globalNote = exercise.note
        let chosen = Routine(key: "duplicate-name", name: other.name, nameEN: other.nameEN, type: .empuje, estimatedMinutes: 15)
        context.insert(chosen)
        let routines = [other, chosen]
        for index in 0...1 {
            let item = RoutineExercise(order: index, exercise: exercise, note: "Nota \(index)")
            context.insert(item)
            item.routine = chosen
            for order in 0...index {
                let set = RoutineSet(order: order, spec: .work(20, reps: 8 + index))
                context.insert(set)
                set.item = item
            }
        }
        try context.save()
        let first = try #require(chosen.sortedItems.first)
        let second = try #require(chosen.sortedItems.last)
        let detail = RoutineDetailData(routine: chosen, routines: routines, workouts: [], now: canvasToday)
        let row = try #require(detail.rows.last)
        #expect(row.id != detail.rows.first?.id)
        let origin = FichaOrigin.routine(name: chosen.localizedName, number: row.number, routineKey: chosen.key, itemID: row.id)
        #expect(origin.sourceRoutine(in: routines) === chosen)
        #expect(origin.sourceRow(in: detail, exerciseKey: exercise.key)?.sets == 2)
        chosen.name = "Otro nombre"
        chosen.nameEN = "Another name"
        first.order = 1
        second.order = 0
        try context.save()
        let updated = RoutineDetailData(routine: chosen, routines: routines, workouts: [], now: canvasToday)
        #expect(origin.sourceRoutine(in: routines) === chosen)
        #expect(origin.sourceRow(in: updated, exerciseKey: exercise.key)?.number == 1)
        FichaNotes.save("Actualizada", exercise: exercise, origin: origin, routines: routines, context: context)
        #expect(second.localizedNote == "Actualizada")
        #expect(first.localizedNote == "Nota 0")
        #expect(original.localizedNote == originalNote)
        context.delete(second)
        try context.save()
        FichaNotes.save("No guardar", exercise: exercise, origin: origin, routines: routines, context: context)
        #expect(first.localizedNote == "Nota 0")
        #expect(original.localizedNote == originalNote)
        #expect(exercise.note == globalNote)
    }

    @Test("Sesión y reloj identifican la rutina por clave y conservan la nota general cuando se repite el ejercicio")
    func fichaSessionAndWatchUseUnambiguousNotes() throws {
        let context = try libraryContext()
        let other = try pushRoutine(context)
        let exercise = try #require(LibraryActions.exercise("incline-db-press", in: context))
        let original = try #require(other.sortedItems.first { $0.exercise === exercise })
        let untouched = original.localizedNote
        exercise.note = "General"
        let chosen = Routine(key: "same-name", name: other.name, nameEN: other.nameEN, type: .empuje, estimatedMinutes: 10)
        context.insert(chosen)
        let routines = [other, chosen]
        let origin = FichaOrigin.session(routine: chosen.localizedName, number: 1, routineKey: chosen.key)
        let data = FichaData(exercise: exercise, workouts: [], now: canvasToday)
        let first = try #require(LibraryActions.add(exercise, to: chosen, at: 0, workouts: [], context: context))
        first.pinnedNote = "Fila 1"
        try context.save()
        #expect(data.note(routines: routines, origin: origin) == "Fila 1")
        #expect(data.note(routines: routines, origin: .library(.chest)) == "General")
        #expect(data.note(routines: routines, origin: .session(routine: other.localizedName, number: 1)) == "General")
        let second = try #require(LibraryActions.add(exercise, to: chosen, at: 1, workouts: [], context: context))
        second.pinnedNote = "Fila 2"
        try context.save()
        #expect(data.noteItem(routines: routines, origin: origin) == nil)
        #expect(data.note(routines: routines, origin: origin) == "General")
        let plan = Planner.plan(for: chosen, history: TrainingHistory(workouts: []), now: canvasToday)
        #expect(plan.info[exercise.key]?.note == "General")
        #expect(plan.routineItems.map { $0.info.note } == ["Fila 1", "Fila 2"])
        let watch = WatchPlanBuilder.planned(chosen, day: canvasToday, context: context, now: canvasToday)
        #expect(watch.exerciseDetails?[exercise.key]?.note == "General")
        let store = SessionStore(context: context, routineName: chosen.localizedName, routineKey: chosen.key,
                                 type: .empuje, startedAt: canvasToday)
        #expect(store.routineItem(exerciseKey: exercise.key) == nil)
        FichaNotes.save("General editada", exercise: exercise, origin: .library(.chest), routines: routines, context: context)
        #expect(exercise.note == "General editada")
        #expect(first.localizedNote == "Fila 1")
        #expect(second.localizedNote == "Fila 2")
        #expect(original.localizedNote == untouched)
    }

    @Test func failedNoteRestoresBothLanguagesAndNeverFallsBackToGeneral() throws {
        let context = try libraryContext()
        let exercise = try #require(LibraryActions.exercise("incline-db-press", in: context))
        let routine = try pushRoutine(context)
        let item = try #require(routine.sortedItems.first { $0.exercise === exercise })
        let origin = FichaOrigin.routine(name: routine.localizedName, number: 2, routineKey: routine.key, itemID: item.persistentModelID)
        let original = (item.pinnedNote, item.pinnedNoteEN, exercise.note)
        let disk = FailingSaveTarget()
        let previous = SaveProblems.current
        SaveProblems.current = SaveProblems()
        defer { SaveProblems.current = previous }
        let failed = FichaNotes.save("Nueva", exercise: exercise, origin: origin, routines: [routine], context: context, target: disk)
        #expect(!failed && disk.attempts == 1)
        #expect(item.pinnedNote == original.0 && item.pinnedNoteEN == original.1)
        let missing = FichaNotes.save("Sin destino", exercise: exercise, origin: origin, routines: [], context: context, target: disk)
        #expect(!missing && disk.attempts == 1)
        #expect(exercise.note == original.2)
    }

    @Test func noteSavesWhereItLives() throws {
        let context = try libraryContext()
        let incline = try #require(LibraryActions.exercise("incline-db-press", in: context))
        let routines = all(Routine.self, context)
        let routine = try pushRoutine(context)
        let item = try #require(routine.sortedItems.first { $0.exercise === incline })
        let origin = FichaOrigin.routine(name: routine.localizedName, number: 2, routineKey: routine.key, itemID: item.persistentModelID)
        FichaNotes.save("Muesca 4", exercise: incline, origin: origin, routines: routines, context: context)
        #expect(FichaData(exercise: incline, workouts: [], now: canvasToday).note(routines: routines, origin: origin) == "Muesca 4")
        // Uno que no está en ninguna rutina guarda la nota en el ejercicio.
        let fly = try #require(LibraryActions.exercise("db-fly", in: context))
        FichaNotes.save("Codos suaves", exercise: fly, origin: .library(.chest), routines: routines, context: context)
        #expect(fly.note == "Codos suaves")
    }
}

@MainActor
@Suite("Biblioteca · idiomas")
struct LibraryLocalizationTests {
    /// Las claves de la Biblioteca, la Ficha y Nuevo ejercicio tienen inglés (el catálogo completo lo revisa
    /// `LocalizationTests.everyKeyHasEnglish`; aquí, que el inglés compilado sí llega).
    @Test(arguments: ["Biblioteca · %@", "Récord hoy · %@", "Nuevo ejercicio", "Ocultar de la biblioteca", "Agregar a una rutina",
                      "Los que más haces", "Tus marcas aparecen después de tu primera serie.", "%@ · tu 1RM estimado"])
    func englishIsCompiled(_ key: String) throws {
        let path = try #require(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let english = try #require(Bundle(path: path)).localizedString(forKey: key, value: "∅", table: nil)
        #expect(english != "∅" && english != key)
    }

    @Test func pluralsInEnglishAndSpanish() throws {
        let enPath = try #require(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let esPath = try #require(Bundle.main.path(forResource: "es", ofType: "lproj"))
        let en = try #require(Bundle(path: enPath))
        let es = try #require(Bundle(path: esPath))
        func format(_ bundle: Bundle, _ key: String, _ args: CVarArg...) -> String {
            String(format: bundle.localizedString(forKey: key, value: nil, table: nil), locale: Locale(identifier: "en"), arguments: args)
        }
        #expect(format(es, "%lld ejercicios · %lld creados por ti", 1, 1) == "1 ejercicio · 1 creado por ti")
        #expect(format(es, "%lld ejercicios · %lld creados por ti", 48, 12) == "48 ejercicios · 12 creados por ti")
        #expect(format(en, "%lld ejercicios · %lld creados por ti", 48, 12) == "48 exercises · 12 created by you")
        #expect(format(en, "%lld reps", 1) == "1 rep")
    }
}

// MARK: - Lo pesado no se calcula en cada dibujo

/// Regla: Biblioteca, Entrenar y la foto de perfil no recalculan en `body` lo que no cambió. Si alguien vuelve a armar
/// `LibraryData`, `HoyData` o `TrainingWeekData` sin su `RenderMemo`, o a decodificar la foto en cada dibujo, esto falla.
@MainActor
@Suite("Sin recalcular en cada dibujo")
struct RenderMemoTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    @Test func libraryAndHoyComputeThroughTheirMemo() throws {
        let library = try source("Cenit/Features/Biblioteca/LibraryView.swift")
        #expect(library.contains("memo.value(for: LibraryData.Key("))
        #expect(!library.contains("let data = LibraryData("))
        let hoy = try source("Cenit/Features/Hoy/HoyView.swift")
        #expect(hoy.contains("hoyMemo.value(for: key)"))
        #expect(hoy.contains("weekMemo.value(for:"))
        #expect(!hoy.contains("let data = HoyData("))
        #expect(!hoy.contains("let trainingWeek = TrainingWeekData("))
        #expect(hoy.contains("private var isFirstDay: Bool { finishedWorkouts.isEmpty }"))
    }

    @Test(arguments: ["Cenit/App/CenitApp.swift", "Cenit/Features/Tu/TuView.swift", "Cenit/Features/Tu/TuSheets.swift"])
    func profilePhotoIsNotDecodedPerRender(_ path: String) throws {
        let text = try source(path)
        #expect(!text.contains("photoData.flatMap(UIImage.init(data:))"))
    }

    @Test func memoReturnsTheSameUntilTheKeyChanges() {
        let memo = RenderMemo<Int, String>()
        #expect(memo.value(for: 1) { "a" } == "a")
        #expect(memo.value(for: 1) { "b" } == "a")
        #expect(memo.computations == 1)
        #expect(memo.value(for: 2) { "c" } == "c")
        #expect(memo.computations == 2)
    }

    @Test func libraryKeyChangesWithSavesNotOtherwise() throws {
        let context = try libraryContext()
        let exercises = all(Exercise.self, context), workouts = all(Workout.self, context)
        let first = LibraryData.Key(exercises: exercises, workouts: workouts, live: nil, now: canvasToday)
        #expect(LibraryData.Key(exercises: exercises, workouts: workouts, live: nil, now: canvasToday) == first)
        exercises[0].isHidden.toggle()
        try context.save()
        #expect(LibraryData.Key(exercises: exercises, workouts: workouts, live: nil, now: canvasToday) != first)
    }

    /// El historial de una sola clave (la Ficha) es el mismo que sale del índice completo.
    @Test func historyForOneKeyMatchesTheFullIndex() throws {
        let context = try libraryContext()
        let workouts = all(Workout.self, context).sorted { $0.startedAt < $1.startedAt }
        let full = ExerciseHistoryIndex(workouts: workouts)
        #expect(!full.sessions.isEmpty)
        for key in full.sessions.keys {
            let one = ExerciseHistoryIndex(workouts: workouts, only: key)
            #expect(one.logs(key) == full.logs(key))
            #expect(one.bestSeconds[key] == full.bestSeconds[key])
            #expect(one.sessions.keys.allSatisfy { $0 == key })
        }
    }

    /// Consultar por clave da lo mismo que la búsqueda lineal de antes; el buscador no se arma hasta que se busca.
    @Test func lookupsByKeyMatchTheLinearOnes() throws {
        let context = try libraryContext()
        let data = LibraryData(exercises: all(Exercise.self, context), workouts: all(Workout.self, context), now: canvasToday)
        #expect(!data.matcherIsBuilt)
        _ = data.top
        _ = data.faces(.chest)
        #expect(!data.matcherIsBuilt)
        for entry in data.entries { #expect(data.entry(entry.key) == data.entries.first { $0.key == entry.key }) }
        #expect(data.entry("no-existe") == nil)
        for group in LibraryGroup.allCases {
            for query in ["press", "curl", "sentadilla"] {
                let items = data.entries(in: group)
                var expected = data.search(query).map(\.key).compactMap { key in items.first { $0.key == key } }
                expected = expected.filter(\.isMine) + expected.filter { !$0.isMine }
                #expect(data.list(group, query: query) == expected)
            }
        }
        #expect(data.matcherIsBuilt)
    }

    @Test func catalogIsSeededOncePerVersion() throws {
        let context = try libraryContext()
        let defaults = try #require(UserDefaults(suiteName: "op4-\(UUID().uuidString)"))
        let before = all(Exercise.self, context).count
        #expect(LibraryCatalog.seedAtLaunch(in: context, defaults: defaults))
        #expect(!LibraryCatalog.seedAtLaunch(in: context, defaults: defaults))
        #expect(all(Exercise.self, context).count == before)
        // Con los datos borrados, aunque esta versión ya sembró, se vuelve a sembrar.
        let empty = ModelContext(try CenitSchema.makeContainer(inMemory: true))
        #expect(LibraryCatalog.seedAtLaunch(in: empty, defaults: defaults))
        #expect(all(Exercise.self, empty).count == before)
        // Otra versión: vuelve a pasar, sin duplicar.
        defaults.set("otra", forKey: LibraryCatalog.seededKey)
        #expect(LibraryCatalog.seedAtLaunch(in: context, defaults: defaults))
        #expect(all(Exercise.self, context).count == before)
    }

    @Test func storeRetriesBarelySleep() {
        #expect(CenitSchema.retryPause(after: 0, of: 3, inMemory: false, pause: 0.1) == nil)
        #expect(CenitSchema.retryPause(after: 1, of: 3, inMemory: false, pause: 0.1) == 0.1)
        #expect(CenitSchema.retryPause(after: 2, of: 3, inMemory: false, pause: 0.1) == nil)
        #expect(CenitSchema.retryPause(after: 1, of: 3, inMemory: true, pause: 0.1) == nil)
    }

    @Test func profilePhotoIsStoredSmallAndDecodedOnce() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let big = try #require(UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 900), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1200, height: 900))
        }.jpegData(compressionQuality: 0.9))
        let small = try #require(ProfilePhoto.downsized(big))
        let image = try #require(UIImage(data: small))
        #expect(max(image.size.width, image.size.height) * image.scale == ProfilePhoto.side)
        let decodes = ProfilePhoto.decodes
        #expect(ProfilePhoto.image(small) != nil)
        #expect(ProfilePhoto.image(small) != nil)
        #expect(ProfilePhoto.decodes == decodes + 1)

        let context = try makeContext()
        for old in all(UserProfile.self, context) { context.delete(old) }
        let profile = UserProfile()
        profile.photoData = big
        context.insert(profile)
        try context.save()
        let defaults = try #require(UserDefaults(suiteName: "op3-\(UUID().uuidString)"))
        ProfilePhoto.shrinkStored(in: context, defaults: defaults)
        let stored = try #require(all(UserProfile.self, context).first?.photoData.flatMap { UIImage(data: $0) })
        #expect(max(stored.size.width, stored.size.height) * stored.scale <= ProfilePhoto.side)
    }
}

/// El peso de una serie con tu peso se dice igual en todos lados.
@Suite("Peso con tu peso: ayuda, tu peso y lastre")
struct BodyLoadFormatTests {
    let es = Locale(identifier: "es_MX")

    @Test("Ayuda, tu peso, lastre y peso normal")
    func formats() {
        let assist = BodyLoadFormat.mass(-25, bodyweight: true, locale: es)
        #expect(assist == BodyLoadFormat.assist(CenitFormat.mass(25, locale: es)))
        #expect(assist?.contains("25") == true && assist?.contains("−") == false && assist?.contains("-") == false)
        #expect(BodyLoadFormat.mass(0, bodyweight: true, locale: es) == nil)
        #expect(BodyLoadFormat.label(0, bodyweight: true, locale: es) == BodyLoadFormat.ownWeight)
        #expect(BodyLoadFormat.mass(10, bodyweight: true, locale: es)?.hasPrefix("+") == true)
        #expect(BodyLoadFormat.mass(34, bodyweight: false, locale: es)?.hasPrefix("+") == false)
    }

    @Test("La biblioteca: la mejor serie con ayuda no sale con «−»")
    func libraryPerformance() {
        let text = LibraryText.performance(SetPerformance(weight: -25, reps: 8), bodyweight: true)
        #expect(!text.contains("−") && text.contains("8"))
        #expect(LibraryText.performance(SetPerformance(weight: 10, reps: 8), bodyweight: true).hasPrefix("+"))
    }
}

@MainActor @Suite("Bandas sin peso")
struct BandKeysTests {
    @Test("Los de banda no ofrecen ayuda ni lastre; los fondos asistidos sí")
    func bands() {
        #expect(LibraryCatalog.bandKeys.contains("band-curl"))
        #expect(LibraryCatalog.bandKeys.contains("band-assisted-pull-up"))
        #expect(LibraryCatalog.bandKeys.count >= 15)
        #expect(!LibraryCatalog.bandKeys.contains("assisted-dip"))
    }
}

