import Testing
import Foundation
import SwiftData
import CenitCore
import CenitDesign
import CenitImport
@testable import Cenit

/// La biblioteca ampliada (`LibraryCatalog.more`): completa, sin claves ni sinónimos repetidos, y que llega a una
/// instalación que ya tiene datos sin duplicar ni pisar lo que la persona cambió.
@MainActor
@Suite("Biblioteca ampliada")
struct LibraryCatalogArrivalTests {
    /// 33 de `Seed.Catalog` más los extras: sale del código, no se escribe a mano, para que cada lote nuevo no rompa las
    /// pruebas.
    static let total = 33 + LibraryCatalog.extras.count

    /// Un almacén como el de quien usaba Cénit antes de la biblioteca ampliada: los 33 de `Seed.Catalog` y los 17 del
    /// diseño, sembrados como los sembraba `ensure` entonces.
    private func storeBeforeTheExpansion() throws -> ModelContext {
        let container = try CenitSchema.makeContainer(inMemory: true)
        let context = ModelContext(container)
        Seed.catalog(in: context)
        for extra in LibraryCatalog.canvas {
            let exercise = Exercise(key: extra.key, name: extra.name, nameEN: extra.nameEN,
                                    equipment: LibraryText.equipment(extra.load, language: "es"),
                                    equipmentEN: LibraryText.equipment(extra.load, language: "en"), muscle: extra.muscle,
                                    load: extra.load, isBodyweight: extra.load == .bodyweight && extra.measure != .time)
            exercise.secondaryMuscles = extra.secondary
            exercise.measure = extra.measure
            context.insert(exercise)
        }
        try context.save()
        return context
    }

    private func exercises(_ context: ModelContext) throws -> [Exercise] {
        try context.fetch(FetchDescriptor<Exercise>())
    }

    private func exercise(_ key: String, _ context: ModelContext) throws -> Exercise {
        try #require(try exercises(context).first { $0.key == key }, "Falta \(key)")
    }

    @Test("Una instalación con datos recibe los nuevos una sola vez y conserva sus cambios")
    func existingStoreGetsTheNewOnesOnce() throws {
        let context = try storeBeforeTheExpansion()
        #expect(try exercises(context).count == 50)

        // Lo que la persona ya cambió: un nombre, unos secundarios, uno oculto, uno propio (de Importar) y uno de los
        // nuevos que ya existía con su propio nombre y nota.
        try exercise("bench-press", context).name = "Press banca rack 3"
        try exercise("db-fly", context).secondaryMuscles = [.triceps]
        LibraryActions.setHidden(true, key: "incline-db-press", context: context)
        let imported = Exercise(key: "importado-1234", name: "Leg Extension", nameEN: "Leg Extension", muscle: .legs, load: .machine)
        imported.isCustom = true
        context.insert(imported)
        let early = Exercise(key: "leg-extension", name: "Extensiones (mi máquina)", nameEN: "", muscle: .legs, load: .machine)
        early.note = "asiento 5"
        context.insert(early)
        try context.save()

        LibraryCatalog.ensure(in: context)
        let after = try exercises(context)
        #expect(after.count == Self.total + 1, "El catálogo completo y el propio")
        #expect(Set(after.map(\.key)).count == after.count, "Claves repetidas")

        // No se pisó nada.
        #expect(try exercise("bench-press", context).name == "Press banca rack 3")
        #expect(try exercise("db-fly", context).secondaryMuscles == [.triceps])
        #expect(try exercise("incline-db-press", context).isHidden)
        #expect(try exercise("importado-1234", context).isCustom)
        let kept = try exercise("leg-extension", context)
        #expect(kept.name == "Extensiones (mi máquina)" && kept.note == "asiento 5")

        // Los nuevos llegan con todo lo suyo.
        let row = try exercise("seated-cable-row", context)
        #expect(row.muscle == .back && row.loadKind == .cable && row.secondaryMuscles == [.biceps] && !row.isCustom)
        #expect(try exercise("single-arm-lat-pulldown", context).isUnilateral)
        let smith = try exercise("smith-bench-press", context)
        #expect(smith.equipment == "Smith" && smith.equipmentEN == "Smith machine" && smith.loadKind == .machine)
        let side = try exercise("side-plank", context)
        #expect(side.measure == .time && !side.isBodyweight)
        let chin = try exercise("chin-up", context)
        #expect(chin.isBodyweight && chin.measure == .weightAndReps)
        #expect(try exercise("knee-push-up", context).measure == .reps)

        // Correrla otra vez (el siguiente arranque) no hace nada.
        LibraryCatalog.ensure(in: context)
        #expect(try exercises(context).count == Self.total + 1)
    }

