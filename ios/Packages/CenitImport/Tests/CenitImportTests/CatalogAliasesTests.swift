import Testing
import Foundation
@testable import CenitImport

/// Los sinónimos de la biblioteca ampliada (`ExerciseAliases.catalog`) y los nombres que exportan Strong y Hevy.
@Suite("Sinónimos de la biblioteca ampliada")
struct CatalogAliasesTests {
    /// Algunos de la biblioteca ampliada, con sus nombres de la app.
    static let expanded: [LibraryExercise] = Library.all + [
        .init(key: "leg-extension", name: "Extensión de pierna", nameEN: "Leg extension", load: "machine"),
        .init(key: "seated-cable-row", name: "Remo en polea baja", nameEN: "Seated cable row", load: "cable"),
        .init(key: "machine-row", name: "Remo en máquina", nameEN: "Machine row", load: "machine"),
        .init(key: "preacher-curl", name: "Curl predicador", nameEN: "Preacher curl", load: "barbell"),
        .init(key: "pec-deck", name: "Pec deck", nameEN: "Pec deck", load: "machine"),
        .init(key: "rear-delt-fly", name: "Pájaros", nameEN: "Rear delt fly", load: "dumbbells"),
        .init(key: "db-fly", name: "Aperturas con mancuernas", nameEN: "Dumbbell fly", load: "dumbbells"),
        .init(key: "hip-abduction", name: "Abductor en máquina", nameEN: "Hip abduction machine", load: "machine"),
        .init(key: "hip-adduction", name: "Aductor en máquina", nameEN: "Hip adduction machine", load: "machine"),
        .init(key: "barbell-shrug", name: "Encogimientos con barra", nameEN: "Barbell shrug", load: "barbell"),
        .init(key: "db-shrug", name: "Encogimientos con mancuernas", nameEN: "Dumbbell shrug", load: "dumbbells"),
        .init(key: "front-squat", name: "Sentadilla frontal", nameEN: "Front squat", load: "barbell"),
        .init(key: "chin-up", name: "Dominadas supinas", nameEN: "Chin-ups", load: "bodyweight"),
        .init(key: "seated-calf-raise", name: "Pantorrilla sentado", nameEN: "Seated calf raise", load: "machine"),
        .init(key: "rope-pushdown", name: "Tríceps en polea con cuerda", nameEN: "Rope pushdown", load: "cable"),
        .init(key: "close-grip-lat-pulldown", name: "Jalón con agarre cerrado", nameEN: "Close-grip lat pulldown", load: "cable"),
        .init(key: "walking-lunge", name: "Zancadas caminando", nameEN: "Walking lunges", load: "dumbbells"),
        .init(key: "lunge", name: "Zancadas", nameEN: "Lunges", load: "dumbbells"),
        .init(key: "crunch", name: "Abdominales", nameEN: "Crunches", load: "bodyweight"),
        .init(key: "romanian-deadlift", name: "Peso muerto rumano", nameEN: "Romanian deadlift", load: "barbell"),
        .init(key: "stiff-leg-deadlift", name: "Peso muerto piernas rígidas", nameEN: "Stiff-leg deadlift", load: "barbell"),
    ]

    @Test func everyAliasPointsToOneExercise() {
        var owners: [String: Set<String>] = [:]
        for (key, names) in ExerciseAliases.all {
            for name in names {
                owners[ExerciseMatcher.normalize(name), default: []].insert(key)
                owners[ExerciseMatcher.tokens(name).sorted().joined(separator: " "), default: []].insert(key)
            }
        }
        let shared = owners.filter { $0.value.count > 1 }
        #expect(shared.isEmpty, "\(shared.map { "\($0.key): \($0.value.sorted())" }.sorted())")
    }

    @Test func theExpandedCatalogHasItsAliases() {
        #expect(ExerciseAliases.catalog.count >= 160)
        #expect(ExerciseAliases.all["leg-extension"]?.contains("leg extension (machine)") == true)
        // Los de los extras del diseño también viven aquí, para que Importar los use.
        #expect(ExerciseAliases.all["push-up"]?.contains("lagartija") == true)
    }

    @Test(arguments: [
        ("Leg Extension (Machine)", "leg-extension"), ("Extensión de pierna", "leg-extension"),
        ("Seated Cable Row - V Grip (Cable)", "seated-cable-row"), ("Seated Row (Cable)", "seated-cable-row"),
        ("Remo en polea baja", "seated-cable-row"), ("Seated Row (Machine)", "machine-row"),
        ("Preacher Curl (Barbell)", "preacher-curl"), ("Butterfly (Pec Deck)", "pec-deck"), ("Chest Fly (Machine)", "pec-deck"),
        ("Hip Abduction (Machine)", "hip-abduction"), ("Hip Adduction (Machine)", "hip-adduction"),
        ("Aperturas posteriores con mancuernas", "rear-delt-fly"), ("Shrug (Barbell)", "barbell-shrug"), ("Shrug (Dumbbell)", "db-shrug"), ("Encogimientos", "barbell-shrug"),
        ("Front Squat (Barbell)", "front-squat"), ("Chin Up", "chin-up"), ("Pull Up", "pull-up"),
        ("Seated Calf Raise (Machine)", "seated-calf-raise"), ("Standing Calf Raise (Machine)", "calf-raise"),
        ("Triceps Rope Pushdown", "rope-pushdown"), ("Triceps Pushdown (Cable - Straight Bar)", "triceps-pushdown"),
        ("Lat Pulldown - Close Grip (Cable)", "close-grip-lat-pulldown"), ("Walking Lunge (Dumbbell)", "walking-lunge"),
        ("Lunge (Dumbbell)", "lunge"), ("Crunch", "crunch"), ("Stiff Leg Deadlift (Barbell)", "stiff-leg-deadlift"),
        ("Romanian Deadlift (Barbell)", "romanian-deadlift"),
    ])
    func strongAndHevyNamesMatch(_ written: String, _ key: String) {
        let matcher = ExerciseMatcher(library: Self.expanded)
        #expect(matcher.match(written) == .recognized(key: key), "\(written) → \(matcher.match(written))")
    }
}