    @Test("Si la persona ya tiene un ejercicio con el nombre de uno nuevo, el suyo gana y no se crea un segundo")
    func ownExerciseWithTheSameNameWins() throws {
        let context = try storeBeforeTheExpansion()
        let mine = Exercise(key: "importado-9999", name: "REMO EN POLEA BAJA", nameEN: "", muscle: .back, load: .cable)
        mine.isCustom = true
        mine.note = "agarre neutro"
        context.insert(mine)
        let english = Exercise(key: "importado-8888", name: "Mi dominada", nameEN: "chin-ups", muscle: .back, load: .bodyweight)
        english.isCustom = true
        context.insert(english)
        try context.save()

        LibraryCatalog.ensure(in: context)
        LibraryCatalog.ensure(in: context)
        let after = try exercises(context)
        #expect(!after.contains { $0.key == "seated-cable-row" }, "No debe haber un segundo remo sentado")
        #expect(!after.contains { $0.key == "chin-up" }, "El nombre en inglés también cuenta")
        #expect(after.count == Self.total + 2 - 2)
        #expect(try exercise("importado-9999", context).note == "agarre neutro")
        #expect(Set(after.map(\.key)).count == after.count)
    }

    @Test("Con rutinas e historial, la ampliación solo agrega ejercicios")
    func historyAndRoutinesAreUntouched() throws {
        let context = try makeContext()
        let routines = try context.fetchCount(FetchDescriptor<Routine>())
        let workouts = try context.fetchCount(FetchDescriptor<Workout>())
        let sets = try context.fetchCount(FetchDescriptor<WorkoutSet>())
        #expect(try exercises(context).count == 33)
        LibraryCatalog.ensure(in: context)
        #expect(try exercises(context).count == Self.total)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == routines)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == workouts)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSet>()) == sets)
    }

    @Test("Un ejercicio quitado por repetido pasa sus series y rutinas al que se queda (RV-G)")
    func mergedExercisesMoveTheirHistory() throws {
        let context = try storeBeforeTheExpansion()
        LibraryCatalog.ensure(in: context)
        let old = Exercise(key: "rear-delt-row", name: "Remo al deltoide posterior", nameEN: "Rear delt row",
                           muscle: .shoulders, load: .barbell)
        context.insert(old)
        let set = WorkoutSet()
        set.exercise = old
        context.insert(set)
        let item = RoutineExercise(order: 0, exercise: old)
        context.insert(item)
        try context.save()

        LibraryCatalog.ensure(in: context)
        let after = try exercises(context)
        #expect(!after.contains { $0.key == "rear-delt-row" })
        #expect(set.exercise?.key == "wide-grip-barbell-row")
        #expect(item.exercise?.key == "wide-grip-barbell-row")
        #expect(after.count == Self.total)
    }

    enum Failure: Error, Sendable, CaseIterable { case routines, history, planned, save }

    @Test("Un error al leer o guardar deja el catálogo pendiente y se puede reintentar", arguments: Failure.allCases)
    func failedMigrationCanRetry(_ failure: Failure) throws {
        let suite = "catalogo-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let context = try storeBeforeTheExpansion()
        context.autosaveEnabled = false
        let old = Exercise(key: "rear-delt-row", name: "Remo anterior", nameEN: "Old row", muscle: .shoulders, load: .barbell)
        context.insert(old)
        let set = WorkoutSet()
        set.exercise = old
        context.insert(set)
        let item = RoutineExercise(order: 0, exercise: old)
        context.insert(item)
        try context.save()
        var storage = LibraryCatalog.Storage()
        switch failure {
        case .routines: storage.routines = { _ in throw Failure.routines }
        case .history: storage.history = { _ in throw Failure.history }
        case .planned: storage.planned = { _ in throw Failure.planned }
        case .save: storage.save = { _ in throw Failure.save }
        }
        do {
            _ = try LibraryCatalog.seedAtLaunch(in: context, defaults: defaults, storage: storage)
            Issue.record("Debió fallar la actualización")
        } catch let error as Failure {
            #expect(error == failure)
        }
        if failure != .save {
            #expect(!context.hasChanges)
            #expect(set.exercise === old && item.exercise === old)
        }
        for key in [LibraryCatalog.seededKey, LibraryCatalog.fixupsKey, LibraryCatalog.assistedKey, LibraryCatalog.plateLoadsKey] {
            #expect(defaults.object(forKey: key) == nil)
        }

        let reopened = ModelContext(context.container)
        #expect(try exercise("rear-delt-row", reopened).name == "Remo anterior")
        #expect(LibraryCatalog.seedAtLaunch(in: reopened, defaults: defaults))
        #expect(!LibraryCatalog.seedAtLaunch(in: reopened, defaults: defaults))
        let saved = ModelContext(context.container)
        #expect(try saved.fetch(FetchDescriptor<WorkoutSet>()).map { $0.exercise?.key } == ["wide-grip-barbell-row"])
        #expect(try saved.fetch(FetchDescriptor<RoutineExercise>()).map { $0.exercise?.key } == ["wide-grip-barbell-row"])
        #expect(try exercises(saved).count == Self.total)
    }

    @Test("Todo ejercicio del catálogo: clave única, nombre y equipo en los dos idiomas, músculos y medida coherentes")
    func everyExerciseIsComplete() throws {
        let declared = LibraryCatalog.extras.map(\.key)
        #expect(Set(declared).count == declared.count, "Claves repetidas en el código")

        // Si una clave de los extras chocara con una de `Seed.Catalog`, `ensure` la saltaría y serían menos que el total.
        let all = try exercises(try makeFreshContext())
        #expect(all.count == Self.total)
        #expect(Set(all.map(\.key)).count == all.count)
        #expect(Set(all.map { $0.name.lowercased() }).count == all.count, "Nombres en español repetidos")
        #expect(Set(all.map { $0.nameEN.lowercased() }).count == all.count, "Nombres en inglés repetidos")
        for exercise in all {
            let key = exercise.key
            #expect(!exercise.name.isEmpty && !exercise.nameEN.isEmpty, "\(key): sin nombre")
            #expect(!exercise.equipment.isEmpty && !exercise.equipmentEN.isEmpty, "\(key): sin equipo")
            #expect(!exercise.isCustom && !exercise.isHidden, "\(key)")
            #expect(!exercise.secondaryMuscles.contains(exercise.muscle), "\(key): el principal también es secundario")
            #expect(Set(exercise.secondaryMuscles).count == exercise.secondaryMuscles.count, "\(key): secundarios repetidos")
            // La plancha sembrada desde el primer día ya lleva isBodyweight: no se toca lo que la gente ya tiene.
            if exercise.measure == .time, key != "plank" { #expect(!exercise.isBodyweight, "\(key): por tiempo no lleva lastre") }
            if exercise.loadKind != .bodyweight { #expect(!exercise.isBodyweight && exercise.measure != .reps, "\(key)") }
            #expect(LibraryCatalog.guide(key) != nil, "\(key): sin guía")
        }
    }

    /// Un sinónimo que apunta a dos ejercicios haría que el empate dependiera del orden de la biblioteca.
    @Test("Ningún nombre ni sinónimo apunta a dos ejercicios, y cada uno empata con el suyo")
    func aliasesNeverPointToTwoExercises() throws {
        let library = LibraryExercise.all(in: try makeFreshContext())
        let aliases = LibraryCatalog.allAliases
        #expect(Set(aliases.keys).isSubset(of: Set(library.map(\.key))), "Sinónimos de claves que no existen")
        var owners: [String: Set<String>] = [:]
        for item in library {
            for name in [item.name, item.nameEN] + (aliases[item.key] ?? []) {
                let normalized = ExerciseMatcher.normalize(name)
                let sorted = normalized.split(separator: " ").sorted().joined(separator: " ")
                owners[normalized, default: []].insert(item.key)
                owners[sorted, default: []].insert(item.key)
            }
        }
        let shared = owners.filter { $0.value.count > 1 }
        #expect(shared.isEmpty, "\(shared.map { "\($0.key): \($0.value.sorted())" }.sorted())")
        let matcher = ExerciseMatcher(library: library, aliases: aliases)
        for item in library {
            for name in [item.name, item.nameEN] + (aliases[item.key] ?? []) {
                #expect(matcher.match(name) == .recognized(key: item.key), "\(name) → \(matcher.match(name))")
            }
        }
    }

    @Test("Importar de Strong y Hevy empata con los nuevos", arguments: [
        ("Leg Extension (Machine)", "leg-extension"), ("Seated Cable Row - V Grip (Cable)", "seated-cable-row"),
        ("Preacher Curl (Barbell)", "preacher-curl"), ("Butterfly (Pec Deck)", "pec-deck"), ("Hip Abduction (Machine)", "hip-abduction"),
        ("Shrug (Dumbbell)", "db-shrug"), ("Front Squat (Barbell)", "front-squat"), ("Chin Up", "chin-up"),
        ("Seated Calf Raise (Machine)", "seated-calf-raise"), ("Lat Pulldown - Close Grip (Cable)", "close-grip-lat-pulldown"),
        ("Romanian Deadlift (Dumbbell)", "db-romanian-deadlift"), ("Kettlebell Swing", "kettlebell-swing"),
        ("Extensión de pierna", "leg-extension"), ("Remo en polea baja", "seated-cable-row"), ("Curl predicador", "preacher-curl"),
    ])
    func importMatchesTheNewOnes(_ written: String, _ key: String) throws {
        let review = ImportReview(plan: ImportedPlan(name: "CSV", origin: .freeText(reader: .localModel), routines: [
            ImportedRoutine(name: "Día 1", type: .pierna, exercises: [ImportedExercise(name: written, sets: [ImportedSet(reps: 10, weight: 20)])]),
        ]), library: LibraryExercise.all(in: try makeFreshContext()))
        #expect(review.days.first?.items.first?.resolution == .library(key), "\(written)")
    }
}
